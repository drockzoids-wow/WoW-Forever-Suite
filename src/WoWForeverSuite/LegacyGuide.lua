-- Unlisted slash command. Only the window position persists.
local _, Suite = ...
local Theme = Suite.Theme
local Guide = {}
Suite.LegacyGuide = Guide

local function Read(value)
    if Suite.IsReadable(value) then return value end
    return nil
end
local function Call(fn, ...)
    if type(Read(fn)) ~= "function" then return end
    local ok, a,b,c,d,e,f,g,h = pcall(fn, ...)
    if ok then return Read(a),Read(b),Read(c),Read(d),Read(e),Read(f),Read(g),Read(h) end
end
local function Number(n)
    return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0
end
local function Text(s)
    return type(s) == "string" and s ~= ""
end

-- Match the destination within a longer native criterion, including wing names.
local entrances = {
    {"ragefire", "Orgrimmar, Cleft of Shadow"}, {"hall of thanes", "Ironforge, descend from the High Seat into Old Ironforge"},
    {"ruins of lordaeron", "Tirisfal Glades, above Undercity"}, {"wailing caverns", "The Barrens, southwest of the Crossroads"},
    {"deadmines", "Westfall, follow the mine below Moonbrook"}, {"shadowfang", "Silverpine Forest, above Pyrewood Village"},
    {"excavation site", "Wetlands, near Thelgen Rock"}, {"dalaran", "Alterac Mountains, finish the Dalaran access quests first"},
    {"blackfathom", "Ashenvale, Zoram Strand"}, {"gnomeregan", "Western Dun Morogh"},
    {"drowned city", "Stranglethorn Vale, dive west of Grom'gol"}, {"scarlet monastery", "Northeastern Tirisfal Glades"},
    {"razorfen", "Southern Barrens, near the Great Lift"}, {"stronghold", "Riverglades"},
    {"uldaman", "Northern Badlands"}, {"zul'farrak", "Northwestern Tanaris"}, {"maraudon", "Desolace, Valley of Spears"},
    {"alcaz", "Dustwallow Marsh, Alcaz Island"}, {"atal'hakkar", "Swamp of Sorrows, Pool of Tears"},
    {"blackrock", "Blackrock Mountain, between Searing Gorge and Burning Steppes"},
    {"blackmaw", "Northern Azshara, follow the furbolg tunnel"}, {"scholomance", "Western Plaguelands, Caer Darrow"},
    {"stratholme", "Northern Eastern Plaguelands"}, {"dire maul", "Feralas, north of the main road"},
    {"shaper", "Un'Goro Crater"}, {"onyxia", "Dustwallow Marsh, Wyrmbog"},
}
local function Destination(name, faction)
    local lower = name:lower():gsub("’", "'")
    if lower:find("ragefire") and lower:find("hall of thanes") then
        if faction == "Alliance" then return entrances[2][2] end
        if faction ~= "Horde" then return end
    end
    for _, pair in ipairs(entrances) do
        if lower:find(pair[1], 1, true) then return pair[2] end
    end
end

local function Player()
    local _, token = Call(UnitClass, "player")
    local p = {token=token, level=Call(UnitLevel,"player"), faction=Call(UnitFactionGroup,"player"), skills={}}
    local a,b = Call(GetProfessions)
    p.known = type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" and (a ~= nil or b ~= nil)
    for _, index in pairs({a,b}) do
        if Number(index) then
            local name, _, rank, cap = Call(GetProfessionInfo, index)
            if Text(name) then p.skills[name] = {rank=rank, cap=cap} else p.known = false end
        end
    end
    return p
end

