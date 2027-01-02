local Suite, equal = ...
local mod = Suite.AutoThanks
local oldClass, playerClass = UnitClass, "HUNTER"
UnitClass=function(unit)
    if unit == "player" then return "Localized class",playerClass end
end
equal(Suite.db.autoThanks, false, "auto thanks defaults off")
equal(Suite.InitializeDB({autoThanks=true}).autoThanks, true, "keep saved auto thanks")
equal(Suite.Profiles:Settings({autoThanks=true}).autoThanks, true, "profile remembers auto thanks")
local oldSpell, oldAura, oldParty, oldChat = C_Spell, C_UnitAuras, C_PartyInfo, C_ChatInfo
local oldInfo, oldTime, oldGUID, oldCombat = GetPlayerInfoByGUID, GetTime, UnitGUID, InCombatLockdown
local home, instance = LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
local now, guid, member, locked, combat = 100, "Player-2", 0, false, false
local sent, actions, secret = {}, {}, {secret=true}
local spell = "Power Word: Fortitude"
local mark = "Mark of the Wild"
local themes = {
    {1459,23028,"intellect","Thanks! Now I can spell Stranglethorn without looking!"},
    {19740,25782,"might","Thanks! Now I can put a little more muscle behind a swing!"},
    {19742,25894,"wisdom","My blue bar just started paying interest. Thanks!"},
    {20217,25898,"kings","Thanks! I guess I need a crown to go with these stats now!"},
    {20911,25899,"sanctuary","A little less ouch per punch now. Thanks!"},
    {19977,25890,"light","I've just been pre-approved for extra healing. Cheers!"},
    {1038,25895,"salvation","Thanks! Now my next crit can be our little secret."},
    {604,604,"dampen","You just switched me to decaf magic. Cheers!"},
    {1008,1008,"amplify","Thanks! You just turned the magic up to eleven!"},
}
local localized={}
for _, pair in ipairs(themes) do
    localized[pair[1]], localized[pair[2]] = "Buff "..pair[1], "Buff "..pair[2]
