local Suite,equal,Frame,Combat = ...
local restock,supplies=Suite.MerchantRestock,Suite.SupplyChecklist
local state={};for k,v in pairs(restock)do state[k]=v end
local oldDB,oldSupplies,oldOpen,oldPending=Suite.db,supplies.db,Suite.Vendor.MerchantOpen,Suite.pending
local globals={};local names={"GOLD_AMOUNT_TEXTURE","SILVER_AMOUNT_TEXTURE","COPPER_AMOUNT_TEXTURE","StackSplitFrame","MERCHANT_HIGH_PRICE_COST","MerchantItem1ItemButton","GetMerchantItemCostInfo","CreateFrame","C_Timer","C_Item","C_MerchantFrame","C_Container","GetMerchantItemID","GetMerchantNumItems","GetMerchantItemMaxStack","BuyMerchantItem","GetMoney","UnitGUID","MerchantFrame","NUM_TOTAL_EQUIPPED_BAG_SLOTS","GetCursorInfo","ClearCursor"}
for _,k in ipairs(names)do globals[k]=_G[k]end
local timers,requests,counts,offers,money,visiting,guid,bagSize,family,locked,unreadable = {},{}, {},{},100000,true,"merchant-A",4,0,false,false
local made=0
Combat(false);Suite.db=Suite.InitializeDB(nil);Suite.pending={};supplies.db={entries={{id=100,wanted=25}}}
for k,v in pairs(restock)do if type(v)~="function"then restock[k]=nil end end
restock.page,restock.selected=1,{}
CreateFrame=function(_,name,parent)
    assert(not InCombatLockdown(),"restocking creates no frames in combat")
    made=made+1;local frame=Frame(name);frame.parent=parent;frame.registered={}
    frame.RegisterEvent=function(self,event)self.registered[event]=true end
    frame.UnregisterAllEvents=function(self)self.registered={}end
    frame.Show=function(self)self.shown=true;if self.OnShow then self:OnShow()end end
    frame.Hide=function(self)local shown=self.shown;self.shown=false;if shown and self.OnHide then self:OnHide()end end
    return frame
