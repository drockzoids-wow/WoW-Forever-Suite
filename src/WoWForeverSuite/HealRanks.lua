local _, Suite = ...
local Heals = { slots = {}, names = {} }
Suite.HealRanks = Heals

-- Only spells with a friendly recipient. Keep the damage side of dual-use
-- spells native when the selected target is hostile.
local supported = {
    DRUID = { "Healing Touch", "Rejuvenation", "Regrowth", "Wild Growth" },
    PALADIN = { "Holy Light", "Flash of Light", "Holy Shock", "Light's Vigil" },
    PRIEST = { "Lesser Heal", "Heal", "Greater Heal", "Flash Heal", "Renew",
        "Binding Heal", "Prayer of Healing", "Prayer of Mending", "Penance" },
    SHAMAN = { "Healing Wave", "Lesser Healing Wave", "Chain Heal", "Riptide" },
}
local starters = { [5185] = true, [635] = true, [2050] = true, [331] = true }

local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, result = pcall(fn, ...)
    if ok and Suite.IsReadable(result) then return result end
end

function Heals:Build(class)
    self.slots, self.names, self.families = {}, {}, {}
    if not Suite.db.autoRankHeals or not supported[class] then return end
    local wanted = {}
    for _, name in ipairs(supported[class]) do
        local family = { dual = name == "Holy Shock" or name == "Penance" }
        wanted[name] = family
        self.families[#self.families + 1] = family
    end
    for _, row in ipairs(Suite.TrainingCatalogData[class]) do
        local family = wanted[row.name]
        local rank = family and tonumber((row.rank or ""):match("^Rank (%d+)$"))
        if rank then
            family[rank] = { id = row.id, level = row.level, rank = rank, family = family }
            self.slots[row.id] = family[rank]
            -- Starting spells and talent grants have no trainer row.
            if rank == 2 and not family[1] and row.requiredIds then
                local first = row.requiredIds[1]
                if first then
                    family[1] = { id = first, level = starters[first] and 1 or nil, rank = 1, family = family }
                    self.slots[first] = family[1]
                end
            end
        end
    end
end

function Heals:RefreshNames()
    for _, family in ipairs(self.families) do
        if family[1] then
            local name = Suite.Macros:BuffSpellName(family[1].id)
            if name then self.names[name] = family end
        end
    end
end

local swiftTouch = "/cast [known:Nature's Swiftness] Nature's Swiftness\n"

-- Scan for possible healing branches even while an attack is selected.
-- At press time let the client resolve known:, help/harm and unit clauses.
function Heals:Macro(body, pressing)
    local cast = body:gsub("\r\n", "\n"):match("^%s*(.-)%s*$")
    cast = cast:gsub("^#showtooltip[^\n]*\n", "")
    local cancel
    cast, cancel = cast:gsub("^/cancelform\n", "")
    local prefix = cancel == 1 and "/cancelform\n" or nil
    if cast:sub(1, #swiftTouch) == swiftTouch then
        cast = cast:sub(#swiftTouch + 1)
        if cast ~= "/cast [@mouseover,help,nodead][help,nodead][@player] Healing Touch" then return end
        prefix = (prefix or "") .. swiftTouch
    end
    local options = cast:match("^/cast +([^\n]+)$")
    if not options then return end
    if not pressing then
        for branch in options:gmatch("[^;]+") do
            local name = branch:gsub("%b[]", ""):match("^%s*(.-)%s*$")
            if self.names[name] then return self.names[name] end
        end
        return
    end
    local ok, name, unit = pcall(SecureCmdOptionParse, options)
    if not ok or not Suite.IsReadable(name) or type(name) ~= "string" or not Suite.IsReadable(unit) then return end
    local family = self.names[name]
    if not family then return end
    unit = unit or "target"
    if unit ~= "target" and unit ~= "mouseover" then return end
    if Read(SecureCmdOptionParse, "[@" .. unit .. ",help,nodead] yes") ~= "yes" then return end
    return family, prefix, unit
end

function Heals:Cast(entry, unit)
    if InCombatLockdown() or not Suite.db.autoRankHeals then return end
    local family = entry.family or entry
    if not unit then
        local options = family.dual and "[@target,help,nodead] target"
            or "[@mouseover,help,nodead] mouseover; [@target,help,nodead] target"
        unit = Read(SecureCmdOptionParse, options)
    end
    if unit ~= "mouseover" and unit ~= "target" then return end
    local level = Read(UnitLevel, unit)
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if type(level) ~= "number" or level < 1 or level % 1 ~= 0 or not bank or not C_SpellBook then return end
    local ceiling = level + 10
    -- A direct button has an explicit ceiling. Unranked macros use the
    -- highest learned rank. Never substitute another spell or raise a rank.
    local current = entry.rank
    if current and (current == 1 or entry.level <= ceiling) then return end
    for rank = current and current - 1 or #family, 1, -1 do
        local row = family[rank]
        if row and Read(C_SpellBook.IsSpellKnown, row.id, bank) == true then
            current = current or rank
            local required = row.level or Read(C_Spell and C_Spell.GetSpellLevelLearned, row.id)
            if type(required) == "number" and required > 0 and required <= ceiling then
                if rank < current then return row.id, unit end
                return
            end
        end
    end
end
