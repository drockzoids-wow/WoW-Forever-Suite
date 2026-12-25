local Suite,equal,Frame,Combat,events = ...
local p,view,gui=Suite.Profiles,Suite.ProfileSettings,Suite.GUI
local old={db=Suite.db,account=WoWForeverSuiteDB,character=WoWForeverSuiteCharDB,store=p.store,state=p.state,
    id=p.activeID,personal=p.activePersonal,guid=p.guid,pending=p.reloadPending,unit=UnitGUID,name=UnitName,
    realm=GetNormalizedRealmName,reload=ReloadUI,apply=Suite.Apply,page=gui.page,shown=gui.frame:IsShown(),
    leveling=Suite.Leveling.db,training=Suite.Training.db,macros=Suite.macroDB,
    windows=Suite.Windows.positions,loaded=Suite.loadedSavedVariables}
local reloads,applied=0,0
ReloadUI=function() reloads=reloads+1 end
Suite.Apply=function() applied=applied+1 end
UnitGUID=function() return "Profile-A" end
UnitName=function() return "Alice" end
GetNormalizedRealmName=function() return "Realm" end
Combat(false)
local function Load(db,char,guid,name)
    UnitGUID=function() return guid or "Profile-A" end
    UnitName=function() return name or "Alice" end
    WoWForeverSuiteDB,WoWForeverSuiteCharDB=db,char
    events.OnEvent(events,"ADDON_LOADED","WoWForeverSuite")
    p:RegisterCharacter()
    return WoWForeverSuiteDB,WoWForeverSuiteCharDB
end
local db,char=Load({quickLoot=true,windowTools=true,windowPositions={Bag={x=0.2,y=0.1,scale=1.2}},guiPosition={x=0.2,y=0.1,scale=1.2},
    meterWindows={{width=360}},inventory={schema=1,characters={keep={money=42}},accountBanks={}},
    macroOwnership={keep="manual"},mailContacts={schema=2,entries={},removed={}},
    bagSpaceBlacklist={[123]=true}}, {scoring={schema=1,active="healer",preference="stats",profiles={}},entries={}})
