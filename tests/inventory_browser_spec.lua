local Suite, equal, Frame, Combat = ...
local browser, dashboard, search, gui = Suite.CharacterBrowser, Suite.CharacterDashboard, Suite.InventorySearch, Suite.GUI
local function CopyFields(value) local copy = {}; for k, v in pairs(value) do copy[k] = v end; return copy end
local function Restore(target, saved) for k in pairs(target) do target[k] = nil end; for k, v in pairs(saved) do target[k] = v end end
local oldBrowser, oldDashboard, oldSearch = CopyFields(browser), CopyFields(dashboard), CopyFields(search)
local oldDB, oldPending, oldPanel, oldPage, oldShown = Suite.db, Suite.pending, gui.characterPanel, gui.page, gui.frame:IsShown()
local keys = { "CreateFrame", "C_Timer", "C_Item", "C_Container", "C_Bank", "GetCurrentRegion", "GetServerTime", "UnitGUID", "date", "GameTooltip", "IsModifiedClick", "HandleModifiedItemClick", "IsShiftKeyDown", "C_EventUtils" }
local globals = {}; for _, key in ipairs(keys) do globals[key] = _G[key] end
local timers, requests, linked, now, created = {}, {}, {}, 1000000, 0
local function Widget(name, parent)
    local widget = Frame(name); widget.parent = parent
    widget.IsForbidden, widget.IsProtected = function() return false end, function() return false end
    widget.SetFocus = function(self) self.focused = true end
    widget.HighlightText = function(self) self.highlighted = true end
    widget.ClearFocus = function(self) self.focused = false end
    widget.SetText = function(self, text)
        local changed = self.text ~= text; self.text = text
        if changed and self.OnTextChanged then self.OnTextChanged(self, false) end
    end
    widget.Hide = function(self) local changed = self.shown; self.shown = false; if changed and self.OnHide then self.OnHide(self) end end
    widget.Show = function(self) self.shown = true end
    widget.SetShown = function(self, value) if value then self:Show() else self:Hide() end end
    widget.registered = {}
    widget.RegisterEvent = function(self, event) self.registered[event] = true end
    widget.UnregisterAllEvents = function(self) self.registered = {} end
    for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetHeight", "SetWidth" }) do
        local original = widget[method]
        widget[method] = function(self, ...) assert(not InCombatLockdown(), "inventory browser geometry must defer combat"); return original(self, ...) end
    end
    return widget