end
C_Timer={NewTimer=function(delay,callback)local timer={delay=delay,callback=callback,Cancel=function(self)self.cancelled=true end};timers[#timers+1]=timer;return timer end}
local function Flush()
    local work=timers;timers={}
    for _,timer in ipairs(work)do if not timer.cancelled then if timer.delay<1 then timer.callback()else timers[#timers+1]=timer end end end
end
MerchantFrame=Frame();MerchantFrame:Show();MerchantFrame.selectedTab=1
MerchantFrame.rect={40,200,200,420}
Suite.Vendor.MerchantOpen=function()return visiting end
UnitGUID=function(unit)equal(unit,"npc","restock uses current merchant identity");return guid end
GetMoney=function()return money end
GetMerchantNumItems=function()return #offers end
GetMerchantItemID=function(index)return offers[index]and offers[index].id end
GetMerchantItemMaxStack=function(index)return offers[index]and offers[index].maximum or 20 end
C_MerchantFrame={GetItemInfo=function(index)return offers[index]end}
C_Item={GetItemInfo=function(id)return "Item "..id,"|Hitem:"..id..":0|h[Item]|h",1,1,1,"Consumable","Food",20 end,GetItemIconByID=function(id)return 1000+id end}
local function Slots()
    local list={};local ids={};for id in pairs(counts)do ids[#ids+1]=id end;table.sort(ids)
    for _,id in ipairs(ids)do local amount=counts[id];while amount>0 do local n=math.min(amount,20);list[#list+1]={itemID=id,stackCount=n,isLocked=locked};amount=amount-n end end
    return list
end
NUM_TOTAL_EQUIPPED_BAG_SLOTS=0
C_Container={GetContainerNumSlots=function()return bagSize end,
    GetContainerNumFreeSlots=function()return math.max(0,bagSize-#Slots()),family end,
    GetContainerItemInfo=function(_,slot)if unreadable then return {secret=true}end;return Slots()[slot]end,
    GetContainerItemID=function(_,slot)local item=Slots()[slot];return item and item.itemID end}
local onPurchase
BuyMerchantItem=function(index,quantity)
    requests[#requests+1]={index=index,quantity=quantity}
    if onPurchase then onPurchase(index,quantity) end
end
local function Offer(id,bundle,price,stock,maximum)return{id=id,name="Item "..id,stackCount=bundle or 1,price=price or 10,numAvailable=stock or -1,isPurchasable=true,hasExtendedCost=false,maximum=maximum or 5}end
local function Review(target,carry)
    restock:Stop();restock.unconfirmed=nil;onPurchase=nil;timers={};requests={};counts={[100]=carry or 3};offers={Offer(100)};money=100000;visiting=true;guid="merchant-A";bagSize=4;family=0;locked=false;unreadable=false
    supplies.db.entries={{id=100,wanted=target or 25}};restock.merchant=guid
    SlashCmdList.WOWFOREVERSUITE("restock");restock:Refresh()
end
local function Select()restock.selected[100]=true;restock:Refresh()end
local function Confirm()
    local pending=restock.job and restock.job.pending
    if pending then
        for id,expected in pairs(pending.expected) do counts[id]=expected end
        money=pending.money-pending.cost
    end
    restock:OnEvent("BAG_UPDATE_DELAYED");restock:OnEvent("PLAYER_MONEY");Flush()
end
restock:Apply();equal(made,0,"restocking starts off without frames or merchant hooks")
equal(Suite.db.merchantRestock,false,"merchant restocking default is independently off")
Suite.db.merchantRestock=true;restock:Apply();Review()
assert(loadfile("tests/window_drag_fixture.lua"))(restock.frame,equal,"Restock")
equal(#requests,0,"opening a merchant/restock window never purchases")
equal(Suite.db.supplyChecklist,false,"restocking does not enable checklist recording")
equal(Suite.db.professionShopping,false,"restocking does not enable profession inventory recording")
equal(restock.rows[1].quantity,22,"carried deficit determines quantity")
equal(restock.rows[1].cost,220,"price is per merchant purchase bundle")
equal(restock.frame:GetNumPoints()>0,true,"standalone restock review is anchored")
equal(restock.frame.point[2],MerchantFrame,"vendor Restock keeps a live merchant anchor")
equal(restock.frame.point[3],"TOPRIGHT","vendor Restock docks to the right by default")
equal(restock.frame.rows[1].automatic.label:GetText(),"Off","manual purchase mode has a text label")
restock.message="Restock target saved."
restock.frame.select.OnClick()
equal(restock.frame.status:GetText(),"Review the selected quantities and cost before buying.","selection replaces stale feedback")
equal(restock.frame.select:IsEnabled(),false,"all eligible offers already selected")
restock.frame.rows[1].OnClick()
equal(restock.frame.buy:IsEnabled(),false,"clearing the selection disables buying")
equal(restock.frame.select:IsEnabled(),true,"cleared offers can be reselected")
equal(restock.frame.status:GetText(),"Click an item to select it, or choose Select available.","empty selection explains the next action")
offers={Offer(101)};restock:Refresh()
equal(restock.frame.status:GetText(),"Your targets stay saved when you switch merchants.","unmatched targets are distinct from an empty list")
equal(#requests,0,"reviewing and deselecting sends no purchases")
counts={};supplies.db.entries={}
restock:Refresh()
equal(restock.frame.empty:IsShown(),true,"empty vendor view gives instructions")
equal(restock.frame.select:IsEnabled(),false,"nothing available to select with no targets")
restock.frame.listTab.OnClick()
equal(restock.frame.status:GetText(),"Open Vendor offers to review this shop.","saved list recognizes an open shop")
restock.frame.vendorTab.OnClick()
offers={Offer(100,1),Offer(777,5,100,-1,20)};offers[2].name="Homemade Cherry Pie"
local cursorKind,cursorValue,clears="merchant",2,0
GetCursorInfo=function()return cursorKind,cursorValue end
ClearCursor=function()clears=clears+1;cursorKind,cursorValue=nil,nil end
restock.frame.dropTarget.OnReceiveDrag()
equal(clears,1,"merchant drop clears the accepted cursor")
equal(supplies.db.entries[1].id,777,"merchant cursor index is resolved to the item ID")
equal(supplies.db.entries[1].wanted,5,"first vendor target defaults to one purchase bundle")
equal(restock.frame.rows[1].name:GetText():find("Homemade Cherry Pie",1,true)~=nil,true,"merchant drop shows the offer name")
equal(restock.rows[1].carried,0,"target is available with no copies carried")
equal(restock.rows[1].quantity,5,"saved vendor drop enters the current purchase review")
equal(#requests,0,"saving a drop does not buy or select a purchase")
local inlineTarget=restock.frame.rows[1].target
inlineTarget:SetText("10");inlineTarget.OnEnterPressed(inlineTarget)
equal(restock.rows[1].quantity,10,"edited target quantity refreshes the vendor review")
cursorKind,cursorValue="merchant",2;restock.frame.dropTarget.OnClick()
equal(inlineTarget:GetText(),"10","dropping an existing offer preserves its saved quantity")
equal(#supplies.db.entries,1,"dropping an existing offer cannot duplicate its target")
cursorKind,cursorValue="merchant",3;restock.frame.dropTarget.OnReceiveDrag()
equal(clears,2,"an invalid merchant slot leaves the cursor untouched")
Combat(true);cursorValue=2;restock.frame.dropTarget.OnReceiveDrag();Combat(false)
equal(clears,2,"combat blocks merchant drop processing")
cursorKind,cursorValue="item",888;restock.frame.dropTarget.OnReceiveDrag()
equal(supplies.db.entries[2].id,888,"any item cursor can save a target for a future merchant")
equal(supplies.db.entries[2].wanted,1,"an ordinary item starts with a target of one")
equal(#requests,0,"dropping an unsold item still sends no purchases")
restock.selected[777]=true;restock:Refresh();equal(restock:Start(),true,"explicit purchase works for a dropped vendor target")
Confirm()
equal(counts[777],10,"restocking buys the saved quantity from zero stock")
restock.frame.listTab.OnClick()
visiting=false;restock:OnEvent("MERCHANT_CLOSED")
equal(restock.frame:IsShown(),false,"closing the merchant closes its companion in the Saved list view")
do
    local requests = restock.requested
    restock:OnEvent("MERCHANT_CLOSED")
    equal(restock.requested,requests,"a duplicate close leaves the cleared visit alone")
end
SlashCmdList.WOWFOREVERSUITE("restock")
equal(restock.frame:IsShown(),true,"the saved list opens away from the vendor")
equal(restock.frame.point[2],UIParent,"the standalone saved list detaches from the merchant")
equal(restock.frame.buy:IsShown(),false,"standalone list hides purchase controls")
local savedEntries=supplies.db.entries
supplies.db.entries={};restock:Refresh()
equal(restock.frame.empty:IsShown(),true,"empty Restock explains how to add a target in the list")
supplies.db.entries=savedEntries;restock:Refresh()
equal(restock.frame.empty:IsShown(),false,"restored targets replace the empty guidance")
equal(restock.frame.rows[2].entry.id,888,"standalone list includes targets from other vendors")
local savedRow=restock.frame.rows[2]
equal(savedRow.need:IsShown(),false,"the saved list hides the vendor shortage column")
savedRow.target:SetText("12");savedRow.target.OnEnterPressed(savedRow.target)
equal(supplies.db.entries[2].wanted,12,"standalone edits update the carried target")
savedRow.automatic:SetChecked(true);savedRow.automatic.OnClick(savedRow.automatic)
equal(savedRow.automatic.label:GetText(),"On","automatic purchase mode has a text label")
equal(supplies.db.entries[2].automatic,true,"standalone list can change per-item purchase mode")
do
    supplies.page=1
    supplies:Open()
    local checklist=supplies.frame
    local check=checklist.rows[2].automatic
    equal(check.label:GetText(),"Auto-buy on","checklist shows existing automatic permission even with tracking off")
    equal(checklist.rows[1].automatic.label:GetText(),"Auto-buy off","manual targets are explicit")
    check:SetChecked(false); check.OnClick(check)
    equal(savedRow.automatic:GetChecked(),false,"checklist opt-out reaches open Restock immediately")
    savedRow.automatic:SetChecked(true);savedRow.automatic.OnClick(savedRow.automatic)
    equal(check:GetChecked(),true,"Restock opt-in reaches the checklist immediately")
    supplies:Select(2)
    checklist.quantity:SetText("50");checklist.save.OnClick()
    equal(supplies.db.entries[2].wanted,12,"first save cannot raise an automatic purchase")
    equal(checklist.status:GetText():find("12 to 50",1,true)~=nil,true,"warning names old and new quantities")
    equal(checklist.save.label:GetText(),"Confirm","automatic increase needs a second press")
    checklist.quantity:SetText("51")
    equal(supplies.increase,nil,"editing cancels the old approval")
    checklist.save.OnClick()
    Combat(true);checklist.OnEvent(checklist,"PLAYER_REGEN_DISABLED")
    equal(supplies.increase,nil,"combat cancels pending increases")
    equal(check:IsEnabled(),false,"checklist automatic toggle is disabled in combat")
    Combat(false);checklist.OnEvent(checklist,"PLAYER_REGEN_ENABLED")
    checklist.save.OnClick();checklist.save.OnClick()
    equal(savedRow.entry.target,51,"confirmed checklist increase refreshes the saved restock list")
    savedRow.target:SetText("60");savedRow.target.OnEnterPressed(savedRow.target)
    equal(supplies.db.entries[2].wanted,51,"Restock also warns before increasing automatic spending")
    savedRow.target.OnEditFocusLost(savedRow.target)
    equal(restock.increase,nil,"leaving the field cancels Restock confirmation")
    savedRow.target:SetText("60");savedRow.target.OnEnterPressed(savedRow.target);savedRow.target.OnEnterPressed(savedRow.target)
    equal(supplies.rows[2].wanted,60,"confirmed Restock increase refreshes checklist")
    savedRow.target:SetText("12");savedRow.target.OnEnterPressed(savedRow.target)
    equal(supplies.rows[2].wanted,12,"decreasing an automatic target needs no second press")
    equal(#requests,1,"editing either list never sends a purchase")
    checklist:Hide()
end
savedRow.remove.OnClick()
equal(#supplies.db.entries,2,"removing a target requires confirmation")
savedRow.remove.OnClick()
equal(#supplies.db.entries,1,"confirmed removal updates the shared saved targets")
equal(#requests,1,"standalone editing sends no purchase requests")
Review()
do
    counts[999] = 1
    local view = restock:Bags({[100]=20})
    equal(view.counts[999],nil,"unrelated items do not need restock totals")
    equal(view.empty,2,"unrelated stacks still occupy bag space")
    equal(restock:Bags({}, {[100]=true}).counts[100],3,"offers missing stack data still report carried stock")
    counts[999] = nil
end
offers[2]=Offer(777)
supplies.db.entries[2]={id=777,wanted=5,automatic=true}
restock:Refresh("all")
local vendorRow=restock.frame.rows[2]
equal(vendorRow.entry.id,777,"vendor view exposes the removable saved target")
equal(vendorRow.remove:IsShown(),true,"vendor offers have an inline remove control")
vendorRow.remove.OnClick()
equal(#supplies.db.entries,2,"vendor removal keeps the confirmation step")
equal(vendorRow.remove.pending,true,"pending removal is indicated on the vendor row")
Combat(true);restock:Refresh();vendorRow.remove.OnClick()
equal(#supplies.db.entries,2,"combat cannot confirm vendor removal")
Combat(false);restock:Refresh("all")
vendorRow.remove.OnClick();vendorRow.remove.OnClick()
equal(restock.view,"vendor","removing a target keeps vendor offers open")
equal(#supplies.db.entries,1,"vendor removal deletes the shared target and its automatic flag")
equal(restock.selected[777],nil,"the removed offer drops out of the selected purchase")
equal(restock.selected[100],true,"an unrelated offer stays selected")
equal(#requests,0,"vendor removal does not purchase an item")
Review()
equal(restock:Start(),false,"no items selected means no purchase")
Select();equal(restock:Start(),true,"explicit approval starts a purchase without a spending-limit field")
equal(#requests,5,"all five requests precede the first update")
equal(restock.frame.rows[1].remove:IsEnabled(),false,"inline removal pauses while buying")
restock.frame.rows[1].remove.OnClick();restock.frame.rows[1].remove.OnClick()
equal(#supplies.db.entries,1,"inline clicks cannot remove an active purchase target")
equal(requests[1].quantity,5,"native purchase maximum limits a single request")
restock:Schedule();Flush();equal(#requests,5,"no bag feedback means no blind retry")
equal(requests[5].quantity,2,"last request only covers the remaining deficit")
Confirm();equal(restock.job,nil,"one combined update confirms every request")
equal(counts[100],25,"purchasing stops exactly at carried target")
equal(#requests,5,"final purchase only fills remaining deficit")
equal(money,99780,"confirmed purchases respect reviewed total")
equal(restock.frame.status:GetText(),"Bought 22 × Item 100. Selected targets met.","completed batch counts confirmed purchases across requests")
do
    Review(100,0);bagSize=5;offers[1]=Offer(100,1,10,-1,20);restock:Refresh("all")
    restock:Start()
    equal(#requests,5,"100 items at a maximum of 20 dispatch in one pass")
    for _,request in ipairs(requests) do equal(request.quantity,20,"native cap respected") end
    counts[100]=20;money=money-200;restock:OnEvent("BAG_UPDATE_DELAYED");Flush()
    equal(restock:Start(),false,"partial feedback cannot duplicate the order")
    equal(#requests,5,"no retry on partial delivery")
    Confirm()
    equal(restock.job,nil,"combined receipt completes after 100 items and full payment")
    Review(100,20);bagSize=5;offers[1]=Offer(100,5,10,-1,20);restock:Refresh("all")
    onPurchase=function(_,qty) counts[100]=counts[100]+qty;money=money-qty/5*10 end
    restock:Start()
    equal(#requests,4,"existing items and immediate updates count once")
    equal(counts[100],100,"immediate delivery reaches target")
    restock:OnEvent("PLAYER_MONEY");Flush()
    equal(restock.job,nil,"immediate bundle payments reconcile")
    Review(101,0);bagSize=6;offers[1]=Offer(100,1,1,-1,1);restock:Refresh("all");restock:Start()
    equal(#requests,100,"hard limit counts native requests across the order")
    Confirm()
    equal(counts[100],100,"request ceiling leaves remaining deficit for review")
end
Review(12,3);offers[1]=Offer(100,5,100,-1,20);restock:Refresh()
equal(restock.rows[1].quantity,5,"bundle rounds down rather than exceeding target")
equal(restock.rows[1].cost,100,"bundle pricing is not multiplied as a per-item price")
Select();restock:Start();Confirm();equal(counts[100],8,"bundle remainder is left for manual choice")
equal(restock.job,nil,"bundle-limited reviewed quantity completes without overbuying")
Review(40,33);offers[1]=Offer(100,5,3600,-1,20);restock:Refresh()
local bundleRow=restock.frame.rows[1]
equal(tonumber(bundleRow.need:GetText()),7,"Need shows the exact shortage from 33 to 40")
equal(tonumber(bundleRow.buy:GetText()),5,"Buy shows the whole bundle that fits under the target")
equal(bundleRow.note:GetText(),"Bundles of 5 · 2 still needed","bundle note explains the remaining shortage")
equal(bundleRow.note:GetWidth(),bundleRow.name:GetWidth(),"item details share the Item column width")
equal(bundleRow.note.point[2]+bundleRow.note:GetWidth()<bundleRow.carried.point[2],true,"item details end before Carried")
equal(bundleRow.note.wordWrap,false,"item details stay on one line")
Select();restock:Start();Confirm()
equal(tonumber(bundleRow.need:GetText()),2,"after purchase, Need shows the remaining shortage")
equal(tonumber(bundleRow.buy:GetText()),0,"another bundle would exceed the target")
equal(bundleRow.note:GetText(),"Bundles of 5 · exceeds target","the row explains why Buy is zero")
equal(restock.frame.status:GetText(),"Bought 5 × Item 100. Still need 2. Sold in bundles of 5.","completion explains the remaining bundle shortage")
Review();local nativeInfo=C_Item.GetItemInfo;local metadataRequests=0
C_Item.GetItemInfo=function()return nil end;C_Item.RequestLoadItemDataByID=function()metadataRequests=metadataRequests+1 end
restock:Refresh();restock:Refresh()
equal(restock.rows[1].quantity,0,"missing stack metadata cannot create a purchase plan")
equal(metadataRequests,1,"missing target metadata is requested once per review")
C_Item.GetItemInfo=nativeInfo;restock:OnEvent("ITEM_DATA_LOAD_RESULT");Flush()
equal(restock.rows[1].quantity,22,"item-data completion refreshes the visible offer")
Review();offers[1].numAvailable=4;restock:Refresh();equal(restock.rows[1].quantity,4,"limited merchant stock bounds purchase review")
equal(restock.frame.rows[1].note:GetText(),"Vendor stock · 18 still needed","a partial offer explains the stock limit")
Select();restock:Start();Confirm()
equal(restock.frame.status:GetText(),"Bought 4 × Item 100. Still need 18. Purchase limited by vendor stock.","stock-limited completion keeps the actual shortage")
Review();offers[1].hasExtendedCost=true;restock:Refresh();equal(restock.rows[1].quantity,0,"extended currency requirements remain manual")
Review();offers[1].price={secret=true};restock:Refresh();equal(restock.rows[1].quantity,0,"unreadable prices never enter cost arithmetic")
Review();offers[1].currencyID=123;restock:Refresh();equal(restock.rows[1].quantity,0,"currency products remain manual even without extended flag")
Review();offers[2]=Offer(100);restock:Refresh();equal(restock.rows[1].quantity,0,"ambiguous duplicate merchant offers remain manual")
Review();Select();offers[1].price=11;equal(restock:Start(),false,"changed price invalidates reviewed purchase")
equal(#requests,0,"price changes cannot silently spend more gold")
Review();Select();supplies.db.entries[1].wanted=30;equal(restock:Start(),false,"changed target requires another review")
Review();Select();money=1;equal(restock:Start(),false,"insufficient funds prevent first request")
Review(25,20);bagSize=1;restock:Refresh();equal(restock.rows[1].quantity,0,"full bags block a purchase")
Review(25,3);bagSize=1;restock:Refresh();equal(restock.rows[1].quantity,17,"partial stack space remains usable without empty slots")
equal(restock.frame.rows[1].note:GetText(),"Bag space · 5 still needed","a partial offer explains the bag-space limit")
Review();family=32;restock:Refresh();equal(restock.rows[1].quantity,17,"specialty empty slots are excluded conservatively")
Review();unreadable=true;restock:Refresh();equal(restock.rows[1].quantity,0,"unreadable bag contents never become zero carried stock")
equal(restock.frame.rows[1].need:GetText(),"?","unreadable bag counts show an unknown shortage")
Review();locked=true;restock:Refresh();equal(restock.rows[1].quantity,0,"locked bag contents pause purchasing")
Review();offers[1].price=10000;restock:Refresh();Select();equal(restock:Start(),false,"reviewed total cannot exceed available gold")
equal(#requests,0,"insufficient gold sends no purchases")
Review();Select();offers[1].price=11;restock:Refresh();equal(restock.selected[100],nil,"changed preview clears previous selection")
Review();Select();onPurchase=function() offers[1].numAvailable=0 end;restock:Start();Confirm();equal(restock.job,nil,"stock exhaustion stops next batch")
equal(#requests,1,"stock exhaustion cannot trigger blind reordering")
equal(restock.frame.status:GetText():match("^Bought 5 × Item 100%."),"Bought 5 × Item 100.","an interrupted batch only reports confirmed purchases")
Review();Select();onPurchase=function() money=0 end;restock:Start();Confirm();equal(restock.job,nil,"money depletion during batch stops subsequent purchases")
equal(#requests,1,"money depletion sends no follow-up purchase")
Review();Select();onPurchase=function() bagSize=1 end;restock:Start();Confirm()
equal(counts[100],20,"lost empty bag space still permits only remaining partial-stack room")
equal(#requests,4,"full bags stop remaining reviewed deficit")
Review();Select();restock:Start();local deadline=restock.deadline;deadline.callback()
equal(restock.job,nil,"unconfirmed request expires without retry")
equal(#requests,5,"timeout never sends another purchase")
local receipt = restock.unconfirmed
restock:OnEvent("MERCHANT_CLOSED");guid="merchant-B";restock:OnEvent("MERCHANT_SHOW")
restock:Open(MerchantFrame);Select()
equal(restock.unconfirmed,receipt,"opening a different merchant preserves the unresolved receipt")
equal(restock:Start(),false,"another merchant cannot purchase while the receipt is unresolved")
restock.frame.clearPending.OnClick()
equal(restock.unconfirmed,receipt,"clearing an unresolved receipt requires confirmation")
restock.frame.clearPending.OnClick()
equal(restock.unconfirmed,nil,"explicit confirmation clears the pending purchase")
equal(next(restock.selected),nil,"manual clearing requires a new purchase selection")
equal(restock:Start(),false,"clearing a receipt cannot purchase")
equal(#requests,5,"manual clearing sends no new request")
Review();Select();onPurchase=function() guid="merchant-B" end;restock:Start();Confirm();equal(restock.job,nil,"merchant identity change cancels remaining purchases")
equal(#requests,1,"another merchant cannot receive the next request")
Review(8,3);Select();restock:Start()
local pending = restock.job.pending
restock:OnEvent("MERCHANT_CLOSED");Flush()
equal(restock.job,nil,"merchant closure cancels job")
equal(restock.frame:IsShown(),false,"merchant closure dismisses review")
equal(#requests,1,"merchant closure cancels pending continuation")
restock:OnEvent("MERCHANT_SHOW");restock:Open(MerchantFrame);Select()
equal(restock.unconfirmed,pending,"reopening the same merchant preserves the unresolved request")
equal(restock.frame.buy:IsEnabled(),false,"reopening does not re-enable the Buy button")
equal(restock:Start(),false,"reopening does not permit sending the pending quantity again")
counts[100]=pending.expected[100];restock:OnEvent("BAG_UPDATE_DELAYED");Flush()
equal(restock.unconfirmed,pending,"late bag feedback alone does not clear a paid purchase")
money=pending.money-pending.cost;restock:OnEvent("PLAYER_MONEY");Flush()
equal(restock.unconfirmed,nil,"late bag and money feedback clear the receipt across visits")
equal(restock.rows[1].quantity,0,"late purchase stock satisfies the target")
equal(#requests,1,"late settlement never resumes the cancelled batch")
Review();Select();restock:Start();local before=made;Combat(true);restock:OnEvent("PLAYER_REGEN_DISABLED");Flush()
equal(restock.job,nil,"combat stops restocking")
equal(made,before,"combat creates no review or merchant widgets")
Combat(false)
Review();Select();restock:Start();local sent=restock.job.pending;restock:Stop()
equal(restock:Start(),false,"stopping an in-flight request cannot immediately send a duplicate")
equal(#requests,5,"unconfirmed prior purchase blocks another request")
counts[100]=sent.expected[100];money=sent.money-sent.cost;restock:Refresh()
equal(restock.unconfirmed,nil,"late observed bag and money feedback clears uncertainty")
Review();Select();onPurchase=function() restock:OnEvent("UI_ERROR_MESSAGE") end;restock:Start();Confirm();equal(#requests,1,"native purchase errors stop without retry")
Review();Select();onPurchase=function() restock.frame:Hide() end;restock:Start();Confirm();equal(#requests,1,"closing review stops remaining purchases")
Review();Select();onPurchase=function() offers[1].price=50 end;restock:Start();Confirm();equal(#requests,1,"price change during batch stops the next purchase")
Review();Select();restock:Start();counts[100]=25;restock:OnEvent("BAG_UPDATE_DELAYED");Flush();equal(restock.job~=nil,true,"inventory-only feedback cannot confirm a paid purchase")
restock:Stop()
local function Visit()
    restock:OnEvent("MERCHANT_CLOSED")
    restock:OnEvent("MERCHANT_SHOW")
    Flush()
end
do
    local oldTimer=Suite.Vendor.timer
    Review(20,0);supplies.db.entries[1].automatic=true
    Suite.Vendor.timer={};bagSize=0
    Visit()
    for _=1,10 do Flush() end
    equal(restock.launchTimer~=nil,true,"a long junk sale outlasts the normal merchant data retries")
    equal(#requests,0,"restocking waits while the vendor is busy")
    Suite.Vendor.timer=nil;bagSize=4;counts[100]=15;Flush()
    equal(#requests,1,"automatic buying resumes after selling frees bag space")
    equal(requests[1].quantity,5,"the resumed purchase uses fresh stock")
    Confirm()
    counts[100]=0;Suite.Vendor.timer={};Visit()
    for _=1,130 do Flush() end
    equal(restock.launchTimer,nil,"a stalled vendor has a bounded wait")
    equal(restock.frame:IsShown(),true,"a stalled vendor falls back to manual review")
    Suite.Vendor.timer=nil;Flush()
    equal(#requests,1,"a timed-out visit never purchases later")
    Suite.Vendor.timer={};Visit();restock:OnEvent("MERCHANT_CLOSED")
    Suite.Vendor.timer=oldTimer;Flush()
    equal(#requests,1,"closing during a sale cancels the delayed purchase")
end
do
    Review(20,0)
    supplies.db.entries[1].automatic=true
    local originalSize, originalItem = C_Container.GetContainerNumSlots, GetInventoryItemID
    NUM_TOTAL_EQUIPPED_BAG_SLOTS=1
    C_Container.GetContainerNumSlots=function(bag) return bag==0 and bagSize or 0 end
    C_Container.ContainerIDToInventoryID=function(bag) return bag+20 end
    GetInventoryItemID=function() return 999 end
    Visit()
    for i=1,8 do Flush() end
    equal(#requests,0,"loading equipped bag blocks automatic orders through all retries")
    equal(restock.rows[1].carried,nil,"unknown carried stock stays unknown")
    GetInventoryItemID=function() return nil end
    Visit()
    equal(#requests,4,"verified unequipped bag permits all four automatic requests")
    Confirm()
    equal(counts[100],20,"automatic batch reaches the target without a second visit")
    NUM_TOTAL_EQUIPPED_BAG_SLOTS=0
    C_Container.GetContainerNumSlots,C_Container.ContainerIDToInventoryID,GetInventoryItemID=originalSize,nil,originalItem
end
do
    Review(20,0)
    bagSize=1
    offers={Offer(100,1,10,-1,20),Offer(101,5,25,-1,20)}
    supplies:Save(101,20)
    restock:Refresh("all")
    equal(restock.frame.buy:GetText(),"Buy 20 items","one free slot is shared across selected offers")
    equal(restock.rows[2].quantity,0,"second offer cannot reuse the first slot")
    equal(restock.rows[2].cost,0,"blocked quantity adds no cost")
    equal(restock.rows[2].limit,"Bag space","shortage explains the shared limit")
    restock.frame.rows[1].OnClick()
    equal(restock.rows[2].quantity,20,"deselecting first offer releases the slot")
    equal(restock.rows[2].cost,100,"released slot is priced by bundle")
    restock.frame.rows[1].OnClick()
    bagSize=2
    equal(restock:Start(),false,"changed shared allocation requires a new review")
    equal(#requests,0,"changed allocation cannot start a partial order")
    counts={[101]=13}
    restock:Refresh("all")
    equal(restock.rows[2].quantity,5,"partial stack still fits one complete bundle")
    equal(restock.frame.buy:GetText(),"Buy 25 items","total includes only fitting bundles")
    equal(restock:Start(),true,"reviewed shared allocation can be purchased")
    equal(restock.job.budget,225,"job budget matches feasible quantities")
    equal(#requests,2,"both selected items are sent before feedback")
    counts[100]=20;money=money-225;restock:OnEvent("PLAYER_MONEY");Flush()
    equal(restock.job~=nil,true,"the first item and full payment cannot confirm a missing second item")
    Confirm()
    equal(requests[2].quantity,5,"second batch uses only the partial stack")
    equal(restock.job,nil,"shared order finishes without another purchase")
    Review(20,0)
    bagSize=1
    offers={Offer(100,1,10,-1,20),Offer(101,5,25,-1,20)}
    supplies:Save(101,20)
    restock:Refresh("all")
    equal(restock:Start(),true,"one selected target fits")
    Confirm()
    equal(#requests,1,"no request for the target with no room")
    equal(restock.frame.status:GetText(),"Bought 20 items. Still need 20 across 1 target.","completion includes selected targets with no room")
end
Review(20);counts={};offers={Offer(100,5,3600,-1,20)};offers[1].name="Homemade Cherry Pie"
do
    local original, scans = restock.Bags, 0
    restock.Bags = function(...)
        scans = scans + 1
        return original(...)
    end
    Visit()
    restock.Bags = original
    equal(scans,1,"visit review and initial display share one complete bag scan")
end
equal(restock.frame:IsShown(),true,"vendor visit opens the default shortage confirmation")
equal(restock.frame.buy:GetText(),"Buy 20 items","confirmation names the actual missing quantity")
equal(restock.frame.total:GetText():find("1g 44s 0c",1,true)~=nil,true,"confirmation shows the exact total")
equal(#requests,0,"an unchecked target never purchases on opening")
equal(restock.launcher:GetText(),"Hide Restock","vendor toggle reflects the visible companion")
equal(restock.launcher.point[3],"BOTTOMRIGHT","vendor toggle sits beside the native bottom tabs")
restock.launcher.OnClick()
equal(restock.frame:IsShown(),false,"vendor toggle hides the companion")
equal(restock.launcher:GetText(),"Show Restock","vendor toggle reflects the hidden companion")
restock.launcher.OnClick()
equal(restock.frame:IsShown(),true,"vendor toggle reopens the companion")
equal(restock.frame.point[2],MerchantFrame,"reopening from the vendor toggle restores the dock")
restock.launcher.OnClick();restock:OnEvent("MERCHANT_UPDATE");Flush()
equal(restock.frame:IsShown(),false,"a merchant update cannot reopen a skipped confirmation")
equal(#requests,0,"skipping a confirmation never purchases")
Visit()
restock.frame.buy.OnClick();Confirm()
equal(counts[100],20,"confirming buys the target quantity")
Visit()
equal(restock.frame:IsShown(),false,"a stocked visit does not prompt")
equal(#requests,1,"a stocked visit sends no further purchases")
Review(20);counts={};offers={Offer(100,5,3600,-1,20),Offer(777,1,20,-1,20)}
supplies:Save(777,2);restock:Refresh()
local automatic=restock.frame.rows[1].automatic
automatic:SetChecked(true);automatic.OnClick(automatic)
equal(supplies.db.entries[1].automatic,true,"the checkbox saves per-item opt-in")
equal(#requests,0,"checking a target waits for a future visit")
supplies:InitializeCharacter(supplies.db);supplies:Save(100,20)
equal(supplies.db.entries[1].automatic,true,"loading and editing a target preserve automatic purchase")
Visit()
equal(#requests,1,"checked target purchases on vendor open")
equal(requests[1].index,1,"only the checked offer can purchase automatically")
equal(requests[1].quantity,20,"automatic purchase fills the checked deficit")
Confirm()
equal(#requests,1,"unchecked target waits after the automatic purchase")
equal(restock.selected[777],true,"unchecked shortage is selected for confirmation")
restock.frame.buy.OnClick();Confirm()
equal(counts[777],2,"confirming the remaining unchecked target purchases it")
Review(20);counts={};offers={Offer(100,5,3600,-1,20)};supplies.db.entries[1].automatic=true
restock:OnEvent("MERCHANT_CLOSED");restock:OnEvent("MERCHANT_SHOW");restock:OnEvent("MERCHANT_CLOSED");Flush()
equal(#requests,0,"merchant closure cancels an automatic purchase before dispatch")
money=100;Visit()
equal(#requests,0,"automatic purchasing respects available gold")
equal(restock.frame.buy:IsEnabled(),false,"an unaffordable review leaves purchase disabled")
money=100000;Visit()
equal(#requests,1,"new visit can send the affordable automatic purchase")
Visit()
equal(#requests,1,"an unresolved automatic purchase survives reopening without another request")
equal(restock.frame.buy:IsEnabled(),false,"an unresolved automatic purchase blocks confirmation too")
Suite.db.merchantRestock=false;restock:Apply();equal(next(restock.events.registered),nil,"disabling feature releases all merchant events")
equal(restock.launcher:IsShown(),false,"disabling feature hides merchant launcher")
do
    local owner = Frame()
    MerchantItem1ItemButton=owner
    local create=CreateFrame
    CreateFrame=function(kind,...)
        local widget=create(kind,...)
        if kind=="EditBox" then
            widget.SetFocus=function(self)self.focused=true end
            widget.ClearFocus=function(self)self.focused=false end
            widget.HighlightText=function(self)self.highlighted=true end
        end
        return widget
    end
    owner.GetID=function() return 1 end;owner:Show()
    StackSplitFrame=CreateFrame("Frame")
    local split=StackSplitFrame
    split.OpenStackSplitFrame=function(self,max,parent,_,_,bundle)
        self.maxStack,self.owner,self.minSplit,self.split=max,parent,bundle,bundle
        self:Show()
    end
    split.UpdateStackText=function() end
    StackSplitFrame.IsForbidden=function()return false end
    StackSplitFrame.IsProtected=function()return false end
    MERCHANT_HIGH_PRICE_COST=1500000
    equal(Suite.db.merchantBulkBuy,false,"one-time orders default off")
    Suite.db.merchantBulkBuy=true
    restock.unconfirmed=nil;restock:Apply()
    requests={};counts={[777]=20};offers={Offer(777,1,10,-1,20)};bagSize=6;money=100000
    Visit()
    local function ShiftClick(parent)
        split:OpenStackSplitFrame(20,parent or owner,"BOTTOMLEFT","TOPLEFT",offers[1].stackCount)
    end
    local function TypeStacks(n)
        local input=restock.bulk.input
        assert(input:IsShown() and input.focused and input.numeric and input.highlighted)
        local digits=tostring(n)
        for i=1,#digits do
            input:SetText(digits:sub(1,i))
            input.OnTextChanged(input,true)
        end
    end
    local function Okay()
        split:Hide()
        split.owner:SplitStack(split.split)
    end
    offers[1].hasExtendedCost=true;ShiftClick()
    equal(split.owner,owner,"special cost stays native")
    offers[1].hasExtendedCost=false;owner.showNonrefundablePrompt=true;ShiftClick()
    equal(split.owner,owner,"native warning stays native")
    owner.price=10
    GetMerchantItemCostInfo=function()return 1 end
    ShiftClick();equal(split.owner,owner,"non-gold cost remains native")
    GetMerchantItemCostInfo=function()return 0 end
    local other=Frame();ShiftClick(other)
    equal(split.owner,other,"unrelated split owner stays untouched")
    ShiftClick()
    equal(split:IsShown(),true,"native picker stays visible")
    equal(split.owner,restock.bulkProxy,"native Okay routes through Suite batch validation")
    local price = restock.bulk
    GOLD_AMOUNT_TEXTURE,SILVER_AMOUNT_TEXTURE,COPPER_AMOUNT_TEXTURE="%d[G]","%d[S]","%d[C]"
    restock.bulkOffer.price=45
    TypeStacks(1)
    equal(price.total:GetText(),"45[C]","copper price uses a single coin denomination")
    equal(price.caption:GetText(),"Cost","caption stays separate from the price")
    equal(price:GetWidth(),152,"compact price fits inside picker width")
    equal(price:GetHeight(),28,"short price stays on one line")
    restock.bulkOffer.price=10045
    TypeStacks(1)
    equal(price.total:GetText(),"1[G]  45[C]","zero silver is omitted")
    restock.bulkOffer.price=0
    TypeStacks(1)
    equal(price.total:GetText(),"Free","zero cost is explicit")
    local measure=price.total.GetUnboundedStringWidth
    price.total.GetUnboundedStringWidth=function()return 128 end
    restock.bulkOffer.price=10
    TypeStacks(100)
    equal(price:GetHeight(),46,"long totals get a separate line")
    price.total.GetUnboundedStringWidth=measure
    TypeStacks(4)
    owner.showNonrefundablePrompt=false
    equal(split.split,4,"typed Weak Flux quantity updates the native picker")
    split.split=5;split:UpdateStackText()
    equal(restock.bulk.input:GetText(),"5","arrow changes update the editable number")
    restock.bulk.input:SetText("");restock.bulk.input.OnTextChanged(restock.bulk.input,true);Okay()
    equal(#requests,0,"clearing the field cannot purchase a previous value")
    ShiftClick();TypeStacks(101);Okay()
    equal(#requests,0,"insufficient room never silently reduces a one-time purchase")
    ShiftClick();TypeStacks(100)
    equal(restock.bulk.total:GetText(),"10[S]","full cost shown before acceptance")
    equal(#requests,0,"typing never buys")
    restock.bulk.input.OnEnterPressed()
    equal(restock.bulk.input.focused,false,"accepting releases typing focus")
    equal(#requests,5,"Shift-click buys five lots without a restock target")
    for _,request in ipairs(requests)do equal(request.quantity,20,"one-time order observes merchant limit")end
    Confirm()
    equal(counts[777],120,"one-time quantity is additional to existing bags")
    equal(restock.bulk:IsShown(),false,"price hides with picker")
    equal(#supplies.db.entries,1,"one-time buying adds no target")
    equal(supplies.db.entries[1].automatic,true,"existing automatic preferences stay intact")
    counts={};requests={};offers[1].stackCount=5;ShiftClick()
    TypeStacks(123456);Okay()
    equal(#requests,0,"large input is accepted by picker but cannot exceed the request limit")
    ShiftClick();TypeStacks(20);offers[1].price=11;Okay()
    equal(#requests,0,"changed price blocks acceptance")
    ShiftClick();TypeStacks(20);restock.bulk.input.OnEscapePressed();Flush()
    equal(#requests,0,"Cancel sends no request")
    ShiftClick();TypeStacks(20)
    equal(split.split,100,"twenty five-item stacks show 100 total")
    equal(price.caption:GetText(),"20 stacks","bundle count stays visible")
    equal(restock.bulk.total:GetText(),"2[S]  20[C]","milk cost uses the bundle count")
    Okay()
    equal(#requests,5,"100 bundled units require five purchases of 20")
    restock:OnEvent("MERCHANT_CLOSED");Visit();ShiftClick()
    equal(#requests,5,"reopening preserves unresolved purchase")
    equal(restock.bulk.clear:GetText(),"Clear pending","standalone receipt can be reviewed without Restock")
    restock.bulk.clear.OnClick();restock.bulk.clear.OnClick()
    equal(restock.unconfirmed,nil,"clearing requires two clicks")
    equal(#requests,5,"clearing a receipt never buys")
    Combat(true);restock:OnEvent("PLAYER_REGEN_DISABLED");Combat(false)
    equal(split:IsShown(),false,"combat closes the picker")
    Suite.db.merchantBulkBuy=false;restock:Apply();ShiftClick()
    equal(split.owner,owner,"opt-out restores native handling")
end
for k in pairs(restock)do restock[k]=nil end;for k,v in pairs(state)do restock[k]=v end
Suite.db,supplies.db,Suite.Vendor.MerchantOpen,Suite.pending=oldDB,oldSupplies,oldOpen,oldPending
for _,k in ipairs(names)do _G[k]=globals[k]end
Combat(false)