equal(#p.store.entries,1,"migration creates only Default")
equal(p.activeID,"default","existing characters automatically use Default")
equal(p.activePersonal,false,"existing shared behavior is preserved")
do
    local normalizedRealm, realm = GetNormalizedRealmName, GetRealmName
    GetNormalizedRealmName = function() return "" end
    GetRealmName = GetNormalizedRealmName
    p:RegisterCharacter()
    equal(p.store.characters["Profile-A"].realm, "Realm", "blank realm APIs retain the registered profile source label")
    GetNormalizedRealmName, GetRealmName = normalizedRealm, realm
end
equal(Suite.db.quickLoot,true,"migration preserves existing feature choices")
equal(Suite.db.minimapButton,true,"launcher default stays visible")
equal(Suite.db.guiPosition.scale,1.2,"migration preserves shared Suite panel layout")
equal(char.suiteProfile,p.state,"character assignment survives macro root reconstruction")
equal(char.windowPositions.Bag.x,0.2,"legacy shared window layout migrates into current character")
equal(Suite.Windows.positions,char.windowPositions,"window tools bind to character SavedVariables")
equal(db.windowPositions,nil,"account no longer stores live window layouts")
equal(p:Find("default").values.windowPositions,nil,"shared profiles exclude window layouts")
assert(loadfile("tests/window_character_storage_spec.lua"))(Suite,equal)
local inventory,ownership,contacts,blacklist=db.inventory,db.macroOwnership,db.mailContacts,db.bagSpaceBlacklist
local default=p:Find("default")
equal(default.values.inventory,nil,"inventory snapshots excluded")
equal(default.values.mailContacts,nil,"mail contacts excluded")
equal(default.values.macroOwnership,nil,"macro ownership excluded")
equal(default.values.bagSpaceBlacklist,nil,"item protection rules excluded")
equal(default.values.scorePreset,nil,"legacy scoring preference excluded")
equal(default.values.setupGuide,nil,"guide completion excluded")
equal(default.values.settingsProfiles,nil,"no recursive profile snapshots")
Suite.db.progressBarTextRestore="0";Suite.db.bagSortDirectionRestore=false
local copy=p:Create("Quiet")
equal(copy,"p1","new profiles use stable IDs")
equal(p.activeID,"default","saving a copy never changes active settings")
equal(p:Find(copy).values.quickLoot,true,"copies capture current choices")
equal(p:Find(copy).values.progressBarTextRestore,nil,"native text restoration state excluded")
equal(p:Find(copy).values.bagSortDirectionRestore,nil,"native bag restoration state excluded")
p:Find(copy).values.quickLoot=false
p:Find(copy).values.autoQuestPickup=true
p:Find(copy).values.guiPosition.x=-0.3
equal(db.guiPosition.x,0.2,"copies do not alias live layouts")
equal(p:Create("quiet"),nil,"duplicate names ignore case")
equal(p:Create("|cff00ff00bad"),nil,"formatting cannot enter profile labels")
equal(p:Create(" \n "),nil,"control characters rejected")
equal(p:Rename("default","Other"),false,"Default remains recognizable")
local review=p:Review(copy,false)
equal(#review.enabled,1,"review explicitly lists newly enabled optional features")
equal(review.enabled[1],"Automatically pick up quests","review uses user-facing feature labels")
equal(#review.changes>=3,true,"review includes settings and layout changes")
local changed=false
for _,line in ipairs(review.changes) do if line=="Suite panel position" then changed=true end end
equal(changed,true,"layout changes have readable labels")
Combat(true)
equal(p:Activate(review),false,"combat cannot queue a later profile switch")
equal(p:Create("Combat"),nil,"combat cannot create profiles")
equal(p:Rename(copy,"Combat"),false,"combat cannot rename profiles")
equal(p:Delete(copy),false,"combat cannot delete profiles")
equal(reloads,0,"combat never requests a reload")
equal(char.suiteProfile.id,"default","blocked switch keeps assignment")
Combat(false)
p:Find(copy).values.chatFontSize=18
equal(p:Activate(review),false,"stale review cannot apply changed target")
review=p:Review(copy,false)
equal(p:Activate(review),true,"reviewed switch is accepted")
equal(reloads,1,"explicit switch requests exactly one native reload")
equal(applied,0,"switch never hot-applies modules or protected layouts")
equal(p.activeID,"default","runtime still represents outgoing profile until reload")
equal(char.suiteProfile.id,copy,"next-login selection is persisted separately")
equal(db.quickLoot,true,"outgoing live settings stay coherent until reload")
equal(p:Create("Pending"),nil,"pending switch blocks competing mutations")
p:SaveActive()
local legacyValues = p:Find(copy).values
for key in pairs(Suite.alwaysEnabled) do legacyValues[key] = false end
legacyValues.itemLevels = false
db,char=Load(Suite.Copy(db),Suite.Copy(char))
equal(p.activeID,copy,"reload resolves selected named profile")
equal(db.quickLoot,false,"reload installs target settings")
equal(db.autoQuestPickup,true,"explicitly reviewed feature activation persists")
equal(db.guiPosition.x,-0.3,"reload installs the target layout")
equal(char.windowPositions.Bag.x,0.2,"profile switch preserves the character's native window layout")
equal(db.inventory.characters.keep.money,42,"inventory retained across reload")
equal(db.macroOwnership.keep,"manual","macro ownership retained across reload")
for key in pairs(Suite.alwaysEnabled) do
    equal(db[key], true, "legacy profile cannot disable built-in " .. key)
    equal(p:Find(copy).values[key], nil, "legacy profile drops the obsolete switch " .. key)
end
equal(db.itemLevels, false, "profile reload preserves an item-level display opt-out")
equal(db.progressBarTextRestore,"0","native restoration value survives profile switch")
equal(db.bagSortDirectionRestore,false,"native false restoration survives profile switch")
-- Personal differences inherit unchanged shared keys, and remain private to this character.
equal(p:Activate(p:Review(copy,true)),true,"personal scope is an explicit reload operation")
db,char=Load(Suite.Copy(db),Suite.Copy(char))
db.quickLoot=true;db.guiPosition.x=0.4;Suite.Windows.positions.Bag.x=0.45;p:SaveActive()
equal(p.state.overrides[copy].quickLoot,true,"changed boolean becomes a personal override")
equal(p.state.overrides[copy].chatFontSize,nil,"unchanged keys are inherited")
equal(p:Find(copy).values.quickLoot,false,"personal choice does not change shared profile")
equal(p:Find(copy).values.guiPosition.x,-0.3,"personal drag does not change shared layout")
equal(char.windowPositions.Bag.x,0.45,"drag writes directly to character storage")
equal(p:Find(copy).values.windowPositions,nil,"profile saves never publish private windows")
local alice=Suite.Copy(char)
local bob={suiteProfile={id=copy,personal=false,overrides={}}}
db,bob=Load(Suite.Copy(db),bob,"Profile-B","Bob")
equal(db.quickLoot,false,"second character sees shared setting")
equal(db.guiPosition.x,-0.3,"second character sees shared Suite panel layout")
equal(next(bob.windowPositions),nil,"new character starts without another character's window positions")
Suite.Windows.positions.Bag={x=-0.2,y=0.2,scale=0.9}
db.chatFontSize=20;p:SaveActive()
db,char=Load(Suite.Copy(db),alice)
equal(db.quickLoot,true,"personal override survives character round trip")
equal(db.guiPosition.x,0.4,"personal Suite panel layout survives character round trip")
equal(char.windowPositions.Bag.x,0.45,"first character keeps its private bag position")
equal(bob.windowPositions.Bag.x,-0.2,"other character keeps its distinct bag position")
equal(db.chatFontSize,20,"untouched keys inherit another character's shared edit")
equal(p:Delete(copy),false,"active and assigned profiles cannot be deleted")
local fromBob=p:Create("Bob's setup","Profile-B")
equal(p:Find(fromBob).values.quickLoot,false,"copy-from-character uses that character's recorded effective setup")
equal(p:Find(fromBob).values.chatFontSize,20,"recorded source captures latest saved settings")
db.chatFontSize=22
equal(p:Find(fromBob).values.chatFontSize,20,"character copies are independent")
equal(p:Create("Missing","none"),nil,"missing source never silently copies current character")
local disposable=p:Create("Disposable")
equal(p:Rename(disposable,"Renamed"),true,"inactive profile can be renamed")
equal(p:Delete(disposable),true,"unused profile can be deleted")
equal(p:Find(disposable),nil,"deleted profile is removed")
-- Disabling personal scope keeps private changes available without publishing them.
equal(p:Activate(p:Review(copy,false)),true,"return to shared settings can be reviewed")
db,char=Load(Suite.Copy(db),Suite.Copy(char))
equal(db.quickLoot,false,"shared scope restores shared setting")
equal(char.suiteProfile.overrides[copy].quickLoot,true,"personal override remains saved")
equal(p:Activate(p:Review(copy,true)),true,"personal scope can resume")
db,char=Load(Suite.Copy(db),Suite.Copy(char))
equal(db.quickLoot,true,"resuming personal scope restores private setting")
-- Corruption, cycles and restricted values are filtered without serializing them.
local secret={secret=true}
local cyclic={};cyclic.loop=cyclic
db.meterWindows=cyclic;db.castbars={player={width=0/0,height=secret},target={enabled=true,match="player"},focus={enabled=false,match="manual"}}
p:SaveActive()
equal(p.state.overrides[copy].meterWindows.loop,nil,"cycles cannot enter a snapshot")
equal(p.state.overrides[copy].castbars.player.width,nil,"nonfinite nested numbers are discarded")
equal(p.state.overrides[copy].castbars.player.height,nil,"restricted nested values are discarded")
equal(p.state.overrides[copy].castbars.target.enabled,true,"readable nested preferences are retained")
equal(p.state.overrides[copy].castbars.target.match,"player","matching source survives personal-profile snapshots")
equal(p.state.overrides[copy].castbars.focus.match,"manual","explicit reset or manual choice survives personal-profile snapshots")
local corrupt=Suite.InitializeDB(nil)
corrupt.settingsProfiles={entries={{id="p9",name="Default",values={quickLoot=true}},
    {id="p2",name="Good",values={quickLoot=secret,chatFontSize=secret}},
    {id="p2",name="Duplicate",values={}}},characters={bad=secret}}
Suite.db=corrupt;p:Initialize(corrupt,{id=secret,personal=secret,overrides=secret})
equal(p.activeID,"default","restricted assignment falls back safely")
equal(p.activePersonal,false,"restricted personal flag never used as truth")
equal(p:Find("p9"),nil,"Default name is reserved")
equal(p:Find("p2").values.quickLoot,false,"restricted top-level preference uses safe default")
equal(#p.store.entries,2,"duplicate IDs discarded")
for i=#p.store.entries+1,p.limit do equal(p:Create("Profile "..i)~=nil,true,"bounded profile slots available") end
equal(p:Create("Overflow"),nil,"profile count is bounded")
-- Default and selected assignments also survive absent/corrupt character records.
Suite.db=Suite.InitializeDB(nil)
p:Initialize(Suite.db,{id="removed-profile",personal=false,overrides={}})
equal(p.activeID,"default","missing profile selection safely returns to Default")
equal(Suite.db.quickLoot,false,"fresh default keeps optional features off")
equal(Suite.db.minimapButton,true,"fresh default retains launcher")
local preservedInventory=Suite.db.inventory
Suite.db.progressBarTextRestore="1"
p:Initialize(Suite.db,p.state)
equal(Suite.db.inventory,preservedInventory,"profile projection preserves recorded-data identity")
equal(Suite.db.progressBarTextRestore,"1","projection preserves native restoration identity")
local orphaned=Suite.InitializeDB(nil)
orphaned.settingsProfiles={entries={}}
for i=1,12 do orphaned.settingsProfiles.entries[i]={id="p"..i,name="Stored "..i,values={}} end
Suite.db=orphaned
p:Initialize(orphaned,{id="p12",personal=false,overrides={}})
equal(#p.store.entries,12,"repair reserves one of the bounded slots for Default")
equal(p.activeID,"default","repair cannot select a profile dropped to make room for Default")
do
    local account, main = Load(nil,nil)
    local retired = p:Create("Retired")
    local _, alt = Load(account,{suiteProfile={id=retired,personal=true}},"Profile-B","Bob")
    account.autoSellJunk=true
    p:SaveActive()
    equal(p:Activate(p:Review("default",false)),true,"alt switches away before deletion")
    Load(account,alt,"Profile-B","Bob")
    Load(account,main)
    equal(p:Delete(retired),true,"unused profile can be removed")
    Load(account,main)
    local replacement = p:Create("Replacement")
    equal(replacement=="p2",true,"deleted highest ID stays retired after reload")
    Load(account,alt,"Profile-B","Bob")
    equal(p:Effective(replacement,true).autoSellJunk,false,"offline alt cannot inherit retired auto-selling")
    account.settingsProfiles.nextID=nil
    Load(account,main)
    equal(p:Create("Legacy"),"p3","legacy store recovers counter from existing IDs")
end
-- Actual UI handlers: navigation, naming, copy source, review, cancellation and combat state.
db,char=Load(Suite.InitializeDB(nil),nil)
gui.frame:Show();gui:Select("profiles")
equal(view.panel:GetWidth(),780,"profile form uses the shared wide details area")
equal(view.active:GetText(),"Active: Default","active profile is prominent")
equal(gui.profileSubtitle:GetText(),"Profile: Default  /  Shared","every page identifies the current editing scope")
equal(view.shared.enabled,false,"active scope is visibly disabled")
equal(view.shared.label.textColor[4],0.74,"disabled actions have dimmed labels")
equal(view.personal.label.textColor[1],0.88,"available actions use shared ivory labels")
equal(view.personal.enabled,true,"character scope is available")
view.copy.OnClick(view.copy)
equal(view.copyStatus:GetText(),"Enter a name for the new profile.","empty copy name has feedback next to the action")
equal(#p.store.entries,1,"empty copy name leaves profiles alone")
view.copyName:SetText("UI copy");view.copy.OnClick(view.copy)
equal(view.selected,"p1","GUI copy selects its new saved profile")
equal(p.activeID,"default","GUI copy does not activate automatically")
equal(view.copyName:GetText(),"","copy name clears after success")
equal(view.copyStatus:GetText(),"Created UI copy. Click Switch profile below to use it.","copy feedback explains how to activate the new profile")
for _, button in ipairs({view.use,view.delete}) do
    equal(#button.suiteFlatBorder,4,"profile actions draw all four solid edges")
    equal(-button.point[3] + button:GetHeight() <= gui.viewportHeight,true,"profile action fits in the default viewport")
end
gui:ScrollTo(12)
view.delete.OnClick(view.delete)
equal(view.confirm.actionRole,"danger","deletion confirmation uses the destructive action style")
equal(view.confirm.label:GetText(),"Confirm delete","delete stages its own confirmation")
equal(gui.scrollOffset,gui.scrollFrame.suiteMaximum,"staging deletion reveals its confirmation and Cancel")
view.cancel.OnClick(view.cancel)
equal(p:Find("p1")~=nil,true,"leaving delete review keeps the saved profile")
equal(gui.scrollOffset,12,"cancelling restores the offset from before the review")
view.use.OnClick(view.use)
equal(view.review.id,"p1","GUI switch is staged for review")
equal(view.confirm.actionRole,"primary","switching clears the previous delete styling")
equal(view.confirm:IsShown(),true,"final reload action appears only after review")
equal(gui.scrollOffset,gui.scrollFrame.suiteMaximum,"switch review scrolls fully to its confirmation")
view.cancel.OnClick(view.cancel)
equal(view.review,nil,"cancel does not change saved selection")
equal(p.state.id,"default","cancel retains current assignment")
view.personal.OnClick(view.personal)
equal(view.review.personal,true,"personal scope uses same review path")
Combat(true);view.panel.OnEvent(view.panel,"PLAYER_REGEN_DISABLED")
equal(view.confirm.enabled,false,"review action disables in combat")
local before=reloads;view.confirm.OnClick(view.confirm)
equal(reloads,before,"UI combat guard prevents invoking switch")
Combat(false);view.panel.OnEvent(view.panel,"PLAYER_REGEN_ENABLED")
equal(view.confirm.enabled,true,"action re-enables after combat without auto-activation")
gui:Select("overview")
equal(view.review,nil,"leaving page discards unconfirmed review")
equal(p.state.id,"default","navigation never changes profile")
equal(Suite.SettingsCatalog:Search("settings profiles")[1].page,"profiles","profile controls are searchable")
SlashCmdList.WOWFOREVERSUITE("profiles")
equal(gui.page,"profiles","dedicated slash shortcut reaches Profiles")
for _,control in ipairs({view.shared,view.personal,view.use,view.delete,view.rename,view.savedProfile,view.source,view.copy,view.copyName,view.name}) do
    local point=control.point
    equal(point[2]>=0 and point[2]+control:GetWidth()<=780,true,"profile controls remain inside content width")
end
equal(gui.contentHeight>=view.panel:GetHeight()+36,true,"full profile form scrolls above footer")
for _,control in ipairs({view.savedProfile,view.source}) do
    equal(control.label.justifyH,"LEFT","profile selectors use left-aligned labels")
    equal(control:GetWidth()-control.label:GetWidth(),40,"long labels leave room for the dropdown chevron")
end
view.savedProfile.OnClick(view.savedProfile)
equal(view.pickerPopup:IsShown(),true,"saved profiles opens the picker")
equal(view.pickerPopup.point[2],view.savedProfile,"saved profiles dropdown is anchored to its selector")
equal(view.pickerTitle:GetText(),"Choose a saved profile","picker identifies the list it displays")
equal(view.pickerRows[1].label:GetText(),"Active · Default","active profile is distinguished in the saved choices")
equal(view.pickerNext:IsShown(),false,"a short list needs no pagination controls")
view.savedProfile.OnClick(view.savedProfile)
equal(view.pickerPopup:IsShown(),false,"clicking the same selector closes its picker")
-- Source picker is paged rather than requiring a long cycle through alts.
for i=1,14 do p.store.characters["Other-"..i]={name="Alt "..i,realm="Realm",id="default",personal=false,values=p:Settings(db)} end
view:Refresh();view.source.OnClick(view.source)
equal(view.pickerPopup:IsShown(),true,"source picker opens without changing settings")
equal(view.pickerPopup.point[2],view.source,"copy source dropdown is anchored to its selector")
equal(view.pickerTitle:GetText(),"Choose a character","character picker has a descriptive title")
equal(gui.scrollOffset,0,"source popup opens fully inside the viewport")
equal(view.pickerRows[1].label:GetText(),"This character (current settings)","current character is always first source")
local lastSourceRow=view.pickerRows[#view.pickerRows]
local pickerTop=-view.source.point[3]+view.source:GetHeight()-view.pickerPopup.point[5]
equal(pickerTop+view.pickerPopup:GetHeight()<=gui.viewportHeight,true,"full popup fits below the visible source selector")
equal(pickerTop+view.pickerPopup:GetHeight()>-view.use.point[3]+view.use:GetHeight(),true,"the full popup covers the underlying action row")
local rowBottom=-lastSourceRow.point[3]+lastSourceRow:GetHeight()
local footerTop=-view.pickerNext.point[3]
equal(lastSourceRow:IsShown(),true,"full character picker shows its last row")
equal(footerTop-rowBottom,20,"last character row has padding above the footer")
equal(view.pickerPopup:GetHeight()-footerTop-view.pickerNext:GetHeight()>=14,true,"picker includes padding below the footer")
view.pickerRows[2]:OnMouseWheel(-1)
equal(view.pickerPage,2,"wheel over a character row moves forward a page")
view.pickerPopup:OnMouseWheel(-1)
equal(view.pickerPage,3,"wheel over dropdown background moves forward a page")
view.pickerRows[1]:OnMouseWheel(-1)
equal(view.pickerPage,3,"wheel stays on the last page at the boundary")
view.pickerPrev:OnMouseWheel(1)
equal(view.pickerPage,2,"wheel over dropdown footer moves back a page")
equal(gui.scrollOffset,0,"wheel inside the dropdown leaves the settings page in place")
view.pickerRows[3].OnClick(view.pickerRows[3])
equal(view.sourceIndex,9,"source choice selects exact paged character")
equal(view.pickerPopup:IsShown(),false,"source picker closes after choosing")
local selectedSource=p.store.characters[view.sourceGUID]
selectedSource.values.chatFontSize=23
selectedSource.name="A newly sorted name"
view:Refresh()
equal(view.sourceIndex,2,"selected character stays selected when its row changes")
equal(view.source.label:GetText(),"A newly sorted name - Realm","picker names the selected copy source")
view.copyName:SetText("Selected alt copy");view.copy.OnClick(view.copy)
equal(p:Find(view.selected).values.chatFontSize,23,"copy uses the selected character's actual saved setting")
equal(p:Find(view.selected).name,"Selected alt copy","copy uses its separate new-profile name")
equal(p.activeID,"default","copying an alt never switches the active profile")
view.source.OnClick(view.source);gui:Select("overview")
equal(view.pickerPopup:IsShown(),false,"navigation dismisses the source popup")
gui:Select("profiles")
for i=3,8 do p:Create("Extra "..i) end
view:Refresh();view.source.OnClick(view.source);view.savedProfile.OnClick(view.savedProfile)
equal(view.pickerKind,"profiles","opening Saved Profiles replaces the character picker")
view.pickerRows[1]:OnMouseWheel(-1)
equal(view.pickerPage,2,"saved profile dropdown supports mouse-wheel paging")
view.pickerRows[1].OnClick(view.pickerRows[1])
equal(view.selected,p.store.entries[7].id,"paged profile row selects correct saved ID")
equal(view.savedProfile.label:GetText(),p.store.entries[7].name,"selected profile is shown in the dropdown")
equal(p.activeID,"default","choosing a saved profile does not activate it")
view.savedProfile.OnClick(view.savedProfile)
equal(view.pickerPage,2,"reopening starts on the selected profile's page")
Combat(true);view.panel.OnEvent(view.panel,"PLAYER_REGEN_DISABLED")
equal(view.pickerPopup:IsShown(),false,"entering combat dismisses the open picker")
Combat(false);view.panel.OnEvent(view.panel,"PLAYER_REGEN_ENABLED")
view.delete.OnClick(view.delete)
equal(view.removing,view.selected,"deletion requires explicit review")
local retained=view.selected;view.cancel.OnClick(view.cancel)
equal(p:Find(retained)~=nil,true,"cancelling deletion preserves profile")
view.delete.OnClick(view.delete);view.confirm.OnClick(view.confirm)
equal(p:Find(retained),nil,"confirmed deletion removes only selected unused profile")
equal(p:Review("default",secret),nil,"restricted scope cannot be used in a condition")
equal(p:Activate({id="default",personal=secret,values={}}),false,"restricted activation scope rejected")
equal(p:Activate({id="default",personal="yes",values={}}),false,"nonboolean activation scope rejected")
-- Review text and every action remain reachable even for a large settings change.
local many=p:Create("Review many")
for key,value in pairs(p:Find(many).values) do if type(value)=="boolean" then p:Find(many).values[key]=not value end end
view:Review(many,false)
equal(view.reviewText:GetHeight()>62,true,"review expands to disclose a large change set")
equal(-view.confirm.point[3]>=562+view.reviewText:GetHeight(),true,"confirmation follows all review text")
equal(view.panel:GetHeight()>=-view.confirm.point[3]+view.confirm:GetHeight(),true,"expanded form includes final action")
equal(gui.contentHeight>=view.panel:GetHeight()+36,true,"expanded review can scroll above footer")
view.cancel.OnClick(view.cancel)
-- First construction in combat is deferred and cancelled by navigation.
local builtPanel=view.panel
view.panel=nil;Combat(true);view:Build()
equal(type(Suite.pending.profilesBuild),"function","first profile panel construction defers in combat")
view:Dismiss()
equal(Suite.pending.profilesBuild,nil,"navigation cancels deferred construction")
view.panel=builtPanel;Combat(false)
-- Missing native reload function retains the chosen assignment and gives an actionable fallback.
ReloadUI=nil
local ok,message=p:Activate(p:Review("p1",false))
equal(ok,true,"selection persists if reload helper is unavailable")
equal(message,"Selection saved. Type /reload to apply it.","reload fallback is explicit")
equal(db.quickLoot,false,"fallback does not partially hot-apply settings")
Suite.Windows.positions=old.windows
Suite.db,WoWForeverSuiteDB,WoWForeverSuiteCharDB=old.db,old.account,old.character
p.store,p.state,p.activeID,p.activePersonal,p.guid,p.reloadPending=old.store,old.state,old.id,old.personal,old.guid,old.pending
UnitGUID,UnitName,GetNormalizedRealmName,ReloadUI=old.unit,old.name,old.realm,old.reload
Suite.Apply,Suite.loadedSavedVariables=old.apply,old.loaded
Suite.Leveling.db,Suite.Training.db,Suite.macroDB=old.leveling,old.training,old.macros
Combat(false);gui:Select(old.page or "overview");gui.frame:SetShown(old.shown)
