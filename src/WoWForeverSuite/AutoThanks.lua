local _, Suite = ...
local Thanks = {}
Suite.AutoThanks = Thanks
table.insert(Suite.modules, Thanks)

-- Keep one copy of each line. Shuffle in place and avoid a repeat across refills.
local general = {
    "Thanks! The road ahead looks a little safer now.",
    "Just when I needed a boost! Thanks!",
    "Oh hey, I feel tougher already. Thanks!",
    "Thanks! I can take the scenic route now!",
    "You just made my day a little easier. Thanks!",
    "My next quest just got easier. Thanks!",
    "Thanks! You've put a little spring in my step.",
    "That was a nice surprise. I needed that extra edge! Cheers!",
    "Thanks! I might actually make it back with all this loot now.",
    "You just improved my odds. I owe you a drink!",
    "Thanks! I like my chances against that rare a lot better now.",
    "Look at me, all fancy now! Thanks!",
    "My buff bar just got a little prettier. Cheers!",
    "Thanks! Now I'm ready to go help someone else!",
    "I was going to sneak past. Now I'm tempted to fight! Thanks!",
    "Thanks! That red quest looks a little less red now.",
    "I was thinking of heading back. You've talked me into one more quest! Thanks!",
    "Thanks! Those last three boars look a lot more manageable now.",
    "I ordered a little help and got room service. Thanks!",
    "Thanks for stopping! That was just the boost I needed.",
    "Thanks! I'm ready for another round now.",
    "Thanks! I might make it to the zeppelin in one piece now!",
    "A little roadside magic and I'm back in business. Thanks!",
    "Thanks! That shortcut through the camp looks doable now.",
    "I was worried about the next pull. Feeling much better now! Thanks!",
    "Much obliged! The hunt just got a little easier.",
    "Thanks! Now I might get past the guards on that chest!",
    "I was one buff short of feeling brave. Thanks!",
    "A wild hero appeared just in time to save my quest! Thanks!",
    "Cheers! My odds just went from dicey to decent.",
    "Thanks! You've given me the confidence to pull one more.",
    "You just saved me a little trouble. Thanks!",
}
local themed = {
    fortitude = {
        "Wow! I can live forever now!",
        "Thanks! I didn't know my health bar went that far!",
        "I might actually survive my next bad idea now. Thanks!",
        "You just saved me a trip to the spirit healer. Cheers!",
        "Thanks! I just went up a size in health bars!",
        "I feel ten feet tall all of a sudden! Thanks!",
        "Thanks! Now I can survive a second bite from that bear.",
        "My health bar just outgrew its pants. Thanks!",
        "Thanks! That cliff looks a little shorter now.",
        "Thanks to you, my ghost finally gets a day off!",
    },
    intellect = {
        "I can finally read the quest text! Thanks!",
        "Thanks! Now I can count past ten with my boots on!",
        "I just had a thought! That's new. Thanks!",
        "Thanks! I just remembered where I parked my mount!",
        "I could feel my brain level up just then. Thanks!",
        "Thanks! Now I know exactly how I got lost in this cave.",
        "I finally figured out which end of the wand to point. Thanks!",
        "I can read the map now! Oh no, we've been going south. Thanks!",
        "Thanks! Now I can spell Stranglethorn without looking!",
        "Thanks! It just dawned on me that the quest giver is upstairs.",
    },
    mark = {
        "I feel right at home in the wild now! Thanks!",
        "Thanks! I just got a little better at everything!",
        "Thanks! I think I qualify for honorary druid status now.",
        "My whole character sheet just perked up! Thanks!",
        "Thanks! The squirrels will finally let me sit with them.",
        "A tree just nodded at me. That's a first! Thanks!",
        "Thanks! I'm one step closer to turning into a bear!",
        "Even my least favorite stat just got a raise. Thanks!",
        "Thanks! Suddenly I smell like pine needles and good decisions.",
        "I was hoping for one extra stat. You brought the whole forest! Thanks!",
    },
    thorns = {
        "Thanks! I can finally give hugs that come with a warning!",
        "Now I hit back without lifting a finger! Thanks!",
        "Thanks! That wolf's about to regret biting me this time.",
        "Thanks! Now I can pop balloons just by walking past them!",
        "My armor just grew teeth. Thanks!",
        "Thanks! I finally have a defense against surprise hugs.",
        "You just turned me into a walking briar patch. Cheers!",
        "Thanks! Now I actually want that boar to charge first.",
        "Thanks! Now I can win a fight by standing here looking delicious.",
        "I just got promoted to porcupine. Cheers!",
    },
    spirit = {
        "Thanks! My get-up-and-go just got back!",
        "Thanks! My spirits just went up in more ways than one!",
        "I feel refreshed and I haven't even sat down yet. Thanks!",
        "Thanks! My sit-down breaks just got shorter.",
        "At this rate I'll be ready for the next pull before I finish typing. Thanks!",
        "Thanks! Now I can save that last stale biscuit.",
        "My soul just took a very satisfying stretch. Thanks!",
        "Thanks! Even my ghost has a little more bounce now.",
        "Even standing still feels productive now. Cheers!",
        "Thanks! I can finally give this poor bench a break.",
    },
    ward = {
        "Thanks! I just forgot what I was afraid of!",
        "I can finally walk past that spooky fence. Thanks!",
        "Thanks! Now I get to choose which way I run!",
        "Thanks! For once I'll be the one standing still when everyone bolts.",
        "I just made eye contact with a spider. Couldn't do that before! Thanks!",
        "Thanks! My knees just stopped doing percussion.",
        "I feel exactly one dragon roar braver. Thanks!",
        "Thanks! I can finally open my repair bill.",
        "You just saved me from running into three more packs. Thanks!",
        "Thanks! Now I can save the screaming for the second roar.",
    },
    shadow = {
        "The shadows look a little less scary now. Thanks!",
        "Thanks! I can finally give that warlock a proper hello.",
        "Thanks! My own shadow just backed up a step.",
        "I feel ready for a staring contest with a voidwalker now. Thanks!",
        "Thanks! The dark will have to try a little harder now.",
        "I just heard a warlock sigh. Whatever you did worked! Thanks!",
        "Thanks! I can finally sleep with the lantern off.",
        "Thanks! Now I've got shade against the shade.",
        "I only packed sunscreen. Thanks for covering the night shift!",
        "Thanks! That next shadow bolt has an extra layer to get through now.",
    },
    might = {
        "Thanks! I just bent my sword trying to sheathe it!",
        "I can open my own pickle jars now. Thanks!",
        "Thanks! Suddenly my weapon feels like a breadstick.",
        "I flexed and my bracers popped off. That's new! Thanks!",
        "Thanks! Now I can renegotiate with that ogre.",
        "My swing just got a little too big for this road. Cheers!",
        "Thanks! I think I can get that stuck door open now.",
        "I just picked up my mount by mistake. Thanks!",
        "Thanks! One swing and the training dummy's asking for a break!",
        "Now I can carry everything from the bank in one trip. Thanks!",
    },
    wisdom = {
        "Thanks! My blue bar just got a refill plan.",
        "I can finally stop drinking every twelve feet. Thanks!",
        "Thanks! I can walk right past the water vendor now.",
        "My mana comes with free refills now. Cheers!",
        "Thanks! Now I can spend my water money on cake.",
        "I just earned mana while typing this. Thank you!",
        "Thanks! That last bottle of water might actually last me now.",
        "My blue bar just started paying interest. Thanks!",
        "Thanks! You've saved me from asking a mage for a keg.",
        "I can put the cork back in my mana potion now. Thanks!",
    },
    kings = {
        "Thanks! I guess I need a crown to go with these stats now!",
        "Now that I'm royalty, I decree shorter hearthstone cooldowns! Thanks!",
        "Thanks! I can finally order the bard to play something else.",
        "Thanks! Do I have to wave with just my wrist now?",
        "You've just promoted my mount to royal carriage. Thanks!",
        "Now I can dub thee Knight of the Roadside Buff. Cheers!",
        "Thanks! My stats just joined the nobility.",
        "Thanks! I suddenly feel qualified to run a small kingdom.",
        "Thanks! I can finally claim that throne at the inn.",
        "Seven copper to my name and suddenly I'm royalty. Many thanks!",
    },
    sanctuary = {
        "Thanks! I just got a little harder to dent.",
        "A little less ouch per punch now. Thanks!",
        "Thanks! You've turned me into a very small fortress.",
        "I can take a few more lumps now. Cheers!",
        "Thanks! My next trip to the blacksmith just got cheaper.",
        "That gnoll just complained about the extra padding. Thanks!",
        "Thanks! Now I can wade a little deeper into the murlocs.",
        "I feel like you just wrapped me in a cathedral. Thanks!",
        "Thanks! My next bruise just got downgraded.",
        "The wolves will have to chew a little longer now. Cheers!",
    },
    light = {
        "Thanks! A little holy patchwork goes a lot further now.",
        "The next paladin who heals me is going to feel extra talented now. Thanks!",
        "Thanks! My scrapes just qualified for the deluxe cure.",
        "I've just been pre-approved for extra healing. Cheers!",
        "Thanks! My dents are easier for a paladin to buff out now.",
        "Thanks! Now even a quick flash of healing goes further.",
        "My next holy heal just got a little extra gravy. Thanks!",
        "Thanks! I feel like a magnet for paladin heals now.",
        "Thanks! My health bar just put out a welcome mat for the Light.",
        "You've turned me into a better patient for the next paladin. Thanks!",
    },
    salvation = {
        "Thanks! Now I can let the tank have the spotlight.",
        "I just slid down the monster's guest list. Thanks!",
        "Thanks! My name looks much better down here on the threat meter.",
        "I can finally sneeze without pulling aggro. Cheers!",
        "Thanks! Now the tank can win our contest for who gets punched.",
        "My attacks just learned to use their indoor voices. Thanks!",
        "Thanks! I just got moved to the back of the hate queue.",
        "I feel much less punchable now. Thank you!",
        "Thanks! I was getting a little too popular with the local wildlife.",
        "Thanks! Now my next crit can be our little secret.",
    },
    dampen = {
        "Thanks! You just turned the volume down on that fireball.",
        "A little less zap in my day now. Cheers!",
        "Thanks! That lightning should only tickle now.",
        "My eyebrows might actually survive the next mage now. Thanks!",
        "Thanks! I can order my fireballs lukewarm now.",
        "Even the sparks sound quieter already. Thank you!",
        "Thanks! Now I've got a raincoat for the next spell shower.",
        "You just switched me to decaf magic. Cheers!",
        "Thanks! My hair might finally lie flat after a lightning bolt.",
        "Thanks! Incoming spells just lost a little of their kick.",
    },
    amplify = {
        "Thanks! You just turned the magic up to eleven!",
        "My next heal is going to need a bigger bottle now. Cheers!",
        "Thanks! Now I can get more out of a heal and a lot more out of a mistake.",
        "I ordered a small heal and you upgraded me to a large. Thanks!",
        "Thanks! My next heal just got as spicy as the fireballs.",
        "Thanks! Now I can make my healer look good.",
        "Thanks! Magic just got a lot louder around here.",
        "I think I can hear the heals coming now. Cheers!",
        "Thanks! A little healing goes a long way now. So does lightning.",
        "My next heal comes with a cherry on top now. Thanks!",
    },
}
local emotes = { "THANK", "LOVE", "CHEER" }