end
C_Spell = {
    GetSpellName=function(id)
        if id == 1243 then return spell end
        if id == 1126 then return mark end
        return localized[id]
    end,
    GetSpellLink=function(id)
        if id == 6756 then return "|cff71d5ff|Hspell:6756:0|h[Mark of the Wild (Rank 3)]|h|r" end
        return "|cff71d5ff|Hspell:1244:0|h[Power Word: Fortitude (Rank 2)]|h|r"
    end,
}
C_UnitAuras = {GetAuraCasterGUID=function(unit,id) if unit=="player" and id==7 then return guid end end}
C_PartyInfo = {IsGUIDInGroup=function(_,category) if member == secret then return secret end return member == category end}
UnitGUID = function() return "Player-1" end
GetTime = function() return now end
InCombatLockdown = function() return combat end
GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,"Mira","Other Realm" end
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    SendChatMessage=function(msg,channel,_,target)
        sent[#sent+1]=msg
        actions[#actions+1]=channel .. (target ~= nil and " " .. target or "")
    end,
    PerformEmote=function(token,target) actions[#actions+1]=token .. " " .. target end,
}
local registered
mod.events = {
    RegisterUnitEvent=function(_,event,unit) registered=event .. unit end,
    UnregisterAllEvents=function() registered=nil end,
    SetScript=function(self,key,fn) self[key]=fn end,
}
Suite.db.autoThanks=true
mod:Apply()
equal(registered,"UNIT_AURAplayer","only player aura events")
local aura = {name=spell,spellId=1244,isHelpful=true,auraInstanceID=7}
local function Fire(full)
    mod.events:OnEvent("UNIT_AURA","player",{isFullUpdate=full or false,addedAuras={aura,aura}})
end
Fire(true)
for _, value in ipairs({"Player-1","Creature-3",secret}) do guid=value; Fire() end
guid="Player-2"
for _, value in ipairs({1,2,secret}) do member=value; Fire() end
member=0
combat=true; Fire(); combat=false
locked=true; Fire(); locked=false
aura.name="Random proc"; Fire(); aura.name=spell
equal(#sent,0,"ignore full updates, self, NPCs, groups, secrets, combat, lockdown and procs")
equal(#actions,0,"no emote for ineligible buffs")
Fire()
equal(mod.panel,nil,"no popup for an eligible buff")
equal(actions[1],"WHISPER Mira-OtherRealm","automatically whisper only the caster")
equal(#actions,2,"one response per batch")
guid="Player-3"; Fire()
now=699; guid="Player-2"; Fire()
equal(#sent,1,"global and same-player throttles")
local seen={}
-- Three sets cover the ten shared themed lines plus both class jokes.
for i=1,18 do
    if i>1 then now=now+600; Fire() end
    equal(type(sent[i]),"string","respond after cooldown")
    equal(sent[i]:find(spell,1,true),nil,"omit ranked Fortitude even with a valid link")
    equal(sent[i]:find("Mira",1,true),nil,"caster only used for routing")
    if i<=12 then equal(seen[sent[i]],nil,"no early Fortitude repeat") end
    seen[sent[i]]=true
end
equal(seen["Wow! I can live forever now!"],true,"short Fortitude example")
equal(sent[1]:find("pet",1,true)~=nil,true,"hunter starts with a pet joke")
equal(sent[7]:find("pet",1,true)~=nil,true,"second hunter joke after one set")
aura.name, aura.spellId = mark, 6756
local short={}
for i=1,18 do
    now=now+600; Fire()
    local msg=sent[18+i]
    equal(msg:find("Mira") or msg:find(mark,1,true) or msg:find("Rank") or msg:find("[%[%]|%%]"),nil,"omit caster, spell, rank and markup")
    short[msg]=true
end
equal(short["I feel right at home in the wild now! Thanks!"],true,"short Mark of the Wild example")
for _, pair in ipairs(themes) do
    local drawn={}
    for i=1,18 do
        aura.name = localized[pair[i%2+1]]
        equal(mod.names[aura.name],pair[3],"localized base and greater versions share a theme")
        now=now+600; Fire()
        if i<=12 then equal(drawn[sent[#sent]],nil,"no repeated joke within a cycle") end
        drawn[sent[#sent]]=i
    end
    equal((drawn[pair[4]] or 0)%6~=0,true,"specific joke appears in a themed slot")
end
for _,case in ipairs({{"WARLOCK","imp"},{"WARRIOR","helmet"},{"ROGUE","lockpick"},
    {"PRIEST","prayer book"},{"MAGE","portal math"},{"SHAMAN","totem"},
    {"DRUID","squirrels"},{"PALADIN","oath"}}) do
    playerClass=case[1]
    aura.name=localized[1459]
    local found=false
    for i=1,12 do
        now=now+600; Fire()
        local msg=sent[#sent]
        if i%6==1 and msg:find(case[2],1,true) then found=true end
        equal(msg:find("cave",1,true),nil,"no assumed cave")
    end
    equal(found,true,"player class selected for "..case[1])
end
for _,token in ipairs({"WARRIOR","ROGUE",secret}) do
    playerClass=token
    aura.name=localized[19742]
    for i=1,12 do
        now=now+600; Fire()
        local msg=sent[#sent]
        equal(msg:find("blue bar just") or msg:find("refills") or msg:find("earned mana"),nil,"no assumed mana gain")
    end
end
UnitClass=oldClass
local cycle={}
for i=1,#sent do
    equal(actions[2*i-1],"WHISPER Mira-OtherRealm","whisper before emote")
    local action=actions[2*i]
    local token=action:match("^(%u+) Mira%-OtherRealm$")
    equal(token=="THANK" or token=="LOVE" or token=="CHEER",true,"targeted social emote")
    equal(action==actions[2*i-2],false,"no consecutive duplicate emotes")
    equal(cycle[token],nil,"all three emotes before repeating")
    cycle[token]=true
    if i%3==0 then cycle={} end
end
do
    local savedCount, counts = Suite.CountActivity, {}
    Suite.CountActivity = function(key) counts[key] = (counts[key] or 0) + 1 end
    local before = #sent
    mod.names[mark] = nil -- root spell name unavailable at login
    aura.name, aura.spellId = mark, 6756
    local function NewMark()
        mod.events:OnEvent("UNIT_AURA", "player", {isFullUpdate=false, addedAuras={aura}})
    end
    now = now + 600
    combat=true; NewMark(); combat=false
    mod.events:OnEvent("PLAYER_REGEN_ENABLED")
    equal(#sent,before,"no combat response or deferred whisper")
    equal(counts.thanksMarkAdded,nil,"combat never inspects Mark")
    NewMark()
    equal(#sent,before+1,"learned rank recognized without cached root name")
    equal(counts.thanksMarkRankFallback,1,"missing localization counted")
    equal(counts.thanksMarkAttempt,1,"one Mark response attempted")
    NewMark()
    equal(counts.thanksMarkGlobalCooldown,1,"global cooldown measured")
    now=now+6; NewMark()
    equal(counts.thanksMarkRepeat,1,"repeat caster measured")
    now=now+600
    mod.events:OnEvent("UNIT_AURA","player",{isFullUpdate=false,updatedAuraInstanceIDs={secret,7}})
    equal(counts.thanksMarkUpdated,1,"existing Mark update observed without replying")
    member=2; NewMark(); member=0
    equal(counts.thanksMarkGroupOrUnknown,1,"group suppression measured")
    locked=true; NewMark(); locked=false
    equal(counts.thanksMarkChatLocked,1,"chat lockdown measured")
    guid=secret; NewMark(); guid="Player-2"
    equal(counts.thanksMarkUnknown,1,"unknown caster measured")
    aura.spellId=secret; NewMark()
    equal(#sent,before+1,"refresh, restrictions and unreadable rank never cause a whisper")
    aura.spellId=21850; NewMark()
    equal(#sent,before+2,"Gift of the Wild has the same fallback")
    equal(counts.thanksHandlerError,nil,"restricted inputs do not throw")
    mod.names[mark] = "mark"
    Suite.CountActivity = savedCount
end
local beforeError=#actions
now=now+600
local attempts=0
C_ChatInfo.SendChatMessage=function()
    attempts=attempts+1
    error("whisper unavailable")
end
Fire(); Fire()
equal(attempts,1,"no retry or public fallback on whisper error")
equal(#actions,beforeError,"no emote after whisper error")
Suite.db.autoThanks=false
mod:Apply()
now=now+600; Fire()
equal(attempts,1,"disabled module stays silent")
equal(registered,nil,"disable stops listening")
mod.events=nil
C_Spell, C_UnitAuras, C_PartyInfo, C_ChatInfo = oldSpell, oldAura, oldParty, oldChat
GetPlayerInfoByGUID, GetTime, UnitGUID, InCombatLockdown = oldInfo, oldTime, oldGUID, oldCombat
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = home, instance