end
CreateFrame = function(_, name, parent) assert(not InCombatLockdown(), "inventory browser construction must defer combat"); created = created + 1; return Widget(name, parent) end
C_Timer = { NewTimer = function(_, callback)
    local timer = { callback = callback, Cancel = function(self) self.cancelled = true end }; timers[#timers + 1] = timer; return timer
end }
local function Flush() local pending = timers; timers = {}; for _, timer in ipairs(pending) do if not timer.cancelled then timer.callback() end end end
local function Pending() local n = 0; for _, timer in ipairs(timers) do if not timer.cancelled then n = n + 1 end end; return n end
local function Forbidden() error("Recorded inventory browsing attempted a live inventory/bank action") end
C_Container, C_Bank = { GetContainerItemInfo = Forbidden, UseContainerItem = Forbidden, PickupContainerItem = Forbidden }, { CanViewBank = Forbidden, FetchPurchasedBankTabIDs = Forbidden }
GetCurrentRegion = function() return 110 end; GetServerTime = function() return now end; UnitGUID = function() return "main" end
C_EventUtils = { IsEventValid = function() return true end }
date = function(_, at) return "Time " .. at end
local names = { [100] = "Copper Ore", [200] = "Linen Cloth", [300] = "Healing Potion", [400] = "Silver Ore" }
C_Item = { GetItemInfo = function(id)
    if names[id] then return names[id], "|cff1eff00|Hitem:" .. id .. ":0|h[" .. names[id] .. "]|h|r", 2, 10, 1, "Trade Goods", "Metal", 20, "", 10000 + id end
end, RequestLoadItemDataByID = function(id) requests[id] = (requests[id] or 0) + 1 end }
GameTooltip = Widget(); GameTooltip.SetOwner = function(self, owner) self.owner = owner; self.lines = {} end
GameTooltip.GetOwner = function(self) return self.owner end
GameTooltip.SetHyperlink = function(self, link) self.link = link; self.lines = {} end
local modified = false
IsModifiedClick = function() return modified end
HandleModifiedItemClick = function(link) linked[#linked + 1] = link end
Suite.db, Suite.pending = Suite.InitializeDB(nil), {}
local chars = Suite.db.inventory.characters
chars.main = { name = "Main", fullName = "Main Oak", realm = "Realm", region = 110, class = "MAGE",
    profile = { level = 30, money = 10000, professions = {} }, bags = { at = now - 60, items = { [100] = 2, [200] = 1 } },
    bank = { at = now - 180000, items = { [100] = 3 } } }
chars.alt = { name = "Alt", fullName = "Alt Pine", realm = "Realm", region = 110, class = "WARRIOR",
    profile = { level = 25, money = 20000, professions = {} }, bags = { at = now - 120, items = { [100] = 7, [300] = 2 } } }
chars.empty = { name = "Empty", realm = "Realm", region = 110, bags = { at = now - 80, items = {} } }
chars.remote = { name = "Remote", realm = "Realm", region = 1, bags = { at = now, items = { [100] = 999 } } }
chars.hidden = { secret = true }
Suite.db.inventory.accountBanks[110] = { at = now - 86400, items = { [100] = 5, [400] = 4 } }
search.index, search.metadata, search.requested, search.region, search.currentGUID = nil, {}, {}, nil, nil
browser.panel, browser.visible, browser.timer, browser.query, browser.page = nil, false, nil, "", 1
dashboard.panel, dashboard.rosterPanel, dashboard.view = nil, nil, "characters"
dashboard.query, dashboard.sort, dashboard.page, dashboard.selected = "", "name", 1, nil
gui.characterPanel = nil
local function Total(rows) local count = 0; for _, row in ipairs(rows) do count = count + (row.bags or 0) + (row.bank or 0) + (row.account or 0) end; return count end
equal(#search:Query(""), 0, "native ownership popup keeps its empty-query behavior")
local rows = search:Query("", { browse = true })
equal(#rows, 6, "standalone browsing includes all recorded item-owner rows")
equal(Total(rows), 24, "known personal and shared contents add up once")
equal(search.coverage.empty.bags.recorded, true, "a captured empty bag remains known empty")
equal(search.coverage.empty.bank.recorded, false, "an unvisited bank remains unknown")
equal(search.coverage.remote, nil, "other-region characters do not enter coverage totals")
equal(#search:Query("metal", { browse = true }), 6, "item-type search reuses native metadata words")
equal(#search:Query("100", { browse = true }), 3, "numeric item search finds owners without combining them")
equal(#search:Query("Copper Ore", { browse = true }), 3, "multiple words find matching items across owners")
equal(#search:Query("Copper missing", { browse = true }), 0, "all search tokens must match")
local hidden = setmetatable({ secret = true }, { __index = function() error("hidden browser data indexed") end })
equal(#search:Query("", hidden), 0, "restricted query options cannot be inspected")
equal(#search:Query(hidden, { browse = true }), 0, "restricted search text cannot enter string matching")
equal(#search:Query("\n", { browse = true }), 0, "control characters are rejected")
equal(browser:Age(nil, false), "Not recorded", "missing capture is distinct from unknown capture time")
equal(browser:Age(nil, true), "Date unavailable", "an undated capture is not labeled fresh")
equal(browser:Age(now + 1), "Date unavailable", "future timestamps do not become negative ages")
local age, stale = browser:Age(now - 86400)
equal(age, "1d ago", "old snapshots have a visible relative age")
equal(stale, true, "old snapshots receive a distinct muted amber state")

gui.frame:Show(); browser:Open()
equal(gui.page, "characters", "inventory browser lives in the existing character hub")
equal(dashboard.view, "inventory", "explicit browse navigation opens the Inventory tab")
equal(browser.search.point[3], 0, "account inventory starts with the search field")
equal(browser.coverage:GetText(), "Bags recorded: 3/3  ·  Banks: 1/3", "coverage names the number of recorded bags and banks")
equal(browser.summary:GetText(), "6 results · 24 items recorded", "inventory shows every recorded owner and location")
equal(browser.panel:GetParent(), dashboard.panel, "inventory and roster share one owned hub")
for _, button in ipairs({ browser.filterButtons.kind, browser.filterButtons.quality, browser.filterButtons.age, browser.clearButton }) do
    equal(button:GetHeight(), 32, "inventory filter buttons have extra vertical room")
    local bottom = -dashboard.panel.point[3] - browser.panel.point[3] - button.point[3] + button:GetHeight()
    equal(bottom < gui.viewportHeight, true, "the entire filter button fits at the top of the settings viewport")
end
equal(dashboard.rosterPanel:IsShown(), false, "inventory tab hides roster input")
equal(browser.panel.registered.ITEM_DATA_LOAD_RESULT, true, "visible inventory listens for item metadata completion")
equal(Suite.db.characterDashboard, false, "browsing does not enable recording")
equal(Suite.db.inventorySearch, true, "native ownership search is built in")
equal(Suite.db.itemInventory, true, "recorded tooltip counts are built in")
equal(Suite.db.offlineBank, true, "bank recording is built in")
do
    browser.query = "Cloth"
    browser:FindMaterial(100)
    equal(browser.query, "100", "shopping lookup searches by exact ID")
    equal(#browser.rows, 3, "all recorded material owners appear")
    equal(browser.restore:IsShown(), true, "material lookups provide a return path")
    browser:FindMaterial(200)
    browser.restore:OnClick()
    equal(browser.query, "Cloth", "repeated lookups preserve original search")
    equal(browser.restore:IsShown(), false, "restore button retires after use")
    browser:ClearSearch()
end
local popupOwner, popupRows = search.owner, search.rows
browser:Tooltip(browser.buttons[1])
equal(GameTooltip.owner, browser.buttons[1], "item tooltip uses the owned browser row")
equal(GameTooltip.link:find("item:", 1, true) ~= nil, true, "normal item hyperlinks remain available")
equal(search.owner, popupOwner, "browser tooltip does not seize a native search owner")
equal(search.rows, popupRows, "browser does not replace a native popup result list")
modified = true; browser.buttons[1].OnClick(); equal(#linked, 1, "modified item clicks delegate the native link behavior")
modified = false
browser.query = "Ore"; browser:Update()
equal(browser:SaveView(), true, "current search and filters can be saved")
equal(#browser:Options().favorites, 1, "saved search is stored once")
browser.query = "Cloth"
browser:LoadView(1)
equal(browser.query, "Ore", "loading a favorite restores its query")
equal(browser.summary:GetText(), "4 results · 21 items recorded", "loading a category searches every location")
local stored = browser:InitializeOptions(Suite.Copy(browser:Options()))
equal(stored.favorites[1].query, "Ore", "favorites survive independent saved-table validation")
equal(#browser:InitializeOptions(hidden).favorites, 0, "restricted saved favorite root resets safely")
equal(#browser:InitializeOptions({ favorites = { { query = "Bad|Text" } } }).favorites, 0, "saved chat markup cannot enter search labels")
for index = 2, 8 do browser.query = "View " .. index; browser:SaveView() end
equal(#browser:Options().favorites, 8, "saved searches have a bounded capacity")
browser.query = "Ninth view"; equal(browser:SaveView(), false, "full saved-search list refuses another entry explicitly")
equal(#browser:Options().favorites, 8, "capacity cannot overwrite an existing favorite")
browser:LoadView(1); browser:SaveView()
equal(#browser:Options().favorites, 7, "explicit removal frees a favorite slot")

browser.query = ""; browser:Update()
local allResults = browser.rows
browser.buttons[1].OnClick()
equal(browser.rows, allResults, "ordinary result clicks leave the account-wide results in place")
chars.empty.bags.items[999] = hidden; search:InventoryChanged(); Flush()
equal(browser.coverage:GetText():find("Some data incomplete", 1, true) ~= nil, true, "invalid item rows are disclosed as partial rather than known complete")

-- Uncached metadata is requested in finite batches and never turns into idle polling.
browser.query = ""
for id = 500, 534 do chars.alt.bags.items[id] = 1 end
search:InventoryChanged(); browser:Update(); Flush(); Flush()
local requested = 0; for id = 500, 534 do requested = requested + (requests[id] or 0) end
equal(requested, 35, "metadata is requested once for each relevant uncached item")
equal(Pending(), 0, "completed finite metadata batches leave no idle worker")
browser:Update(); Flush()
equal(requests[500], 1, "failed or unanswered metadata is not requested repeatedly")
names[500] = "Loaded Herb"; browser:OnEvent("ITEM_DATA_LOAD_RESULT", 500); Flush()
local found = false; for _, row in ipairs(browser.rows) do if row.id == 500 and row.name == "Loaded Herb" then found = true end end
equal(found, true, "native metadata completion refreshes the visible row")
equal(browser.next:IsShown(), true, "larger inventories have explicit paging")
for index = 1, 20 do browser.next.OnClick() end
equal(browser.page, math.ceil(#browser.rows / 8), "inventory paging clamps to its final page")
browser.page = 1; browser.expanded = true; browser:Update()
equal(dashboard.panel.point[3], 0, "inventory starts above the fold")
equal(gui.rows[1]:IsShown(), false, "roster settings do not cover inventory")
equal(gui.contentHeight, math.max(gui.viewportHeight, dashboard.panel:GetHeight()), "inventory scroll ends at the panel footer")
browser.page = 2; browser:Update()
gui:ScrollTo(10000)
local returnOffset = gui.scrollOffset
equal(returnOffset > 0, true, "long inventory can scroll")
browser:FindMaterial(100); browser:FindMaterial(200, "Test material")
equal(browser.favoriteHint:GetText(), "Shopping list · Test material", "material lookup identifies the item by name")
browser:ShowWowheadLink(browser.buttons[1].entry)
equal(gui.scrollOffset, 0, "lookups start at search")
browser:RestoreSearch()
browser.search:OnTextChanged(false)
equal(browser.wowheadFrame:IsShown(), false, "a restored search dismisses the previous material link")
equal(browser.page, 2, "consecutive material lookups preserve page")
equal(gui.scrollOffset, returnOffset, "restore returns to the same rows")
browser.page = 1; browser:Update()
for _, row in ipairs(browser.buttons) do
    local _, x, y = row:GetPoint()
    equal(x == 0 and row:GetWidth() == 780, true, "item row width matches the hub content")
    equal(-y + row:GetHeight() < browser.panel:GetHeight(), true, "item rows remain above the footer notice")
end
gui:ScrollTo(0)
IsShiftKeyDown = function() return false end
browser.buttons[1]:OnMouseWheel(-1)
equal(browser.page, 2, "ordinary wheel over inventory result pages without Shift")
equal(gui.scrollOffset, 0, "result wheel does not also scroll outer settings")
browser.wheelArea:OnMouseWheel(1)
equal(browser.page, 1, "wheel over inventory list background returns a page")
browser.panel.OnMouseWheel(browser.panel, -1)
equal(gui.scrollOffset, 40, "ordinary wheel scrolls the settings viewport so footer controls remain reachable")
IsShiftKeyDown = function() return true end
local scrollOffset = gui.scrollOffset
browser.panel.OnMouseWheel(browser.panel, -1)
equal(browser.page, 2, "Shift-wheel pages through recorded results")
equal(gui.scrollOffset, scrollOffset, "result paging preserves the viewport position")
browser.panel.OnMouseWheel(browser.panel, hidden)
equal(browser.page, 2, "restricted wheel input never enters arithmetic")
IsShiftKeyDown = function() return false end
local oldHeight, oldCreated = browser.panel:GetHeight(), created
browser:Schedule(); Combat(true); browser:OnEvent("PLAYER_REGEN_DISABLED")
equal(Pending(), 0, "combat entry cancels pending metadata work")
browser:Schedule(); browser:Refresh(); browser:SetFilter("age", "stale"); browser:SaveView()
equal(browser.panel:GetHeight(), oldHeight, "combat cannot resize the browser")
equal(created, oldCreated, "combat cannot create browser widgets")
equal(type(Suite.pending.inventoryBrowserView), "function", "combat refresh retains one guarded request")
browser:SetVisible(false)
equal(Suite.pending.inventoryBrowserView, nil, "hiding cancels delayed browser work")
equal(next(browser.panel.registered), nil, "hidden browser leaves no feature event registrations")
Combat(false)
dashboard:SetView("characters")
equal(dashboard.rosterPanel:IsShown(), true, "returning to Characters restores the original roster")
dashboard.search:SetText("Alt"); dashboard.search.OnTextChanged(dashboard.search)
equal(dashboard.bankBrowseButton ~= nil, true, "the character's saved bank action remains available on the roster")
dashboard.viewTabs.inventory.OnClick()
equal(dashboard.view, "inventory", "the Inventory tab remains available beside the roster")
names[220346] = "Legends of the Tidesages"
chars.main.bags.items[220346] = 1
search.index = nil
browser.query = "220346"; browser:Update()
local lookupButton = browser.buttons[1].wowhead
equal(lookupButton:IsShown(), true, "the book has a Wowhead action")
lookupButton:OnClick()
local linkFrame = browser.wowheadFrame
equal(linkFrame.strata, "FULLSCREEN_DIALOG", "the Wowhead dialog draws above the settings window and inventory rows")
equal(linkFrame.title:GetText(), names[220346], "the link dialog names the selected item")
equal(linkFrame.edit:GetText(), "https://www.wowhead.com/forever/item=220346", "item action uses the Forever item page")
equal(linkFrame.edit.focused and linkFrame.edit.highlighted, true, "item link is ready for Ctrl+C")
lookupButton:OnClick()
equal(linkFrame:IsShown(), false, "clicking the same Wowhead action closes the link box")
lookupButton:OnClick()
linkFrame.edit:OnEscapePressed()
equal(linkFrame:IsShown(), false, "Escape dismisses the link box")
equal(linkFrame.edit.focused, false, "closing the link box releases focus")

browser.query = "Copper"; browser:Update()
equal(lookupButton:IsShown(), true, "a reused row offers lookup for another item")
lookupButton:OnClick()
equal(browser.wowheadFrame, linkFrame, "lookups reuse the link dialog")
equal(linkFrame.title:GetText(), "Copper Ore", "a reused row updates the dialog title")
equal(linkFrame.edit:GetText(), "https://www.wowhead.com/forever/item=100", "a reused row opens the new item's URL")
linkFrame.edit:OnEscapePressed()

browser.query = "534"; browser:Update()
equal(lookupButton:IsShown(), true, "an uncached item can be looked up by ID")
lookupButton:OnClick()
equal(linkFrame.title:GetText(), "Item 534", "an uncached item is identified by its ID")
equal(linkFrame.edit:GetText(), "https://www.wowhead.com/forever/item=534", "lookup does not depend on a native item link")
linkFrame.edit:OnEscapePressed()
browser.query = "no matches"; browser:Update()
equal(lookupButton:IsShown(), false, "empty pooled rows hide the lookup action")
lookupButton:OnClick()
browser:ShowWowheadLink({ id = hidden })
equal(linkFrame:IsShown(), false, "empty rows and restricted IDs cannot open the link dialog")

browser.search:SetFocus()
browser.search:SetText("Copper ")
browser.search:OnTextChanged(true)
Flush()
equal(browser.search:GetText(), "Copper ", "pausing after Space preserves the word separator")
equal(browser:View().query, "Copper", "saved searches still trim trailing spaces")
browser.search:SetText(browser.search:GetText() .. "Ore")
browser.search:OnTextChanged(true)
Flush()
equal(browser.search:GetText(), "Copper Ore", "the second word stays separate after refresh")
equal(browser.rows[1].id, 100, "typing across refreshes finds Copper Ore")
browser.categoryName:SetText("")
equal(browser.categoryHint:IsShown(), true, "empty category field explains its purpose")
browser.categoryName:OnEditFocusGained()
equal(browser.categoryHint:IsShown(), false, "category hint clears on focus")
browser.categoryName:SetText("Mining supplies")
browser.categoryName:OnEditFocusLost()
browser:SetFilter("quality", "2")
browser.clearButton:OnClick()
equal(browser:View().filters.quality, "all", "clear filters removes the quality restriction")
equal(browser.search:GetText(), "Copper Ore", "clear filters keeps the active item search")
equal(browser.categoryName:GetText(), "Mining supplies", "clear filters keeps a draft category name")
equal(browser.rows[1].id, 100, "clearing filters restores matches for the query")
browser.categoryName:SetText("")
browser:SetFilter("quality", "2")
local savedCount = #browser:Options().favorites
browser.search:SetText("Copper")
browser.search:OnTextChanged(true)
local pendingSearch = browser.timer
browser.page = 2
browser.search:SetFocus()
equal(browser.searchClear:GetParent(), browser.search, "the clear button belongs to the search field")
browser.searchClear:OnClick()
equal(browser.query, "", "the clear button resets the query")
equal(browser.search:GetText(), "", "the clear button empties the edit box")
equal(browser.placeholder:IsShown(), true, "the empty field shows its placeholder")
equal(browser.search.focused, false, "clearing the search releases focus")
equal(browser.page, 1, "clearing the search shows the first page")
equal(browser.filters.quality, "2", "clearing the search keeps active filters")
equal(#browser:Options().favorites, savedCount, "clearing the search keeps saved searches")
equal(pendingSearch.cancelled, true, "clearing the search cancels the previous query's refresh")

GetCurrentRegion = function() return hidden end; search.index = nil; browser:Update()
equal(browser.coverage:GetText(), "Character region unavailable.", "restricted region cannot retain another scope's coverage")
equal(#browser.rows, 0, "unknown region suppresses all saved item rows")
GetCurrentRegion = function() error("region unavailable") end; browser:Update()
equal(#browser.rows, 0, "rejected region API leaves no guessed matches or exception")
browser:SetVisible(false)
for _, key in ipairs(keys) do _G[key] = globals[key] end
Restore(browser, oldBrowser); Restore(dashboard, oldDashboard); Restore(search, oldSearch)
Suite.db, Suite.pending, gui.characterPanel = oldDB, oldPending, oldPanel
Combat(false); gui:Select(oldPage or "overview"); gui.frame:SetShown(oldShown)