-- Split shared catalog families here without changing reminder or spell selection rules.
local themeByRoot = {
    [19740] = "might",     [25782] = "might",
    [19742] = "wisdom",    [25894] = "wisdom",
    [20217] = "kings",     [25898] = "kings",
    [20911] = "sanctuary", [25899] = "sanctuary",
    [19977] = "light",     [25890] = "light",
    [1038] = "salvation",  [25895] = "salvation",
    [604] = "dampen",      [1008] = "amplify",
}

local function Draw(lines)
    local n = lines.left or #lines
    if n == 0 then
        -- The previous cycle ended at index one.
        n = #lines
        local other = math.random(2, n)
        lines[other], lines[n] = lines[n], lines[other]
    else
        local i = math.random(n)
        lines[i], lines[n] = lines[n], lines[i]
    end
    lines.left = n - 1
    return lines[n]
end

local readable = Suite.IsReadable
local function Clean(s)
    return readable(s) and type(s) == "string" and #s > 0 and not s:find("[%c|]")
end

-- Localized names also match higher ranks. Ignore passive party auras and procs.
local function Families()
    local names = {}
    for _, family in ipairs(Suite.BuffCatalog) do
        if family.group and not family.party then
            for _, id in ipairs(family.roots) do
                local name = C_Spell.GetSpellName(id)
                if Clean(name) then names[name] = themeByRoot[id] or family.key end
            end
        end
    end
    return names
