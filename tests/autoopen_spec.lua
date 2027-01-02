local Suite,equal,Frame,SetCombat=...
local open=Suite.AutoOpen
local names={"CreateFrame","C_Container","C_Item","ItemLocation","C_Timer","UnitIsDeadOrGhost","GetCursorInfo",
    "UnitCastingInfo","UnitChannelInfo","SpellIsTargeting","GetNumLootItems","NUM_TOTAL_EQUIPPED_BAG_SLOTS",
    "MerchantFrame","BankFrame","BankPanel","GuildBankFrame","MailFrame","TradeFrame","AuctionHouseFrame","AuctionFrame",
    "ItemInteractionFrame","ScrappingMachineFrame","ItemUpgradeFrame","LootFrame","C_TooltipInfo","ITEM_OPENABLE","EventRegistry","Enum","GetLootSlotType","LootSlot","GetInventoryItemID"}
local saved,state={},{}
for _,key in ipairs(names)do saved[key]=_G[key]end
for key,value in pairs(open)do state[key]=value end
local oldDB,oldPending=Suite.db,Suite.pending
Suite.db,Suite.pending=Suite.InitializeDB(nil),{}
local timers,made,calls={},0,{}
C_Timer={NewTimer=function(delay,callback)local t={delay=delay,callback=callback,Cancel=function(self)self.cancelled=true end};timers[#timers+1]=t;return t end}
local function Drain()local work=timers;timers={};for _,t in ipairs(work)do if not t.cancelled then t.callback()end end end
local function Pending()local n=0;for _,t in ipairs(timers)do if not t.cancelled then n=n+1 end end;return n end
CreateFrame=function()assert(not InCombatLockdown());made=made+1;return Frame()end
for i=14,#names do _G[names[i]]=nil end
local free,family,dead,cursor,casting,targeting,loot=1,0,false,nil,nil,false,0
NUM_TOTAL_EQUIPPED_BAG_SLOTS=1
UnitIsDeadOrGhost=function()return dead end;GetCursorInfo=function()return cursor end
UnitCastingInfo=function()return casting end;UnitChannelInfo=function()end
SpellIsTargeting=function()return targeting end;GetNumLootItems=function()return loot end
local items={[1]={itemID=100,stackCount=1,hasLoot=true,isLocked=false,guid="first"},[2]={itemID=101,stackCount=1,hasLoot=true,isLocked=false,guid="second"}}
local reject,recycle=false,false
local reads=0
C_Container={GetContainerNumSlots=function(bag)return bag==0 and 4 or 0 end,
    GetContainerNumFreeSlots=function()return free,family end,
    GetContainerItemInfo=function(_,slot)
        reads=reads+1
        if recycle and reads==2 then items[slot].guid="replaced"end
        return items[slot]
    end,
    UseContainerItem=function(bag,slot)
        assert(not InCombatLockdown());calls[#calls+1]={bag,slot}
        if reject then error("native request rejected")end
    end}
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot)return {bag=bag,slot=slot}end}
C_Item={GetItemGUID=function(location)return items[location.slot] and items[location.slot].guid end}
local tooltips,tipReads,tipReject,tipChange={},0,false,false
ITEM_OPENABLE="<Right Click to Open>"
C_TooltipInfo={GetBagItem=function(bag,slot)
    tipReads=tipReads+1
    assert(bag==0,"native opening tooltip must use the carried bag")
    if tipReject then error("tooltip unavailable")end
    local data=tooltips[slot]
    if tipChange then tooltips[slot]=nil end
    return data
end}
local callbacks={}
EventRegistry={RegisterCallback=function(_,event,callback,owner)
    assert(owner==open); assert(not callbacks[event],"duplicate loot-hide observer")
    callbacks[event]=callback
end,UnregisterCallback=function(_,event,owner)assert(owner==open);callbacks[event]=nil end}
-- A clam's explicit native opening prompt is sufficient even without hasLoot.
items[3]={itemID=5523,stackCount=1,hasLoot=false,isLocked=false,guid="clam"}
tooltips[3]={id=5523,lines={{leftText="Small Barnacled Clam"},{leftText=ITEM_OPENABLE}}}
equal(open:Candidate(0,3).id,5523,"native openable clam is recognized without the loot flag")
local english=ITEM_OPENABLE
do
    local original = tooltips[3]
    C_Item.IsItemDataCachedByID = function() return true end
    tooltips[3] = { id=5523, dataInstanceID=812, lines={{leftText="Item"},{leftText="Description"}} }
    local before = tipReads
    open:Candidate(0,3,false,{})
    open:Candidate(0,3,false,{})
    equal(tipReads, before+1, "unchanged confirmed negatives reuse the tooltip result")
    open.active=true
    local single = {slots={}}
    open:Candidate(0,3,false,single)
    equal(single[5523],3,"a single carried stack points directly to its slot")
    open.carried = single
    open:OnEvent("ITEM_DATA_LOAD_RESULT",5523,true)
    equal(open.timer,nil,"duplicate load for one confirmed stack schedules no work")
    open.carried = nil
    open:OnEvent("ITEM_DATA_LOAD_RESULT",5523,true)
    open:Candidate(0,3,false,{})
    equal(tipReads,before+1,"duplicate successful item loads preserve confirmed negatives")
    C_Item.IsItemDataCachedByID = nil
    open:OnEvent("PLAYER_REGEN_DISABLED")
    open:Candidate(0,3,false,{})
    open:OnEvent("LOOT_CLOSED")
    open:Candidate(0,3,false,{})
    equal(tipReads,before+1,"loot closure and combat preserve confirmed stack checks")
    items[3].guid="replacement"
    open:Candidate(0,3,false,{})
    equal(tipReads, before+2, "same item in a different physical stack is rechecked")
    tooltips[3].lines[2].leftText=ITEM_OPENABLE
    equal(open:Candidate(0,3,true).id,5523,"manual inspection bypasses negative cache")
    open.active=true
    open:OnEvent("TOOLTIP_DATA_UPDATE",812)
    equal(open:Candidate(0,3,false,{}).id,5523,"matching tooltip updates retire a negative classification")
    open:Cancel();open.active=nil
    tooltips[3]={id=5523,dataInstanceID=813,lines={{leftText="Clam"}}}
    open:Candidate(0,3,false,{slots={},stamp=10})
    local probes=tipReads
    open.active=true
    open:OnEvent("ITEM_UNLOCKED",0,1)
    open:OnEvent("ITEM_DATA_LOAD_RESULT",777,true)
    open.active=nil
    local delta={slots={},stamp=12.3,loot={[123]=true}}
    open:Candidate(0,3,false,delta)
    equal(tipReads,probes,"an unrelated loot burst can fold one sparse result")
    equal(delta.unresolved[5523],true,"sparse result remains pending")
    open:Candidate(0,3,false,delta)
    equal(tipReads,probes+1,"a folded result cannot suppress repeated retries")
    delta.stamp=16.3
    open:Candidate(0,3,false,delta)
    equal(tipReads,probes+2,"an old sparse result expires even without metadata updates")
    delta.loot[5523]=true
    tooltips[3].lines[2]={leftText=ITEM_OPENABLE}
    equal(open:Candidate(0,3,false,delta).id,5523,"matching loot always probes the current prompt")
    open:Cancel()
    items[3].guid="clam";tooltips[3]=original
end
ITEM_OPENABLE="<Zum Öffnen rechtsklicken>";tooltips[3].lines[2].leftText=ITEM_OPENABLE
equal(open:Candidate(0,3).id,5523,"opening prompt comparison uses the client's localized text")
ITEM_OPENABLE=english;tooltips[3].lines[2].leftText=ITEM_OPENABLE
tooltips[3].id=100
equal(open:Candidate(0,3),nil,"a tooltip for a different item cannot authorize opening")
tooltips[3].id=5523;tooltips[3].lines[2].leftText="Use: Restore health"
equal(open:Candidate(0,3),nil,"generic use text never qualifies as an opening prompt")
tooltips[3].lines[2].leftText={secret=true}
equal(open:Candidate(0,3),nil,"restricted tooltip text is not compared or used")
tooltips[3].lines={secret=true}
equal(open:Candidate(0,3),nil,"restricted tooltip lines cannot authorize opening")
tooltips[3]={secret=true}
equal(open:Candidate(0,3),nil,"restricted tooltip data cannot authorize opening")
tooltips[3]={id=5523,lines={{leftText=ITEM_OPENABLE}}}
items[3].hasLoot={secret=true}
local readCount=tipReads
equal(open:Candidate(0,3),nil,"restricted loot flags cannot be bypassed by tooltip scanning")
equal(tipReads,readCount,"restricted loot flags do not query an alternate signal")
items[3].hasLoot=false;items[3].isLocked=true
equal(open:Candidate(0,3),nil,"a locked clam is never opened through the fallback")
items[3].isLocked=false;tipReject=true
equal(open:Candidate(0,3),nil,"rejected native tooltip queries are contained")
tipReject=false
local nativeTooltip=C_TooltipInfo.GetBagItem;C_TooltipInfo.GetBagItem=nil
equal(open:Candidate(0,3),nil,"missing tooltip API leaves unknown clams alone")
equal(open:Candidate(0,1).id,100,"native loot flag remains sufficient without tooltip API")
C_TooltipInfo.GetBagItem=nativeTooltip;items[3],tooltips[3]=nil,nil;tipReads=0
equal(open:Candidate(0,1),nil,"wait for lock information when the tooltip is pending")
tooltips[1]={lines={{leftText=ITEM_OPENABLE},{leftText="|cffff0000Locked (75)|r"}}}
equal(open:Candidate(0,1),nil,"loot flag and opening prompt cannot override a lock")
local oldLocked=LOCKED
LOCKED="Verschlossen"
items[1].hasLoot=false
tooltips[1].lines={{leftText=LOCKED},{leftText=ITEM_OPENABLE}}
equal(open:Candidate(0,1),nil,"localized lock before a prompt also blocks tooltip-only opening")
LOCKED=oldLocked
items[1].hasLoot=true
tooltips[1].lines[1].leftText="Unlocked"
equal(open:Candidate(0,1).id,100,"an unlocked container is eligible again")
tooltips[1],tooltips[2]={lines={{leftText="First"}}},{lines={{leftText="Second"}}}
SetCombat(false);open:Apply()
equal(made,0,"auto-open default off constructs nothing");equal(Pending(),0,"auto-open default off queues nothing")
Suite.db.autoOpenContainers=true;SetCombat(true);open:Apply()
equal(made,0,"auto-open construction defers during combat")
SetCombat(false);Suite.pending.autoOpen();Suite.pending.autoOpen=nil
free=0;Drain();equal(#calls,0,"full regular bags do not open containers")
free=1;family=32;open:Queue();Drain();equal(#calls,0,"specialty-only free slots do not permit opening")
family=0;free={secret=true};open:Queue();Drain();equal(#calls,0,"restricted free counts do not authorize opening")
free=1
do
    local created, moved = 0, 0
    ItemLocation.CreateEmpty = function()
        created = created + 1
        return {
            SetBagAndSlot = function(self, bag, slot) self.bag, self.slot = bag, slot; moved = moved + 1 end,
            GetBagAndSlot = function(self) return self.bag, self.slot end,
        }
    end
    items[1].hasLoot, items[2].hasLoot = false, false
    open:Queue(); Drain()
    equal(created, 1, "background walk creates a single item location")
    equal(moved, 2, "same cursor visits both occupied slots")
    local stale = { SetBagAndSlot = function() end, GetBagAndSlot = function() return 0, 2 end }
    items[1].hasLoot = true
    equal(open:Candidate(0, 1, false, {}, stale).guid, "first", "stale cursor falls back to a fresh location")
    ItemLocation.CreateEmpty = nil
    -- The inventory timer is newer than Auto Open's settling timer.
    -- A slot changing after the shared read must never be used.
    local saved = items[1]
    open:Queue()
    Suite.Inventory:QueueRead(function(pass)
        assert(pass.read, "Auto Open should join the pending read")
        pass.read(0, 1)
        items[1] = {itemID=200,stackCount=1,hasLoot=true,isLocked=false,guid="swap"}
    end)
    Drain()
    equal(#calls, 0, "final live read rejects a different item after the shared scan")
    items[1] = saved
    items[2].hasLoot = true
end
items[1].hasLoot=false;items[2].isLocked=true;open:Queue();Drain();equal(#calls,0,"ordinary items and locked containers are skipped")
items[1].hasLoot=true;items[2].isLocked=false
items[1].itemID={secret=true};items[2].hasLoot=false;open:Queue();Drain();equal(#calls,0,"restricted item identity is skipped")
items[1].itemID=100;items[1].guid=nil;open:Queue();Drain();equal(#calls,0,"unknown physical item identity is skipped")
items[1].guid="first"
for _,context in ipairs({"MerchantFrame","BankFrame","MailFrame","TradeFrame","AuctionHouseFrame"})do
    _G[context]={IsShown=function()return true end};open:Queue();Drain()
    equal(#calls,0,context.." prevents context-sensitive item use");_G[context]=nil
end
-- Native BankPanel is locally shown even while its parent bank is hidden.
local bankOpen=false
_G.BankFrame={IsShown=function()return bankOpen end}
_G.BankPanel={IsShown=function()return true end,IsVisible=function()return bankOpen end}
equal(open:Idle(),true,"a locally shown bank child under a closed bank cannot block opening")
bankOpen=true;local idle,bankReason=open:Idle()
equal(idle,false,"the actual open bank still blocks item use")
equal(bankReason,"BankFrame open or state unavailable","the bank root remains the authoritative context guard")
_G.BankPanel.IsVisible=function()return false end
equal(open:Idle(),false,"an open bank root still blocks when its child is not visible")
open:OnEvent("BANKFRAME_OPENED")
do
    local before = reads
    open.negatives = { [1]={id=100} }
    for i=1,50 do open:OnEvent("ITEM_UNLOCKED",0,1); open:OnEvent("ITEM_DATA_LOAD_RESULT",100,true) end
    equal(open.negatives,nil,"paused bank changes cannot retain stale negatives")
    equal(reads,before,"bank notifications never read carried slots")
    equal(Pending(),0,"bank notifications start no workers")
    bankOpen=false; dead=true
    open:OnEvent("BANKFRAME_CLOSED")
    equal(Pending(),1,"closing the bank schedules one fresh worker")
    Drain(); dead=false
    equal(open.bankPaused,nil,"bank close resumes event handling")
end
do
    local before = reads
    MerchantFrame = {IsShown=function()return true end}
    open:OnEvent("MERCHANT_SHOW")
    open.negatives = { [1]={id=100} }
    open:OnEvent("ITEM_UNLOCKED",0,1)
    open:OnEvent("BAG_UPDATE_DELAYED")
    equal(open.negatives,nil,"merchant suppression discards stale results")
    open.negatives = { [1]={id=100,loaded=true,guid="one",token=12}, [2]={id=101,loaded=true,guid="two",token=13} }
    open:OnEvent("TOOLTIP_DATA_UPDATE",12)
    equal(open.negatives[1],nil,"matching metadata retires a paused result")
    equal(open.negatives[2].id,101,"unrelated confirmed stack survives a merchant visit")
    C_Item.IsItemDataCachedByID=function() return true end
    open:OnEvent("ITEM_DATA_LOAD_RESULT",101,true)
    equal(open.negatives[2].id,101,"duplicate confirmed merchant loads preserve a tokenized result")
    C_Item.IsItemDataCachedByID=nil
    open:OnEvent("ITEM_UNLOCKED",0,2)
    equal(open.negatives,nil,"slot unlock invalidates even a loaded result")
    equal(reads,before,"merchant pause avoids all slot reads")
    equal(Pending(),0,"merchant pause starts no worker")
    open.negatives = { [2]={id=101,loaded=true,guid="two",token=13} }
    open:OnEvent("BAG_UPDATE_DELAYED")
    MerchantFrame=nil
    open:OnEvent("MERCHANT_CLOSED")
    open:OnEvent("MERCHANT_CLOSED")
    equal(Pending(),1,"duplicate merchant closes share one wake")
    open:OnEvent("TOOLTIP_DATA_UPDATE",13)
    equal(open.negatives[2],nil,"updates during merchant close settling invalidate retained results")
    dead=true; Drain(); dead=false
    local enum, kind, link = Enum, GetLootSlotType, GetLootSlotLink
    Enum={LootSlotType={Item=1,Money=2}}
    GetLootSlotType=function()return 2 end
    open.carried={slots={}}
    loot=1; open:OnEvent("LOOT_READY"); loot=0; open:OnEvent("LOOT_CLOSED")
    equal(Pending(),0,"known coin-only loot can skip an idle close")
    GetLootSlotType=function()return 1 end
    GetLootSlotLink=function()return "|Hitem:123:0|h" end
    loot=1; open:OnEvent("LOOT_READY"); loot=0; open:OnEvent("LOOT_CLOSED")
    equal(open.pendingLoot[123],true,"readable item loot targets the settling worker")
    open:OnEvent("LOOT_CLOSED")
    local run, delivered = open.Run
    open.Run=function(_,ids,dirty,pass,hint) delivered=hint end
    Drain()
    open.Run=run
    equal(delivered and delivered[123],true,"duplicate close preserves loot through worker dispatch")
    equal(open.pendingLoot,nil,"dispatched hint is consumed")
    open:Cancel()
    GetLootSlotLink=function()return {secret=true} end
    loot=1; open:OnEvent("LOOT_READY"); loot=0; open:OnEvent("LOOT_CLOSED")
    equal(open.pendingLoot,nil,"restricted loot keeps normal fallback")
    equal(Pending(),1,"unknown loot still checks bags")
    open:Cancel()
    Enum, GetLootSlotType, GetLootSlotLink = enum, kind, link
end
bankOpen=false;_G.BankPanel.IsVisible=function()return true end
equal(open:Idle(),false,"a genuinely visible bank child still blocks")
_G.BankPanel.IsVisible=function()return {secret=true}end
equal(open:Idle(),false,"unknown effective bank visibility remains conservative")
_G.BankPanel.IsShown=function()return false end;_G.BankPanel.IsVisible=nil
equal(open:Idle(),false,"a missing effective-visibility method cannot fall back to an unrelated local flag")
_G.BankPanel.IsShown=function()return true end
_G.BankPanel.IsVisible=function()return false end
dead=true;open:Queue();Drain();equal(#calls,0,"dead player cannot auto-open");dead=false
cursor="item";open:Queue();Drain();equal(#calls,0,"held cursor item prevents opening");cursor=nil
casting="cast";open:Queue();Drain();equal(#calls,0,"player cast prevents opening");casting=nil
targeting=true;open:Queue();Drain();equal(#calls,0,"spell targeting prevents opening");targeting=false
targeting=nil;equal(open:Idle(),true,"successful nil targeting result means no active targeting")
local nativeTargeting=SpellIsTargeting;SpellIsTargeting=nil
equal(open:Idle(),false,"missing targeting API must not be confused with a successful nil")
SpellIsTargeting=function()error("targeting unavailable")end
equal(open:Idle(),false,"rejected targeting API still prevents item use")
SpellIsTargeting=function()return {secret=true}end
equal(open:Idle(),false,"restricted targeting result cannot be treated as nil")
SpellIsTargeting=nativeTargeting;targeting=false
loot=1;open:Queue();Drain();equal(#calls,0,"existing loot prevents another container use");loot=0
reads=0;recycle=true;open:Queue();Drain();equal(#calls,0,"recycled slot identity is rechecked before native use");recycle=false
items[1].guid="first";items[2].hasLoot=true
open:Queue();Drain();equal(#calls,1,"exactly one container is opened at a time")
equal(calls[1][1],0,"auto-open uses carried bags only");equal(calls[1][2],1,"auto-open uses revalidated slot")
loot=1;open:OnEvent("LOOT_OPENED");open:OnEvent("BAG_UPDATE_DELAYED");Drain();Drain()
equal(#calls,1,"loot window pauses serial opening")
loot=0;free=0;open:OnEvent("LOOT_CLOSED");Drain();equal(#calls,1,"free space is rechecked after each container")
free=1;open:OnEvent("BAG_UPDATE_DELAYED");Drain();equal(#calls,2,"next eligible container opens after loot closes")
equal(calls[2][2],2,"unchanged first stack is not retried")
Drain();Drain();equal(#calls,2,"settling timer cannot retry failed unchanged containers")
equal(Pending(),0,"finished scan leaves no idle polling timers")
C_Container.GetContainerItemID=function(_,slot) return items[slot] and items[slot].itemID end
open:Queue(); Drain()
do
    local sizes, info, ids = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo, C_Container.GetContainerItemID
    local otherReads = 0
    C_Container.GetContainerNumSlots=function(bag) return bag == 1 and 2 or sizes(bag) end
    C_Container.GetContainerItemInfo=function(bag,slot)
        if bag==1 then otherReads=otherReads+1; return nil end
        return info(bag,slot)
    end
    C_Container.GetContainerItemID=function(bag,slot) if bag==0 then return ids(bag,slot) end end
    open:Queue(); Drain()
    otherReads=0
    open:Queue(100)
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    equal(otherReads,0,"a metadata retry mixed with known changes preserves unrelated bags")
    open:OnEvent("UNIT_SPELLCAST_STOP","player"); Drain()
    equal(otherReads,0,"cast-only wake skips settled empty bags")
    open.pendingLoot={}
    open:OnEvent("LOOT_CLOSED"); Drain()
    equal(otherReads,0,"coin-only wake skips settled empty bags")
    open:OnEvent("ITEM_UNLOCKED",0,4); Drain()
    equal(otherReads,0,"a newly unlocked location targets only its bag")
    open:OnEvent("ITEM_UNLOCKED",0,4); open:OnEvent("LOOT_CLOSED"); Drain()
    equal(otherReads>0,true,"unlock alone cannot narrow a separate loot wake")
    otherReads=0
    local oldEnum = Enum
    Enum = { BagIndex = { Keyring = -1, CharacterBankTab_1 = 6, AccountBankTab_9 = 23 } }
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE",-1); open:OnEvent("BAG_UPDATE",23)
    open:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    equal(otherReads,0,"known bank and keyring events preserve a carried delta")
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE",-99)
    open:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    equal(otherReads>=2,true,"unknown negative containers require a full walk")
    otherReads, Enum = 0, oldEnum
    open.tooltipWait = { [987654] = 100 }
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    equal(otherReads,0,"settled Auto Open skips an unchanged bag")
    equal(open.tooltipWait[987654],100,"partial scans preserve unresolved tooltip subscriptions for carried items")
    local index = open.carried
    open:OnEvent("LOOT_CLOSED")
    open:OnEvent("BAG_UPDATE",0)
    open:OnEvent("LOOT_CLOSED")
    open:OnEvent("BAG_UPDATE_DELAYED")
    open:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP","player")
    equal(open.carried,index,"ordinary loot closures retain the completed bag index")
    equal(Pending(),1,"loot, settled bags and channel completion share a worker")
    Drain()
    equal(otherReads,0,"overlapping loot events still skip unchanged bags")
    open.pendingLoot={[101]=true}
    open:OnEvent("LOOT_CLOSED")
    open:Queue(100)
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    equal(otherReads,0,"a pending loot retry merges into the settled bag delta")
    open:Queue(100); open.pendingLoot={[101]=true}; open:OnEvent("LOOT_CLOSED"); Drain()
    equal(otherReads>0,true,"without bag signals a loot retry still searches all bags")
    otherReads=0
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE_DELAYED")
    open:OnEvent("UNIT_SPELLCAST_STOP","player")
    Drain()
    equal(otherReads,0,"cast completion does not promote a known bag burst")
    local shared
    Suite.Inventory:QueueRead(function(pass) shared = pass.read ~= nil end)
    Suite.Inventory:MarkWorldEntry()
    open:OnEvent("PLAYER_ENTERING_WORLD")
    equal(Pending(), 1, "world entry extends one existing inventory timer")
    Drain()
    equal(shared, nil, "pending reads yield past the loading frame")
    Drain()
    equal(shared, true, "world entry shares the inventory reader")
    equal(Pending(), 1, "auto open runs separately after the supply readers")
    equal(open.carried, nil, "entry does not reuse a stale inventory index")
    Drain()
    equal(type(open.carried), "table", "world walk completes from live slots")
    Suite.Inventory:QueueRead(function() end)
    Suite.Inventory:MarkWorldEntry()
    open:OnEvent("PLAYER_ENTERING_WORLD")
    Drain(); Drain()
    equal(Pending(), 1, "second entry reaches the delayed auto walk")
    SetCombat(true); open:OnEvent("PLAYER_REGEN_DISABLED")
    equal(Pending(), 0, "combat cancels the separate auto walk")
    Drain()
    equal(open.carried, nil, "cancelled entry cannot publish a stale index")
    SetCombat(false); open:OnEvent("PLAYER_REGEN_ENABLED"); Drain()
    equal(type(open.carried), "table", "combat recovery rebuilds the live index")
    otherReads = 0
    open:OnEvent("UNIT_SPELLCAST_STOP","player")
    local before = open.carried
    SetCombat(true); open:OnEvent("PLAYER_REGEN_DISABLED")
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE_DELAYED")
    equal(open.carried,before,"settled combat entry retains the completed index")
    equal(Pending(),0,"combat bag signals do not schedule opening")
    SetCombat(false); open:OnEvent("PLAYER_REGEN_ENABLED"); Drain()
    equal(otherReads,0,"combat recovery rechecks dirty bags and skips unchanged ones")
    open:OnEvent("BAG_UPDATE",0); open:OnEvent("BAG_UPDATE_DELAYED")
    SetCombat(true); open:OnEvent("PLAYER_REGEN_DISABLED")
    equal(open.combatBags and open.combatBags[0],true,"combat preserves the queued settled bag delta")
    SetCombat(false); open:OnEvent("PLAYER_REGEN_ENABLED"); Drain()
    equal(otherReads,0,"queued pre-combat changes do not force a full recovery walk")
    SetCombat(true); open:OnEvent("PLAYER_REGEN_DISABLED")
    open:OnEvent("BAG_UPDATE",{secret=true}); open:OnEvent("BAG_UPDATE_DELAYED")
    SetCombat(false); open:OnEvent("PLAYER_REGEN_ENABLED"); Drain()
    equal(otherReads>=2,true,"uncertain combat changes force a full recovery walk")
    otherReads=0
    open:OnEvent("BAG_UPDATE",{secret=true}); open:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    equal(otherReads>=2,true,"unreadable bag notifications force a full walk")
    C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo, C_Container.GetContainerItemID = sizes,info,ids
    open:Queue(); Drain()
end
open:OnEvent("ITEM_DATA_LOAD_RESULT",9999)
equal(Pending(),0,"unrelated item loads do not rescan completed carried slots")
open:OnEvent("CURSOR_CHANGED")
open:OnEvent("ITEM_UNLOCKED",16)
equal(Pending(),0,"cursor movement and equipment unlocks skip settled bags")
local beforeUnlock = reads
open:OnEvent("ITEM_UNLOCKED",0,1); Drain()
equal(reads-beforeUnlock,1,"bag unlock checks only the known stack")
cursor="item";open:OnEvent("BAG_UPDATE_DELAYED");Drain()
cursor=nil;open:OnEvent("CURSOR_CHANGED")
equal(Pending(),1,"cursor release resumes a blocked bag change")
Drain()
open:OnEvent("ITEM_DATA_LOAD_RESULT",100)
equal(Pending(),1,"carried items still receive metadata retries")
local priorReads = reads
Drain()
equal(reads-priorReads,1,"a metadata retry only reads matching slots")
open:OnEvent("ITEM_DATA_LOAD_RESULT",100)
open:OnEvent("BAG_UPDATE_DELAYED")
priorReads = reads
Drain()
equal(reads-priorReads >= 4,true,"a bag change upgrades a pending metadata retry to a complete walk")
C_Container.GetContainerItemID=nil
open:OnEvent("UNIT_SPELLCAST_STOP","target")
open:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP",{secret=true})
equal(Pending(),0,"other units and restricted cast events skip bag scans")
open:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP","player")
equal(Pending(),1,"player finishing a channel resumes the bag check")
Drain()
items[1].stackCount=2;open:OnEvent("BAG_UPDATE_DELAYED");Drain();equal(#calls,3,"changed stack count can be opened again")
open:OnEvent("LOOT_CLOSED");items[1].stackCount=3;free=1;reject=true;Drain()
equal(#calls,4,"native rejection is contained after one attempt")
open:Queue();Drain();equal(#calls,4,"rejected unchanged item is not retried on bag events");reject=false
items[1].stackCount=4;open:Queue();SetCombat(true);Drain();equal(#calls,4,"combat beginning before worker prevents opening")
SetCombat(false);open:OnEvent("PLAYER_REGEN_ENABLED");Drain();equal(#calls,5,"combat exit resumes eligible work")
open:OnEvent("LOOT_CLOSED");Suite.db.autoOpenContainers=false;open:Apply();Drain();Drain()
equal(#calls,5,"disabling cancels queued and settling work");equal(Pending(),0,"disable leaves no timers")
Suite.db.autoOpenContainers=true;SetCombat(true);open:Apply();Suite.db.autoOpenContainers=false;open:Apply()
equal(Suite.pending.autoOpen,nil,"disable cancels deferred activation");SetCombat(false)
Suite.db.autoOpenContainers=true;open:Apply();open:OnEvent("PLAYER_LOGOUT");Drain()
equal(#calls,5,"logout cancels pending work")
equal(Suite.SettingsCatalog:Search("auto open bag containers")[1].key,"autoOpenContainers","auto-open setting is searchable")
equal(Suite.SettingsCatalog:Search("clams")[1].key,"autoOpenContainers","clam opening is discoverable in settings")
-- Exercise the actual serial worker with native tooltip-only clams.
items={ [1]={itemID=5523,stackCount=2,hasLoot=false,isLocked=false,guid="clam-stack"},
    [2]={itemID=5523,stackCount=1,hasLoot=false,isLocked=false,guid="second-clam"} }
tooltips={ [1]={id=5523,dataInstanceID=71,lines={}}, [2]={id=5523,lines={}} }
open:Apply();local used=#calls
Drain();equal(#calls,used,"sparse clam tooltip waits without marking an attempt")
equal(Pending(),0,"waiting for tooltip data has no idle polling timer")
open.events.OnEvent(open.events,"TOOLTIP_DATA_UPDATE",999)
equal(Pending(),0,"unrelated tooltip updates cannot rescan containers")
open.events.OnEvent(open.events,"TOOLTIP_DATA_UPDATE",{secret=true})
equal(Pending(),0,"restricted tooltip instance IDs cannot schedule work")
open.events.OnEvent(open.events,"TOOLTIP_DATA_UPDATE")
equal(Pending(),1,"native all-tooltip updates can wake an outstanding sparse lookup")
Drain();equal(#calls,used,"an unresolved tooltip still makes no item attempt")
tooltips[1].lines={{leftText=ITEM_OPENABLE}}
open.events.OnEvent(open.events,"TOOLTIP_DATA_UPDATE",71)
equal(Pending(),1,"the pending clam's native tooltip update wakes its scan")
tipChange=true;Drain();tipChange=false
equal(#calls,used,"clam opening prompt is rechecked immediately before item use")
equal(open.attempted and open.attempted["clam-stack"],nil,"changed tooltip does not spend the stack's attempt")
tooltips[1]={id=5523,lines={{leftText=ITEM_OPENABLE}}}
tooltips[2].lines={{leftText=ITEM_OPENABLE}}
open.events.OnEvent(open.events,"ITEM_DATA_LOAD_RESULT",5523,true);Drain()
equal(#calls,used+1,"a completed native item load resumes tooltip-only clam opening")
equal(calls[#calls][2],1,"first eligible clam stack opens first")
loot=1;open:OnEvent("LOOT_OPENED");Drain();Drain()
equal(#calls,used+1,"clam loot pauses the next automatic opening")
loot=0;items[1].stackCount=1;open:OnEvent("LOOT_CLOSED");Drain()
equal(#calls,used+2,"remaining clams in a changed stack continue serially")
items[1]=nil;open:OnEvent("LOOT_CLOSED");Drain()
equal(#calls,used+3,"a separate clam of the same item type opens next")
open:OnEvent("LOOT_CLOSED");Drain();Drain()
equal(#calls,used+3,"an unchanged rejected clam cannot loop")
equal(Pending(),0,"finished clam pass leaves no idle worker")
-- Status uses the same gating reasons without attempting/queuing item use.
local printed,originalPrint={},Suite.Print
Suite.Print=function(message)printed[#printed+1]=message end
local function Contains(fragment)for _,line in ipairs(printed)do if line:find(fragment,1,true)then return true end end;return false end
local function Status(id)printed={};open:Status(id)end
targeting=nil;Status(5523)
equal(Contains("Context: ready"),true,"diagnostic no longer reports a hidden locally shown BankPanel as open")
equal(Contains("SpellIsTargeting: readable, value=nil"),true,"status distinguishes an ordinary nil targeting return")
equal(Contains("unchanged stack already attempted"),true,"status identifies the attempt deduplication gate")
equal(Contains("request sent; loot not confirmed"),true,"status never claims the native request actually opened loot")
equal(#calls,used+3,"diagnostic does not use the inspected clam")
equal(Pending(),0,"diagnostic does not queue item-opening work")
items[2].guid=nil;Status(5523)
equal(Contains("item GUID missing"),true,"diagnostic exposes missing physical identity")
items[2].guid="new-physical-clam";Status(5523)
equal(Contains("eligible"),true,"status can identify an eligible tooltip-only clam")
equal(Contains("new-physical-clam"),false,"diagnostic never prints physical GUID strings")
items[2].hasLoot={secret=true};Status(5523)
equal(Contains("loot=restricted"),true,"diagnostic describes restricted flags without inspecting them")
items[2].hasLoot=false;tooltips[2]={id=5523,dataInstanceID=812,lines={}}
open.tooltipWait=nil;Status(5523)
equal(open.tooltipWait,nil,"read-only inspection does not register pending tooltip work")
equal(Contains("opening prompt absent"),true,"status explains a missing or incomplete native prompt")
tooltips[2].lines={{leftText=ITEM_OPENABLE}};free=0;Status(5523)
equal(Contains("no free regular bag slot"),true,"status identifies inventory-space pauses")
free=1;_G.MerchantFrame={IsShown=function()return true end};Status(5523)
equal(Contains("MerchantFrame open"),true,"status identifies the exact blocking interaction frame")
_G.MerchantFrame=nil;SetCombat(true);Status(5523)
equal(Contains("Context: combat"),true,"combat diagnostic stops before reading item details")
SetCombat(false);Status({secret=true})
equal(Contains("Usage:"),true,"restricted diagnostic filters are rejected before comparison")
local statusCalls,filtered={},open.Status
open.Status=function(_,id)statusCalls[#statusCalls+1]={id=id}end
SlashCmdList.WOWFOREVERSUITE("containerstatus 5523")
equal(statusCalls[1].id,5523,"slash command forwards the requested readable item ID")
SlashCmdList.WOWFOREVERSUITE("containerstatus")
equal(#statusCalls,2,"slash command also supports general container status")
SlashCmdList.WOWFOREVERSUITE("containerstatus bad")
equal(#statusCalls,2,"invalid command text does not inspect or use items")
open.Status=filtered
open.attempted["new-physical-clam"]=nil;open:Queue();Drain()
equal(#calls,used+4,"the full worker opens a clam when the targeting API returns ordinary nil")
open:OnEvent("LOOT_CLOSED");reject=true;items[2].stackCount=2;Drain();reject=false
equal(open.lastAttempt.result,"native request rejected","status records a rejected native request without raw error text")
open:OnEvent("LOOT_CLOSED");Drain();Suite.Print=originalPrint;targeting=false
local beforePause=#calls
items[2].stackCount=3;open:Queue();SetCombat(true);Drain()
equal(#calls,beforePause,"tooltip-only clams keep the combat pause")
SetCombat(false);_G.MerchantFrame={IsShown=function()return true end};open:Queue()
equal(Pending(),0,"a visible merchant parks the worker before a timer is allocated")
open:OnEvent("MERCHANT_CLOSED")
equal(Pending(),1,"close schedules a live check even before the merchant finishes hiding")
Drain()
equal(#calls,beforePause,"tooltip-only clams keep the vendor pause")
_G.MerchantFrame=nil;open:Queue();Suite.db.autoOpenContainers=false;open:Apply();Drain()
equal(#calls,beforePause,"disable cancels a queued clam opening")
equal(open.tooltipWait,nil,"disable drops pending native tooltip identities")
-- Native fast-loot handlers can close synchronously before our READY/OPENED handler.
local originalUse=C_Container.UseContainerItem
local function FreshContainers(count)
    Suite.db.autoOpenContainers=false;open:Apply();Drain()
    items,tooltips={},{};loot,free,family,targeting=0,1,0,false;reject=false
    _G.LootFrame=nil
    for i=1,count do
        items[i]={itemID=100+i,stackCount=1,hasLoot=true,isLocked=false,guid="sequence-"..i}
        tooltips[i]={id=100+i,lines={{leftText="Container "..i}}}
    end
    Suite.db.autoOpenContainers=true;open:Apply()
end
local quick=Suite.Loot
local quickActive,quickVisit=quick.active,quick.visit
Suite.db.quickLoot=true;quick.active=true;quick.visit=nil
Enum={LootSlotType={Item=1,Money=2,Currency=3}}
GetLootSlotType=function()return 1 end
LootSlot=function()
    loot=loot-1
    if loot==0 then
        quick:OnEvent("LOOT_CLOSED")
        open:OnEvent("LOOT_CLOSED")
    end
end
FreshContainers(2)
tooltips[1].lines[2]={leftText="Locked"}
local beforeLocked=#calls
Drain()
equal(#calls,beforeLocked+1,"a lockbox does not block another container")
equal(calls[#calls][2],2,"only the unlocked container receives a request")
equal(open.attempted["sequence-1"],nil,"skipping the lockbox leaves its attempt available")
FreshContainers(3)
local beforeSequence=#calls
C_Container.UseContainerItem=function(bag,slot)
    assert(loot==0,"a second container must not overlap native loot")
    originalUse(bag,slot);items[slot]=nil;loot=1
    -- Model the Suite Quick loot listener running before AutoOpen for the same event.
    quick:OnEvent("LOOT_READY",true)
    open:OnEvent("LOOT_READY",true)
    open:OnEvent("LOOT_OPENED",true)
end
Drain();Drain();Drain();Drain()
equal(#calls,beforeSequence+3,"synchronous fast loot drains all newly acquired containers despite late ready/open notifications")
equal(open.lootOpen==true,false,"late ready/open events cannot relatch an already closed loot session")
equal(Pending(),0,"finished synchronous container batch leaves no polling worker")
quick.active,quick.visit=quickActive,quickVisit
C_Container.UseContainerItem=originalUse

-- Both listener orders must progress, with no worker while native loot remains.
FreshContainers(2);beforeSequence=#calls
quick.active=true;quick.visit=nil
C_Container.UseContainerItem=function(bag,slot)
    originalUse(bag,slot);items[slot]=nil;loot=1
    open:OnEvent("LOOT_READY",true)
    quick:OnEvent("LOOT_READY",true)
end
Drain();Drain();Drain()
equal(#calls,beforeSequence+2,"auto-open-first loot listener ordering also drains the batch")
equal(Pending(),0,"both fast-loot listener orders finish without polling")
quick.active,quick.visit=quickActive,quickVisit
C_Container.UseContainerItem=originalUse
FreshContainers(1)
loot={secret=true};open:OnEvent("LOOT_READY",true);Drain()
equal(open.lootOpen,true,"restricted loot count at ready remains blocked")
local countBefore=#calls
loot=1;open:OnEvent("LOOT_OPENED");open:Queue();Drain()
equal(#calls,countBefore,"ordinary pending native loot still prevents another item use")
loot=0;open:OnEvent("LOOT_CLOSED");Drain()
equal(#calls,countBefore+1,"confirmed native close resumes a manual or restricted-count session")

-- A close event can precede the end of native hide animation; resume on actual hide.
FreshContainers(2);beforeSequence=#calls;Drain()
items[1]=nil;loot=1;open:OnEvent("LOOT_OPENED")
local lootShown=true
_G.LootFrame={IsShown=function()return lootShown end}
loot=0;open:OnEvent("LOOT_CLOSED");Drain()
equal(#calls,beforeSequence+1,"still-visible closing loot frame pauses the next container")
equal(Pending(),0,"closing loot waits for native hide without polling")
equal(type(callbacks["LootFrame.Hide"]),"function","auto-open observes the native finished-hide callback")
lootShown=false;callbacks["LootFrame.Hide"](open);Drain()
equal(#calls,beforeSequence+2,"native hide resumes remaining containers without a bag event")
open:OnEvent("LOOT_CLOSED");Drain();Drain()
Suite.db.autoOpenContainers=false;open:Apply()
equal(callbacks["LootFrame.Hide"],nil,"disable unregisters the native hide observer")
open:OnEvent("LOOT_OPENED")
equal(open.lootOpen,nil,"late native notifications cannot revive disabled loot state")


-- One denied native request must not abandon other physical items or retry the denial.
FreshContainers(2);beforeSequence=#calls
C_Container.UseContainerItem=function(bag,slot)
    reject=slot==1;originalUse(bag,slot)
end
Drain();Drain();Drain();Drain();Drain()
equal(#calls,beforeSequence+2,"a rejected first container does not abandon the second")
equal(calls[beforeSequence+2][2],2,"rejection continuation skips the already attempted physical stack")
equal(Pending(),0,"a rejected batch terminates without idle retrying")
reject=false;C_Container.UseContainerItem=originalUse
for i=1,20 do open:OnEvent("BAG_UPDATE_DELAYED")end;Drain()
equal(#calls,beforeSequence+2,"subsequent bag bursts cannot repeat unchanged rejected requests")

FreshContainers(1);beforeSequence=#calls
loot=1;open:OnEvent("LOOT_OPENED");loot=0
open:OnEvent("PLAYER_ENTERING_WORLD");Drain()
equal(#calls,beforeSequence+1,"world entry reconciles a loot session whose close notification was lost")
Suite.db.autoOpenContainers=false;open:Apply();Drain()
equal(callbacks["LootFrame.Hide"],nil,"final shutdown releases the native loot observer")
FreshContainers(1);beforeSequence=#calls
local hiddenCallback=callbacks["LootFrame.Hide"]
SetCombat(true);hiddenCallback(open);Drain()
equal(#calls,beforeSequence,"native hide notification in combat cannot open containers")
SetCombat(false);open:OnEvent("PLAYER_REGEN_ENABLED");Drain()
equal(#calls,beforeSequence+1,"combat exit resumes the deferred container pass")
Suite.db.autoOpenContainers=false;open:Apply();hiddenCallback(open);Drain()
equal(#calls,beforeSequence+1,"a queued old hide callback cannot use an item after disable")
equal(Pending(),0,"disable leaves no continuation or settling timer")
local registry=EventRegistry;EventRegistry=nil
FreshContainers(0);Drain()
equal(open.active,true,"missing native registry does not disable ordinary container opening")
equal(open.lootRegistry,nil,"missing native registry creates no observer")
Suite.db.autoOpenContainers=false;open:Apply();EventRegistry=registry

-- Retire vanished physical identities only after an entirely readable scan.
FreshContainers(1);Drain()
C_Item.DoesItemExist=function(location)return items[location.slot]~=nil end
C_Container.ContainerIDToInventoryID=function(bag)return 19+bag end
GetInventoryItemID=function()return nil end
open.attempted["gone"]=1
open:Cancel();open:Run()
equal(open.attempted.gone,nil,"normal opening work prunes identities no longer carried")
equal(open.attempted["sequence-1"],1,"unchanged carried attempt survives pruning")
local pruneCalls=#calls
open:Cancel();items[1].isLocked=true;open:Run()
equal(#calls,pruneCalls,"pruning does not retry a locked unchanged container")
items[1].isLocked=false
local pruneBags={{id=0,count=4},{id=1,count=0}}
local nativeInfo,nativeGUID,nativeSize=C_Container.GetContainerItemInfo,C_Item.GetItemGUID,C_Container.GetContainerNumSlots
local function Retains(label)
    open.attempted.gone=1;open:PruneAttempts(pruneBags)
    equal(open.attempted.gone,1,label)
end
C_Item.DoesItemExist=function()return nil end
Retains("unknown slot existence preserves all attempt records")
C_Item.DoesItemExist=function(location)return items[location.slot]~=nil end
C_Container.GetContainerItemInfo=function()return nil end
Retains("missing occupied-slot info preserves attempt records")
C_Container.GetContainerItemInfo=function()error("loading")end
Retains("failed slot queries preserve attempt records")
C_Container.GetContainerItemInfo=function()return {secret=true}end
Retains("restricted slot data preserves attempt records")
C_Container.GetContainerItemInfo=nativeInfo
C_Item.GetItemGUID=function()return {secret=true}end
Retains("restricted physical identity preserves attempt records")
C_Item.GetItemGUID=nativeGUID
GetInventoryItemID=function()return 123 end
Retains("zero-capacity equipped bag preserves attempts while its contents load")
GetInventoryItemID=function()return {secret=true}end
Retains("unknown empty-bag equipment state preserves attempt records")
GetInventoryItemID=function()return nil end
items[1].stackCount={secret=true}
Retains("incomplete item counts preserve attempt records")
items[1].stackCount=1
C_Container.GetContainerNumSlots=function()return 0 end
Retains("bag sizes changing during a scan preserve attempt records")
C_Container.GetContainerNumSlots=nativeSize
open:PruneAttempts({{id=0,count=0}})
equal(open.attempted.gone,1,"zero-size transient backpack cannot erase deduplication history")
for i=1,1000 do open.attempted["consumed-"..i]=1 end
open:PruneAttempts(pruneBags)
local attemptCount=0;for _ in pairs(open.attempted)do attemptCount=attemptCount+1 end
equal(attemptCount,1,"complete scan reduces long-session history to the carried attempted stack")
local retained=items[1];items[1]=nil
open:PruneAttempts(pruneBags)
equal(next(open.attempted),nil,"confirmed empty carried inventory releases the last obsolete attempt")
items[1]=retained;open.attempted["sequence-1"]=1
items[2]=items[1];items[1]=nil
open:PruneAttempts(pruneBags)
equal(open.attempted["sequence-1"],1,"moving a physical stack between slots retains retry suppression")
open:Cancel();open:Run()
equal(#calls,pruneCalls,"a moved unchanged rejected stack is not retried after cleanup")
Suite.db.autoOpenContainers=false;open:Apply()

open:Cancel();for key in pairs(open)do open[key]=nil end;for key,value in pairs(state)do open[key]=value end
for _,key in ipairs(names)do _G[key]=saved[key]end
Suite.db,Suite.pending=oldDB,oldPending;SetCombat(false)