local function Step(row, text)
    row.steps[#row.steps+1] = text
end
local function Measure(row, value, target, unit)
    if Number(value) and Number(target) and target > 0 and value < target then
        row.score = value / target
        row.progress = value.." / "..target
        row.left = (target-value).." "..unit.." remaining"
    end
end

local function Craft(row, player, guide, target)
    local skill = player.skills[guide.name]
    if not skill then
        row.other = player.known
        Step(row, "Use a character trained in "..guide.name..". Open this guide there for the recipe sequence.")
        return
    end
    local rank = skill.rank
    if not Number(rank) or rank >= target then return end
    Measure(row, rank, target, "skill points")
    local choices = Suite.ProfessionLeveling.routes
    guide = Suite.ProfessionRouteGuide(guide, choices and choices[guide.name])
    local function Recipes(stop)
        for _, recipe in ipairs(guide.estimates or {}) do
            local first, last = math.max(rank,recipe[1]), math.min(stop,recipe[2])
            if first < last then
                local n = math.ceil(recipe[3]*(last-first)/(recipe[2]-recipe[1]))
                Step(row, "Craft "..recipe[4].." to skill "..last.." (about "..n.." crafts).")
            end
        end
        rank = stop
    end
    local ranks = Suite.ProfessionRankTraining[guide.name]
    for _, cap in ipairs({75,150,225}) do
        local training = ranks and ranks[cap]
        if training and Number(skill.cap) and skill.cap <= cap and cap < target and rank <= cap then
            Recipes(cap)
            local places = training.destinations[player.faction]
            local place = places and places[1]
            local where = place and string.format("%s (%.1f, %.1f)",place.name,100*place.x,100*place.y)
                or ("a "..guide.name.." trainer")
            local level = training.level and (" at level "..training.level.." or higher") or ""
            Step(row, "Go to "..where.." and train past "..cap..level..".")
        end
    end
    Recipes(target)
end

local function Criteria(row, player)
    local count = Call(GetAchievementNumCriteria, row.id)
    if not Number(count) or count == 0 then return end
    local sum, complete, missing = 0, 0, false
    for i=1,count do
        local name, _, done, value, target = Call(GetAchievementCriteriaInfo, row.id, i)
        if done == true then
            sum, complete = sum+1, complete+1
        elseif done == false and (Text(name) or count == 1) then
            if not Text(name) then name = row.name end
            local place = Destination(name, player.faction)
            local detail = ""
            if Number(value) and Number(target) and target > 1 and value < target then
                sum = sum + value/target
                detail = " ("..value.." / "..target..")"
                if count == 1 then Measure(row, value, target, "units") end
            elseif not Number(target) or target ~= 1 then
                missing = true
            end
            Step(row, (place and ("Travel to "..place..". Complete ") or "")..name..detail)
        else
            missing = true
        end
    end
    if missing then
        row.partial = true
    elseif count > 1 and complete < count then
        row.score = sum/count
        row.progress = complete.." / "..count
        row.left = (count-complete).." objectives remaining"
    end
end

local classes = {Druid=true,Hunter=true,Mage=true,Paladin=true,Priest=true,Rogue=true,Shaman=true,Warlock=true,Warrior=true}
local hubs = {
    {1, "Finish the quest chains in your starting zone."},
    {10, "The Barrens, Crossroads", "Westfall, Sentinel Hill"},
    {20, "Hillsbrad Foothills, Tarren Mill", "Duskwood, Darkshire"},
    {30, "Stranglethorn Vale, Nesingwary's Expedition"},
    {36, "Riverglades, follow the zone's main quest chain"},
    {44, "Tanaris, Gadgetzan"},
    {50, "Un'Goro Crater, Marshal's Refuge"},
    {55, "Winterspring, Everlook"},
}
local function LevelRoute(row, player, target)
    if not Number(player.level) or player.level >= target then return end
    Measure(row, player.level, target, "levels")
    for i, hub in ipairs(hubs) do
        local stop = math.min(target, hubs[i+1] and hubs[i+1][1] or target)
        if hub[1] < target and player.level < stop then
            local place = player.faction == "Alliance" and hub[3] or hub[2]
            if hub[3] and player.faction ~= "Alliance" and player.faction ~= "Horde" then
                place = hub[2].." (Horde) or "..hub[3].." (Alliance)"
            end
            Step(row, i == 1 and place or ("To level "..stop.."  /  Quest around "..place.."."))
        end
    end
    Step(row, "If quests run out, group for a level-appropriate dungeon still missing from a Spelunker challenge.")
end

local function Plan(row, player)
    local desc = row.description
    local level = tonumber(desc:match("[Ll]evel (%d+)"))
    local class = row.name:match("(%a+)$")
    if level and classes[class] then
        if Text(player.token) and player.token ~= class:upper() then
            row.other = true
            Step(row, "Switch to a "..class.." and reopen this guide to check that character's level.")
        elseif player.token == class:upper() then
            LevelRoute(row, player, level)
        end
    else
        local target, trade = desc:match("(%d+) [Ss]kill in (%a+)")
        for _, guide in ipairs(Suite.ProfessionGuides) do
            if guide.name == trade then Craft(row, player, guide, tonumber(target)); break end
        end
    end
    if #row.steps > 0 then return end
    if row.name:find("Spelunker") then
        Step(row, "Form a party. Clear each missing dungeon through its final boss and check credit before leaving.")
    elseif row.name:find("^Rank ") or desc:find("exalted") then
        Step(row, "Visit a battlemaster and join the relevant battleground. Play objectives and check your Honor or Reputation panel after the match.")
    elseif row.name:find("Valthalak") then
        Step(row, "If starting at level 60, visit Deliana in Ironforge (Alliance) or Mokvar in Orgrimmar (Horde) for An Earnest Proposition.")
        Step(row, "Bring your class dungeon bracers, collect the requested samples in Winterspring and return with the gold.")
        Step(row, "Follow the dungeon set upgrades through Saving the Best for Last. If already underway, resume at your current quest.")
    elseif row.name == "Explorer" then
        Step(row, "Open the world map. Visit unexplored patches in each unfinished zone until the map reveals them.")
    elseif row.name:find("Conqueror") then
        Step(row, "Join a raid for the instance above. Check its lockout and defeat the remaining encounters.")
    end
    Criteria(row, player)
    if #row.steps == 0 then Step(row, "Check this challenge in Legacy for details. No further steps are available here.") end
end

function Guide:Scan()
    local rows, seen, partial = {}, {}, false
    local categories = Call(GetCategoryList)
    local currency = Constants and Constants.LegacyConsts and Read(Constants.LegacyConsts.LEGACY_POINTS_TRAIT_CURRENCY_ID)
    local reward = C_Traits and C_Traits.GetTraitCurrencyForAchievement
    if type(categories) ~= "table" or not Number(currency) or type(reward) ~= "function" then return rows,true end
    local player = Player()
    local function Visit(id, name, _, done, month, day, year, description)
        while Number(id) and id > 0 and not seen[id] do
            seen[id] = true
            local points = Call(reward, currency, id)
            if not Number(points) then partial = true
            elseif points > 0 and done ~= true then
                if done == false and Text(name) and Text(description) then
                    local row = {id=id,name=name,description=description,points=points,steps={}}
                    Plan(row,player)
                    rows[#rows+1] = row
                else partial = true end
            end
            local nextID = Call(GetNextAchievement,id)
            if not Number(nextID) or nextID == 0 or seen[nextID] then break end
            id,name,_,done,month,day,year,description = Call(GetAchievementInfo,nextID)
            if id ~= nextID then partial = true; break end
        end
    end
    for _, category in ipairs(categories) do
        local count
        if Suite.IsReadable(category) and Number(category) then count = Call(GetCategoryNumAchievements, category) end
        if Number(count) then
            for i=1,count do
                local id,name,points,done,m,d,y,desc = Call(GetAchievementInfo,category,i)
                if Number(id) then Visit(id,name,points,done,m,d,y,desc) else partial = true end
            end
        else partial = true end
    end
    table.sort(rows,function(a,b)
        local x,y = a.other and -2 or a.score or -1, b.other and -2 or b.score or -1
        if x ~= y then return x > y end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return rows, partial or not next(seen)
end

local frame
local rowHeight, listWidth, paneHeight = 55, 314, 426
local function Label(parent, x, y, width, size, color, text)
    local label = parent:CreateFontString(nil,"OVERLAY")
    Theme:Font(label,size,size >= 15)
    label:SetPoint("TOPLEFT",x,-y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    label:SetWordWrap(true)
    label:SetTextColor(unpack(color))
    label:SetText(text or "")
    return label
end

local detailWidth = 350

local function ResetScroll(scroll, body, height)
    Suite.GUI:StopScrollDrag(scroll)
    body:SetHeight(math.max(paneHeight,height))
    scroll.suiteOffset = 0
    scroll:SetVerticalScroll(0)
    Suite.GUI:SyncScrollBar(scroll,math.max(0,height-paneHeight))
end

-- Reuse the visible rows plus one for partially visible challenges.
local function RenderList(force)
    if not frame.rows then return end
    local first = math.floor(frame.list.suiteOffset/rowHeight)+1
    if not force and first == frame.first then return end
    frame.first = first
    local rows, index = frame.rows, frame.index
    for i, button in ipairs(frame.buttons) do
        local n = first+i-1
        local row = rows[n]
        button:SetShown(row ~= nil)
        if row then
            if button.index ~= n then
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT",0,-(n-1)*rowHeight)
                button.index = n
            end
            button.title:SetText(row.name)
            button.detail:SetText(row.other and "Other character" or row.progress or "Progress unknown")
            button.points:SetText("+"..row.points.." LP")
            button.bar:Update(row.score,1)
            Theme:StyleAction(button,"normal",index == n)
        end
    end
end

local function RenderDetails()
    local rows, index = frame.rows, frame.index
    local y, used = 0, 0
    local function Line(text,size,color)
        used = used+1
        local label = frame.lines[used] or Label(frame.body,0,0,detailWidth-4,size,color)
        frame.lines[used] = label
        Theme:Font(label,size,size >= 15)
        label:SetTextColor(unpack(color))
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT",0,-y)
        label:SetText(text)
        label:Show()
        y = y+Theme:FitWrappedLabel(label)+12
    end
    local row = rows[index]
    if row then
        Line(row.name.."   +"..row.points.." LP",19,Theme.heading)
        Line(row.description,14,Theme.text)
        Line(row.other and "Other character" or row.left or "Progress unknown",15,Theme.accent)
        if row.partial then Line("Some objectives are unavailable. Check Legacy before traveling.",13,Theme.secondary) end
        for i, step in ipairs(row.steps) do Line(i..".  "..step,14,i == 1 and Theme.accent or Theme.text) end
    else
        Line(frame.partial and "Open Legacy (Y), then refresh. Challenge data is unavailable or incomplete."
            or "No unfinished point rewards found.",16,Theme.heading)
    end
    for i=used+1,#frame.lines do frame.lines[i]:Hide() end
    ResetScroll(frame.scroll,frame.body,y)
end

local function Refresh()
    if InCombatLockdown() then Suite.Print("Refresh Legacy Points after combat."); return end
    frame.rows, frame.partial = Guide:Scan()
    frame.index = 1
    frame.status:SetText(frame.partial and "Partial results   /   Open Legacy (Y) and refresh."
        or #frame.rows.." unfinished   /   Closest first by progress   /   Unknown progress and other characters follow.")
    ResetScroll(frame.list,frame.listBody,#frame.rows*rowHeight-4)
    RenderList(true)
    RenderDetails()
end
local function Create()
    frame = CreateFrame("Frame","WoWForeverSuiteLegacyGuide",UIParent,"BackdropTemplate")
    Guide.frame = frame
    table.insert(UISpecialFrames,frame:GetName())
    frame:SetSize(754,520)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    Suite.BindWindowDrag(frame,Suite.WindowDragHeader(frame,66,160),function(window)
        local position = Suite.Windows:CapturePosition(window)
        if position then Suite.db.legacyGuidePosition = {x=position.x,y=position.y} end
    end)
    Theme:Panel(frame,0.98)
    Label(frame,18,14,460,20,Theme.heading,"Legacy Points")
    frame.status = Label(frame,18,45,715,13,Theme.secondary)
    frame.refresh = Theme:ActionButton(frame,"Refresh",94,26,Refresh)
    frame.refresh:SetPoint("TOPLEFT",604,-14)
    frame.close = Theme:IconButton(frame,"Close Legacy Points",function() frame:Hide() end)
    frame.close:SetPoint("TOPRIGHT",-16,-15)
    frame.buttons, frame.lines = {}, {}
    frame.list = Suite.GUI:CreateSuiteScrollFrame(frame)
    frame.list:SetSize(listWidth,paneHeight)
    frame.list:SetPoint("TOPLEFT",18,-74)
    frame.listBody = CreateFrame("Frame",nil,frame.list)
    frame.listBody:SetSize(listWidth,paneHeight)
    frame.list:SetScrollChild(frame.listBody)
    frame.list:HookScript("OnVerticalScroll",function() RenderList(false) end)
    local function Select(self)
        frame.index = self.index
        RenderList(true)
        RenderDetails()
    end
    for i=1,math.ceil(paneHeight/rowHeight)+1 do
        local button = Theme:ActionButton(frame.listBody,"",listWidth,rowHeight-4,Select)
        frame.buttons[i] = button
        button.title = Label(button,10,5,listWidth-20,14,Theme.text)
        button.title:SetHeight(18)
        button.title:SetWordWrap(false)
        button.detail = Label(button,10,24,listWidth-106,13,Theme.secondary)
        button.points = Label(button,listWidth-84,24,74,13,Theme.accent)
        button.points:SetJustifyH("RIGHT")
        button.bar = Theme:Progress(button,listWidth,43)
        button:EnableMouseWheel(true)
        button:SetScript("OnMouseWheel",frame.list:GetScript("OnMouseWheel"))
    end
    frame.scroll = Suite.GUI:CreateSuiteScrollFrame(frame)
    frame.scroll:SetSize(detailWidth,paneHeight)
    frame.scroll:SetPoint("TOPLEFT",366,-74)
    frame.body = CreateFrame("Frame",nil,frame.scroll)
    frame.body:SetSize(detailWidth,paneHeight)
    frame.scroll:SetScrollChild(frame.body)
    frame:HookScript("OnHide",function()
        Suite.GUI:StopScrollDrag(frame.list)
        Suite.GUI:StopScrollDrag(frame.scroll)
    end)
end

SLASH_WFSLEGACY1 = "/wfslegacy"
SlashCmdList.WFSLEGACY = function()
    if frame and frame:IsShown() then frame:Hide(); return end
    if InCombatLockdown() then Suite.Print("Open Legacy Points after combat."); return end
    if not frame then Create() end
    local saved = Read(Suite.db.legacyGuidePosition)
    local x, y = 0, 0
    if type(saved) == "table" and type(Read(saved.x)) == "number" and type(Read(saved.y)) == "number"
        and math.abs(saved.x) <= 0.5 and math.abs(saved.y) <= 0.5 then
        x, y = saved.x * UIParent:GetWidth(), saved.y * UIParent:GetHeight()
    end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,"CENTER",x,y)
    Suite.ShowToolWindow(frame)
    Refresh()
end