end

local recent, nextSend = {}, 0
local function OutsideGroup(guid, category)
    if not readable(category) or type(category) ~= "number" then return false end
    local member = C_PartyInfo.IsGUIDInGroup(guid, category)
    return readable(member) and member == false
end

local function Respond(aura, family, now)
    local id = aura.auraInstanceID
    if not readable(id) or type(id) ~= "number" then return end
    local guid = C_UnitAuras.GetAuraCasterGUID("player", id)
    if not Clean(guid) or not guid:match("^Player%-") then return end
    local me = UnitGUID("player")
    if not Clean(me) or guid == me or (recent[guid] or 0) > now then return end
    if not OutsideGroup(guid, LE_PARTY_CATEGORY_HOME) or not OutsideGroup(guid, LE_PARTY_CATEGORY_INSTANCE) then return end
    local _, _, _, _, _, name, realm = GetPlayerInfoByGUID(guid)
    if not Clean(name) or not readable(realm) or type(realm) ~= "string" or realm:find("[%c|]") then return end
    local target = realm == "" and name or name .. "-" .. realm:gsub("%s", "")
    local chat = C_ChatInfo
    local locked = chat.InChatMessagingLockdown()
    if not readable(locked) or locked ~= false or type(chat.SendChatMessage) ~= "function" then return end
    -- Each family leads with five jokes, then draws one shared line.
    local pool = themed[family]
    if pool then
        pool.turn = ((pool.turn or 0) + 1) % 6
        if pool.turn == 0 then pool = general end
    end
    local message = Draw(pool or general)

    -- Never fall back to public chat or retry a rejected whisper.
    for key, expiry in pairs(recent) do if expiry <= now then recent[key] = nil end end
    recent[guid], nextSend = now + 600, now + 5
    chat.SendChatMessage(message, "WHISPER", nil, target)
    if type(chat.PerformEmote) == "function" then chat.PerformEmote(Draw(emotes), target) end
    return true
end

local function OnAura(_, event, unit, update)
    if event ~= "UNIT_AURA" or not Thanks.names or not Suite.db.autoThanks then return end
    if not readable(unit) or unit ~= "player" or not readable(update) or type(update) ~= "table"
        or not readable(update.isFullUpdate) or update.isFullUpdate ~= false then return end
    local added = update.addedAuras
    if not readable(added) or type(added) ~= "table" then return end
    local combat = InCombatLockdown()
    if not readable(combat) or combat ~= false then return end
    local now = GetTime()
    if not readable(now) or type(now) ~= "number" or now < nextSend then return end
    for _, aura in ipairs(added) do
        if readable(aura) and type(aura) == "table" and readable(aura.isHelpful) and aura.isHelpful == true and Clean(aura.name) then
            local family = Thanks.names[aura.name]
            if family and Respond(aura, family, now) then return end
        end
    end
end

function Thanks:Apply()
    if not Suite.db.autoThanks then
        if self.events then self.events:UnregisterAllEvents() end
        self.names = nil
    elseif not self.names and C_Spell and C_Spell.GetSpellName and C_UnitAuras and C_UnitAuras.GetAuraCasterGUID
        and C_PartyInfo and C_PartyInfo.IsGUIDInGroup and GetPlayerInfoByGUID and C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        self.events = self.events or CreateFrame("Frame")
        self.names = Families()
        self.events:SetScript("OnEvent", function(...) pcall(OnAura, ...) end)
        self.events:RegisterUnitEvent("UNIT_AURA", "player")
    end
end
