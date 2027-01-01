local Suite, equal, Frame, SetCombat = ...
local gui, catalog = Suite.GUI, Suite.SettingsCatalog
local exactEqual = equal
equal = function(actual, expected, label)
    if type(actual) == "number" and type(expected) == "number" then
        exactEqual(math.abs(actual - expected) < 0.00001, true, label)
    else exactEqual(actual, expected, label) end
end
local function ThumbFraction(bar)
    return bar.travel > 0 and bar.thumbTop / bar.travel or 0
end
local function DragTo(bar, fraction)
    local oldCursor = GetCursorPosition
    local y = 1000
    GetCursorPosition = function() return 0, y end
    local scroll = bar:GetParent()
    bar.thumb.OnMouseDown(bar.thumb, "LeftButton")
    local target = fraction * scroll.suiteMaximum
    y = y - (target - scroll.suiteOffset) / scroll.suiteMaximum * bar.travel * bar:GetEffectiveScale()
    bar.OnUpdate()
    bar.thumb.OnMouseUp(bar.thumb, "LeftButton")
    GetCursorPosition = oldCursor
end
local oldDB, oldApply, oldPage, oldShown, oldPending = Suite.db, Suite.Apply, gui.page, gui.frame:IsShown(), Suite.pending
local originalSeen = Suite.db.setupGuide.seen
local changes = 0
Suite.Apply = function() changes = changes + 1 end
Suite.pending = {}
gui.frame:Show()
local function Serialize(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys = {}; for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}; for _, key in ipairs(keys) do parts[#parts + 1] = tostring(key) .. "=" .. Serialize(value[key]) end
    return "{" .. table.concat(parts, ";") .. "}"
end
Suite.db.newsSeenVersion = ""
gui:Select("overview")
local newsTab = gui.groupTabs.whatsnew
equal(newsTab.point[3], gui.groupTabs.tools.point[3] - 42, "news sits directly below Tools")
equal(newsTab.badge:IsShown(), true, "new accounts see the news cue")
newsTab.OnClick()
equal(gui.page, "whatsnew", "news opens directly")
equal(Suite.db.newsSeenVersion, gui.newsVersion, "opening news records the displayed release")
equal(newsTab.badge:IsShown(), false, "news stops drawing attention once viewed")
gui:Select("overview")
equal(newsTab.badge:IsShown(), false, "returning to Home leaves read news quiet")
local pulse = newsTab.badge.pulse
newsTab.badge.pulse = { IsPlaying = function(self) return self.playing end,
    Play = function(self) self.playing = true end, Stop = function(self) self.playing = false end }
Suite.db.newsSeenVersion = "previous"
gui:Select("overview")
equal(newsTab.badge.pulse.playing, true, "a new version starts the badge animation")
equal(newsTab.badge:IsShown(), true, "version changes bring the cue back")
newsTab.OnClick()
equal(newsTab.badge.pulse.playing, false, "viewing this version stops the animation")
newsTab.badge.pulse = pulse
equal(Suite.InitializeDB({ newsSeenVersion = gui.newsVersion }).newsSeenVersion, gui.newsVersion, "news receipt survives reload")
equal(Suite.Profiles.excluded.newsSeenVersion, true, "switching profiles cannot reset read news")
local baseline = Serialize(Suite.db)
equal(gui.sidebar.point[1], "BOTTOMLEFT", "the sidebar fills down to the inner edge of the window")
equal(gui.sidebar.point[2] >= gui.frame.suiteFlatBorder[3]:GetWidth(), true, "the sidebar leaves room for the left border")
equal(gui.sidebar.point[3] >= gui.frame.suiteFlatBorder[2]:GetHeight(), true, "the sidebar leaves room for the bottom border")
equal(#catalog.groups, 9, "fixed sections include a direct news route")
local leafCount, seen = 0, {}
for _, group in ipairs(catalog.groups) do
    equal(gui.groupTabs[group.key] ~= nil, true, "each category has a visible sidebar destination")
    for _, leaf in ipairs(group.pages) do
        equal(seen[leaf[1]], nil, "each settings page belongs to exactly one category")
        seen[leaf[1]] = true; leafCount = leafCount + 1
        gui:Select(leaf[1])
        equal(gui.page, leaf[1], "all existing leaf pages remain accessible")
        if leaf[1] == "setup" then
            equal(gui.setupPanel.point[3] + gui.setupSteps[1].point[3], gui.scrollFrame.point[3], "guide starts below both description lines")
        end
        equal(gui.group, group.key, "direct page navigation also selects the correct category")
        if #group.pages > 1 then
            for _, other in ipairs(group.pages) do equal(gui.tabs[other[1]]:IsShown(), false, "leaf navigation lives in the category directory") end
        end
        equal(gui.scrollFrame:GetParent(), gui.body, "the viewport sits inside the content area")
        equal(gui.content:GetParent(), gui.scrollFrame, "setting controls belong to the clipped scroll child")
        equal(gui.contentHeight >= gui.viewportHeight, true, "short pages fill the viewport without a negative scroll range")
        for _, child in ipairs({gui.content:GetChildren()}) do
            local point = child.point
            if child:IsShown() and point and point[1] == "TOPLEFT" and type(point[2]) == "number" then
                equal(point[2] >= 0 and point[2] + child:GetWidth() <= gui.content:GetWidth(), true,
                    leaf[1] .. " keeps its rows and panels inside the content width")
                equal(point[3] <= 0 and -point[3] + child:GetHeight() <= gui.contentHeight, true,
                    leaf[1] .. " includes the full rows and panels in its scroll extent")
            end
        end
        for _, row in ipairs(gui.rows) do
            if row:IsShown() then
                local help = row.help.point
                equal(-help[3] + row.help:GetHeight() <= row:GetHeight(), true, leaf[1] .. " fits its wrapped help")
                local control = row.switch:IsShown() and row.switch or row.value:IsShown() and row.value
                if control then
                    equal(help[2] + row.help:GetWidth() < row:GetWidth() + control.point[2] - control:GetWidth(), true,
                        leaf[1] .. " keeps row help clear of the action or switch")
                end
            end
        end
        local range = gui.scrollFrame.suiteMaximum
        for _, fraction in ipairs({ 0, 0.5, 1 }) do
            gui:ScrollTo(range * fraction)
            equal(gui.scrollFrame.verticalScroll, range * fraction, leaf[1] .. " scroll reaches the requested content position")
            equal(ThumbFraction(gui.scrollFrame.suiteScrollBar), range > 0 and fraction or 0,
                leaf[1] .. " thumb tracks top, middle and bottom across every settings page")
        end
    end
end
equal(leafCount, 33, "existing destinations plus Support remain present")
equal(gui.scrollFrame.suiteScrollBar ~= nil, true, "the owned viewport uses a Suite scrollbar")
equal(catalog.pageGroup.training.key, "tools", "Training Planner is discoverable under Tools")
equal(catalog.labels.training, "Training Planner", "planner has an explicit sidebar label")
for _, key in ipairs({ "trainingOpen", "trainingPlanner", "trainingAuto", "trainingLevelUp", "trainingSpellbook" }) do
    local found
    for _, entry in ipairs(catalog.entries) do if entry.key == key then found = entry; break end end
    equal(found and found.page, "training", "every planner action and preference is searchable on its dedicated page")
end
equal(catalog:Search("spellbook")[1].key, "trainingSpellbook", "spellbook search finds automatic planner opening")
gui:Select("training")
equal(gui.rows[1].label.text, "Open Training Planner", "manual opening leads the planner page")
local plannerOpen, plannerOpens = Suite.Training.Open, 0
Suite.Training.Open = function() plannerOpens = plannerOpens + 1 end
gui.rows[1].OnClick()
equal(plannerOpens, 1, "the visible GUI action opens the planner without a slash command")
Suite.Training.Open = plannerOpen
gui:Select("overview")
-- GetText alone cannot detect a label whose fixed-width box has no height.
local function CheckHomeLabel(label, maximum, name)
    equal(type(label.text) == "string" and #label.text > 0, true, name .. " has text")
    equal(label:GetHeight() >= label.fontSize + 3 and label:GetHeight() <= maximum, true,
        name .. " reserves a full line within its layout")
end
CheckHomeLabel(gui.heading, 34, "Home title")
CheckHomeLabel(gui.profileSubtitle, 28, "profile subtitle")
equal(gui.branding:GetWidth(), gui.frame:GetWidth() - 4, "banner clears the side borders")
equal(gui.branding:GetHeight(), gui.closeButton:GetParent():GetHeight() - 4, "banner stays inside the drag header")
for i = 1, 6 do CheckHomeLabel(gui.homeCards[i].label, 27, "Home card " .. i) end
for i = 1, 4 do CheckHomeLabel(gui.homeToolButtons[i].label, 34, "Home shortcut " .. i) end
equal(changes, 0, "browsing every settings page applies no feature change")
-- Entering/leaving the guide keeps its established seen marker; all other saved choices are preserved.
Suite.db.setupGuide.seen = originalSeen
equal(Serialize(Suite.db), baseline, "regrouping and visiting pages preserves the existing preference values")
gui:Select("worldmap"); gui.groupTabs.inventory.OnClick(); gui.groupTabs.layout.OnClick()
equal(gui.page, "browse_layout", "a section always opens its directory rather than an unpredictable last page")
SlashCmdList.WOWFOREVERSUITE("bags")
equal(gui.page, "bags", "the bags shortcut now opens the related bag and inventory controls")
equal(#catalog.pages.windows.rows, 2, "window movement and reset are separated from inventory")
equal(gui.rows[1].label.text, "Sort bags on opening", "bag behavior leads the new bag page")
gui:Select("bags", "inventory")
equal(gui.rows[2].label.text, "Open bank view", "saved bank stays reachable without its old toggle")
equal(gui.rows[3].label.text, "Bank keybind", "saved bank retains its shortcut")
gui:Select("bags", "tools")
equal(gui.rows[4].label.text, "Low bag space alert", "bag space alert has its own switch on the bag page")
equal(gui.rows[5].label.text, "Clear trash blacklist", "bag-space blacklist can be reset from settings")
equal(catalog:Search("discard white")[1].key, "bagSpaceAlert", "settings search finds gray/white discard suggestions")
equal(catalog:Search("clear trash blacklist")[1].key, "bagSpaceReset", "settings search finds the blacklist reset action")
for index, row in ipairs(catalog.pages.bags.rows) do
    if gui.rows[index]:IsShown() then
    equal(gui.rowOffsets[index] + gui.rows[index].height <= gui.contentHeight - 36, true,
        "every bag row is accounted for in the scroll range")
    equal(gui.rows[index].help.height + 29 <= gui.rows[index].height - 5, true,
        "measured helper text fits its row without overlapping the next setting")
    end
end
gui:Select("buffs", "reminders")
Suite.BuffSettings.appearanceOpen=true;Suite.BuffSettings.advancedOpen=true;Suite.BuffSettings:Refresh()
equal(gui.contentHeight > gui.viewportHeight, true, "long buff pages scroll instead of escaping the panel")
gui:ScrollTo(100000)
local maximum = gui.contentHeight - gui.viewportHeight
equal(gui.scrollOffset, maximum, "scrolling clamps to the last reachable setting")
equal(gui.content.verticalScroll, nil, "scroll is applied to the viewport rather than moving row anchors")
equal(gui.scrollFrame.verticalScroll, maximum, "the native scroll widget receives the clamped position")
local bar = gui.scrollFrame.suiteScrollBar
equal(ThumbFraction(bar), 1, "bottom scroll places the native vertical thumb at its bottom endpoint")
equal(bar:IsShown(), true, "overflow pages show the custom scrollbar")
equal(bar.thumb.height > 24, true, "the thumb represents the visible portion rather than a fixed tiny knob")
DragTo(bar, 0)
equal(gui.scrollOffset, 0, "dragging the native vertical slider to its top returns to the first control")
DragTo(bar, 0.5)
equal(gui.scrollOffset, maximum / 2, "the slider and content share one continuous range")
equal(gui.scrollFrame.verticalScroll, maximum / 2, "thumb dragging moves actual viewport content")
bar.OnMouseWheel(bar, -1)
equal(gui.scrollOffset, math.min(maximum, maximum / 2 + 40), "wheel over the scrollbar uses the existing scroll step")
gui:ScrollTo(maximum)
for _, invalid in ipairs({ { secret = true }, math.huge, 0 / 0 }) do
    bar.OnMouseWheel(bar, invalid)
    equal(gui.scrollOffset, maximum, "restricted or invalid wheel values do not move content")
end
gui.scrollFrame.OnScrollRangeChanged(gui.scrollFrame, 0, maximum / 2)
equal(gui.scrollOffset, maximum / 2, "native range changes clamp an obsolete lower offset")
equal(ThumbFraction(bar), 1, "the thumb reaches the bottom of the actual new range")
gui.scrollFrame.OnScrollRangeChanged(gui.scrollFrame, 0, { secret = true })
equal(gui.scrollOffset, maximum / 2, "unreadable native range changes preserve the known position")
gui:Select("buffs"); gui:ScrollTo(maximum)
equal(Suite.BuffSettings.panel:GetHeight() + gui.controlsOffset - maximum <= gui.viewportHeight, true,
    "the last buff control can be brought fully above the fixed footer")
for _, invalid in ipairs({ { secret = true }, math.huge, 0 / 0 }) do
    gui:ScrollTo(invalid); equal(gui.scrollOffset, maximum, "unreadable scroll inputs leave the layout intact")
end
gui:Select("buffs"); equal(gui.scrollOffset, maximum, "toggling a setting on the same page preserves scroll")
gui:Select("bags"); equal(gui.scrollOffset >= 0, true, "returning to a page restores a clamped presentation offset")
gui:Select("windows")
equal(bar:IsShown(), false, "short pages hide the scrollbar entirely")
equal(ThumbFraction(bar), 0, "short pages reset the thumb to the top without recursive scroll callbacks")
gui:Select("bags")

local function Find(key)
    for _, entry in ipairs(catalog.entries) do if entry.key == key then return entry end end
end
for key in pairs(Suite.alwaysEnabled) do equal(Find(key), nil, "removed setting stays out of search: " .. key) end
equal(#catalog:Search("  METER TEXT SIZE  "), 1, "search handles case and surrounding spaces for advanced controls")
equal(catalog:Search("meter text size")[1].key, "meter_fontSize", "meter font controls are included in the index")
local percentMatches = {}
for _, entry in ipairs(catalog:Search("%")) do percentMatches[entry.key] = true end
equal(percentMatches.targetThreat, true, "literal percent search still finds threat percentage help")
equal(percentMatches.progressBarSegments, true, "literal percent search also finds the new line-spacing choices")
equal(#catalog:Search({ secret = true }), 0, "restricted text cannot become search terms")
equal(#catalog:Search("\n"), 0, "control characters do not reach matching or labels")
equal(#catalog:Search(string.rep("a", 101)), 0, "search length is bounded")
local counts = {}; for _, entry in ipairs(catalog.entries) do counts[entry.key] = (counts[entry.key] or 0) + 1 end
equal(counts.itemTooltipLevels, 1, "duplicated overview/tooltip switches produce one search result")

for _, key in ipairs({ "keybindFont", "keybindSize", "progressBarWidth", "progressBarHeight", "mapRevealOpacity",
    "chatFontSize", "chatOpacity", "macroCreate", "meter_lock", "meter_gap", "setupGuide" }) do
    equal(Find(key) ~= nil, true, "specialized appearance and workflow controls are searchable")
end
local function Query(text)
    gui.searchBox:SetText(text); gui.searchBox.OnTextChanged(gui.searchBox)
end
do
    local box = gui.searchBox
    box:OnEditFocusGained()
    equal(box.placeholder:IsShown(), false, "empty search keeps the caret clear")
    Query("restock")
    Query("")
    equal(box.placeholder:IsShown(), false, "keyboard clearing keeps the focused hint hidden")
    equal(gui.searchPopup:IsShown(), false, "keyboard clearing dismisses results")
    local getText = box.GetText
    box.GetText = function() return nil end
    box:OnEditFocusLost()
    equal(box.placeholder:IsShown(), true, "nil text restores the hint on blur")
    box.GetText = getText
    Query(" ")
    equal(box.placeholder:IsShown(), false, "whitespace does not overlap a hint")
    Query("")
end
baseline = Serialize(Suite.db)
Query("meter")
equal(gui.searchPopup:IsShown(), true, "typing opens a settings search dropdown")
equal(#gui.searchResults > 6, true, "broad queries can expose more than one page of results")
gui.searchNext.OnClick(); equal(gui.searchPage, 2, "pagination reaches results beyond the first six")
gui.searchPopup.OnMouseWheel(gui.searchPopup, 1); equal(gui.searchPage, 1, "wheel pages search results")
gui.searchRows[1]:OnMouseWheel(-1)
equal(gui.searchPage, 2, "wheel over settings search row advances results")
gui.searchRows[1]:OnMouseWheel(1)
equal(gui.searchPage, 1, "wheel over settings search row returns results")
equal(changes, 0, "typing and paging do not apply feature settings")
Query("open bank view")
equal(gui.searchRows[1].entry.key, "bankView", "search still finds the saved bank action")
gui.searchRows[1].OnClick()
equal(gui.page, "bags", "a result takes the user to its settings page")
equal(gui.searchPopup:IsShown(), false, "result navigation clears the dropdown")
equal(gui.searchBox:GetText(), "", "result navigation clears the query")
equal(gui.settingHighlight:GetParent(), gui.rows[2], "the selected setting is highlighted without clicking its switch")
equal(Serialize(Suite.db), baseline, "result navigation does not change any preferences")
equal(changes, 0, "highlighting a toggle never invokes its callback")
gui:RevealSetting(Find("meter_lock"))
equal(gui.page, "meters", "an advanced result opens the corresponding custom page")
equal(gui.settingHighlight:GetParent(), gui.meterButtons.lock, "an advanced result highlights its actual control")
equal(gui.scrollOffset > 0, true, "lower controls scroll into view when revealed")
gui:RevealSetting(Find("macroCreate"))
equal(gui.settingHighlight:GetParent(), gui.macroSave, "macro creation remains searchable")
equal(gui.controlsOffset + 357 + gui.macroSave:GetHeight() - gui.scrollOffset <= gui.viewportHeight, true, "the macro save control clears the fixed footer after a search jump")
equal(changes, 0, "searching an action or macro preference never executes it")
Query("not a real setting")
equal(gui.searchEmpty:IsShown(), true, "no-match searches explain the empty result")
Query("font"); gui.searchBox.OnEscapePressed()
equal(gui.searchPopup:IsShown(), false, "Escape clears results and query")
equal(gui.frame:IsShown(), true, "search Escape leaves the settings panel available")
Query("font")
gui.searchBox.IsMouseOver = function() return false end
gui.searchPopup.IsMouseOver = function() return true end
gui.frame.OnEvent(gui.frame, "GLOBAL_MOUSE_DOWN")
equal(gui.searchPopup:IsShown(), true, "clicks inside the dropdown keep results usable")
gui.searchPopup.IsMouseOver = function() return { secret = true } end
gui.frame.OnEvent(gui.frame, "GLOBAL_MOUSE_DOWN")
equal(gui.searchPopup:IsShown(), false, "unknown hit testing safely dismisses results")
Query("font"); gui.frame.OnHide()
equal(gui.searchBox:GetText(), "", "closing settings clears search state")
equal(gui.settingHighlight:IsShown(), false, "closing settings removes the highlight")
gui.frame:Show()
SetCombat(true); gui:RevealSetting(Find("bankView"))
equal(type(Suite.pending.settingsReveal), "function", "highlight anchors defer through combat")
equal(gui.settingHighlight:IsShown(), false, "combat does not change highlight parenting or geometry")
gui:Select("windows"); equal(Suite.pending.settingsReveal, nil, "navigation cancels a pending search reveal")
SetCombat(false)
-- Collapse is presentation only; search must still reach ordinary and detailed controls.
local oldCollapsed = gui.collapsedSections
gui.collapsedSections = {}
baseline = Serialize(Suite.db)
gui:Select("minimap")
local expandedHeight, mapOffset = gui.contentHeight, gui.rowOffsets[3]
gui.sections[1].OnClick()
equal(gui.rows[1]:IsShown(), false, "collapsing Launcher hides its first setting")
equal(gui.rows[2]:IsShown(), false, "collapsing Launcher hides all settings before the next heading")
equal(gui.rows[3]:IsShown(), true, "collapsing one section leaves the next section available")
equal(gui.rowOffsets[3] < mapOffset, true, "later settings move up when a section closes")
equal(gui.contentHeight < expandedHeight, true, "hidden settings no longer enlarge the scroll range")
gui.sections[2].OnClick()
gui.sections[1].OnClick()
equal(gui.rows[1]:IsShown(), true, "a closed section can reopen from its heading")
equal(gui.rows[3]:IsShown(), false, "reopening Launcher preserves the independent Map collapse")
gui:Select("windows"); gui.sections[1].OnClick(); gui:Select("minimap")
equal(gui.rows[1]:IsShown(), true, "reused headers keep collapse choices scoped to their page")
equal(gui.rows[3]:IsShown(), false, "page navigation remembers a collapsed section")
gui.frame:Hide(); gui.frame:Show(); gui:Select("minimap")
equal(gui.rows[3]:IsShown(), false, "closing and reopening settings preserves session collapse choices")
gui:ScrollTo(100000); gui.sections[3].OnClick()
equal(gui.rows[8]:IsShown(), false, "collapsing the final section hides its last control")
equal(gui.scrollOffset, 0, "a shortened page clamps an obsolete lower scroll position")
gui:RevealSetting(Find("showFPS"))
equal(gui.rows[5]:IsShown(), true, "search expands a hidden setting's section")
equal(gui.settingHighlight:GetParent(), gui.rows[5], "search highlights the newly visible actual setting")
equal(gui.rows[3]:IsShown(), false, "search leaves unrelated sections collapsed")
gui:Select("meters")
local meterHeight = gui.contentHeight
gui.sections[1].OnClick()
equal(gui.meterPanel:IsShown(), false, "collapsing a section also hides its detailed appearance panel")
equal(gui.contentHeight < meterHeight, true, "hidden detailed controls do not retain empty scroll space")
gui:RevealSetting(Find("meter_lock"))
equal(gui.meterPanel:IsShown(), true, "search expands the section containing detailed meter controls")
equal(gui.settingHighlight:GetParent(), gui.meterButtons.lock, "a revealed detailed control keeps its search outline")
SetCombat(true); gui:RevealSetting(Find("showFPS")); gui:Select("windows")
equal(Suite.pending.settingsReveal, nil, "collapsing cancels a deferred outline for the now-hidden setting")
SetCombat(false)
equal(changes, 0, "section toggles and automatic search expansion apply no module change")
equal(Serialize(Suite.db), baseline, "section visibility never changes saved feature preferences")
gui.collapsedSections = oldCollapsed
-- Search never applies a setup draft; selecting another destination keeps normal discard behavior.
gui:Select("setup"); Suite.Setup:Stage("quickLoot", not Suite.db.quickLoot)
local draft, currentLoot = Suite.Setup.draft, Suite.db.quickLoot
Query("keybind font"); equal(Suite.Setup.draft, draft, "typing leaves setup choices staged")
gui:RevealSetting(Find("keybindFont"))
equal(Suite.Setup.draft, nil, "search navigation discards the setup draft like ordinary navigation")
equal(Suite.db.quickLoot, currentLoot, "search navigation never applies staged automation")
gui:Select("bags")
if WFS_GUI_PREVIEW then
    gui.collapsedSections = {}
    local function Preview(page, variant)
        gui:Select(page)
        local group = catalog.pageGroup[page]
        local model = { page = page, variant = variant, version = Suite.version, width = gui.frame.width, height = gui.frame.height,
            heading = gui.heading.text, description = gui.description.text, note = gui.note.text,
            group = group.key, headingY = -gui.heading.point[3], viewportHeight = gui.viewportHeight,
            viewportTop = 0, contentHeight = gui.contentHeight, groups = {}, tabs = {}, sections = {}, rows = {} }
        model.viewportTop = #group.pages > 1 and 130 or 88
        for _, category in ipairs(catalog.groups) do
            local button = gui.groupTabs[category.key]
            model.groups[#model.groups + 1] = { key = category.key, label = category.label, y = -button.point[3], height = button.height }
        end
        if #group.pages > 1 then
            for _, leaf in ipairs(group.pages) do
                local button = gui.tabs[leaf[1]]
                model.tabs[#model.tabs + 1] = { label = leaf[2], active = leaf[1] == page, x = button.point[2], width = button.width }
            end
        end
        for _, header in ipairs(gui.sections) do
            if header:IsShown() then model.sections[#model.sections + 1] = {
                label = header.label.text, indicator = header.indicator.text, y = -header.point[3] } end
        end
        for index, data in ipairs(catalog.pages[page].rows) do
            local row = gui.rows[index]
            if row:IsShown() then
                model.rows[#model.rows + 1] = { label = row.label.text, help = row.help.text, height = row.height,
                    y = gui.rowOffsets[index], toggle = data.key ~= nil, on = data.key and Suite.db[data.key] == true or false,
                    value = row.value.text or ">" }
            end
        end
        WFS_GUI_PREVIEW(model)
    end
    for _, page in ipairs({ "windows", "bags", "buffs", "minimap" }) do Preview(page) end
    gui:SetSectionCollapsed("minimap", 1, true); gui:SetSectionCollapsed("minimap", 4, true)
    Preview("minimap", "collapsed")
    gui.collapsedSections = oldCollapsed
end
gui:ClearSearch(); gui:ClearSettingHighlight()
gui:Select("buffs")
local dragBar, cursorBefore = gui.scrollFrame.suiteScrollBar, GetCursorPosition
GetCursorPosition = function() return 0, 1000 end
dragBar.thumb.OnMouseDown(dragBar.thumb, "LeftButton")
equal(dragBar.drag ~= nil, true, "long settings page starts a real thumb gesture")
gui:Select("actionbars")
equal(dragBar.drag, nil, "navigation cancels pointer tracking before relayout")
equal(dragBar.OnUpdate, nil, "page changes leave no gesture worker")
gui:Select("buffs")
dragBar.thumb.OnMouseDown(dragBar.thumb, "LeftButton")
gui.frame.OnHide()
equal(dragBar.OnUpdate, nil, "closing the GUI cancels all scrollbar gestures")
GetCursorPosition = cursorBefore
-- Choice menus show every option and reject callbacks from a stale UI context.
local ChooseMenu=assert(loadfile("tests/menu_helper.lua"))(Suite)
gui:OpenPage("professions")
local recipeRow = gui.rows[6]
equal(recipeRow.label.text, "Select current leveling recipe", "professions layout tests the recipe selection row")
equal(recipeRow.help.width + recipeRow.help.point[2] < recipeRow.width - 14 - recipeRow.switch.width, true,
    "recipe help wraps before the toggle column")
local measureHelp = recipeRow.help.GetStringHeight
recipeRow.help.GetStringHeight = function(self)
    return self.height == 0 and 52 or self.height
end
recipeRow.help:SetHeight(13)
gui:Select("professions")
equal(recipeRow.help.height, 52, "a recycled settings row can grow to show all wrapped help")
equal(recipeRow.height >= -recipeRow.help.point[3] + recipeRow.help.height, true, "help fits within the setting row")
recipeRow.help.GetStringHeight = measureHelp
local selected,selectedCount=nil,0
local options={{value="alt",label="Alt"},{value="ctrl",label="Ctrl"},{value="shift",label="Shift"}}
local callbacks=ChooseMenu(function()
    gui:Choose(gui.frame,options,"alt",function(value) selected=value;selectedCount=selectedCount+1 end)
end,"Shift")
equal(selected,"shift","choice menu can select a nonadjacent option directly")
equal(callbacks.Alt~=nil and callbacks.Ctrl~=nil,true,"choice menu presents the other allowed values together")
SetCombat(true);callbacks.Ctrl();SetCombat(false)
equal(selectedCount,1,"menu callbacks do not apply choices in combat")
gui:Select("vendor");callbacks.Alt()
equal(selectedCount,1,"menu callbacks cannot modify another page after navigation")
gui:Select("professions");callbacks.Alt()
equal(selectedCount,1,"returning to the original page does not revive stale menu callbacks")
callbacks=ChooseMenu(function()
    gui:Choose(gui.frame,options,"shift",function(value) selected=value;selectedCount=selectedCount+1 end)
end,"Ctrl")
gui.frame:Hide();callbacks.Shift()
equal(selected,"ctrl","closing settings retires menu actions")
gui.frame:Show()

do
    local original = Suite.db.homeFavorites
    equal(#Suite.InitializeDB(nil).homeFavorites, 0, "fresh accounts start without favorites")
    equal(Suite.InitializeDB({ homeFavorites = { "bags" } }).homeFavorites[1], "bags", "reload retains saved pins")
    equal(#Suite.InitializeDB({ homeFavorites = false }).homeFavorites, 0, "invalid saved type is repaired")
    Suite.db.homeFavorites = {}
    gui:Select("overview")
    equal(gui.homeReview:IsShown(), true, "Home offers a direct feature review")
    equal(gui.shortcutRows[1].hint:IsShown(), true, "new accounts see how to pin pages")
    for _, route in ipairs({ "bags", "vendor", "items", "chat" }) do
        gui:Select(route)
        gui.favoriteButton.OnClick()
        equal(gui.favoriteButton.selected, true, "pinning updates the current page")
    end
    equal(Suite.Profiles:Settings(Suite.db).homeFavorites, nil, "profile changes exclude Home favorites")
    gui:Select("overview")
    equal(gui.shortcutRows[2][1].route, "chat", "recent pages put the last page first")
    equal(gui.shortcutRows[1][1].route, "chat", "most recent pin is first")
    gui.nextFavorites.OnClick()
    equal(gui.shortcutRows[1][1].route, "bags", "older pins remain accessible")
    gui.shortcutRows[1][1].OnClick()
    equal(gui.page, "bags", "pinned pages navigate directly")
    gui.favoriteButton.OnClick()
    gui:Select("overview")
    equal(gui.nextFavorites:IsShown(), false, "removing a pin hides unnecessary pagination")
    gui:Select("browse_tools")
    equal(gui.shortcuts:IsShown(), false, "directories do not inherit Home controls")
    Suite.db.homeFavorites = { "shopping", "invalid", "inventory", "inventory" }
    gui:Select("overview")
    equal(gui.shortcutRows[1][1].route, "inventory", "unavailable shortcuts are skipped")
    equal(gui.shortcutRows[1][2]:IsShown(), false, "duplicates do not consume slots")
    gui.shortcutRows[1][1].OnClick()
    equal(Suite.CharacterDashboard.view, "inventory", "shortcut opens the exact inventory view")
    gui:ToggleNavigationPreview()
    equal(gui.shortcutRows[1][1].route, "shopping", "preview favorites survive layout switches")
    gui:ToggleNavigationPreview()
    Suite.db.homeFavorites = original
    gui:Select("overview")
end

do
    local oldSpacing, oldScale = Suite.db.settingsDensity, Suite.db.settingsScale
    gui:Select("appearance")
    local normalHeight = gui.rows[1]:GetHeight()
    ChooseMenu(function() gui:Action("settingsDensity", gui.rows[3]) end, "Compact")
    equal(gui.rows[1]:GetHeight() < normalHeight, true, "compact rows reduce padding")
    equal(gui.rows[1].help:GetHeight() + math.abs(gui.rows[1].help.point[3]) <= gui.rows[1]:GetHeight(), true, "compact help fits")
    ChooseMenu(function() gui:Action("settingsScale", gui.rows[2]) end, "90%")
    equal(gui.frame:GetScale() <= 0.9, true, "preferred scale respects fit limit")
    equal(Suite.Profiles:Settings(Suite.db).settingsScale, nil, "screen preference is outside profiles")
    Suite.db.settingsDensity, Suite.db.settingsScale = oldSpacing, oldScale
    gui:FitToScreen()
    local oldSquare, menus, apply = Suite.db.squareMinimap, Suite.Menus, Suite.Apply
    local reset, calls = nil, 0
    Suite.Menus = { CreateContextMenu = function(_, make)
        make(nil, { CreateTitle = function() end, CreateButton = function(_, title, callback)
            if title == "Apply listed defaults" then reset = callback end
        end })
    end }
    Suite.Apply = function() calls = calls + 1 end
    Suite.db.squareMinimap = not Suite.defaults.squareMinimap
    gui:Select("minimap")
    gui.sections[2].reset:OnClick()
    equal(type(reset), "function", "default changes are previewed first")
    equal(calls, 0, "reviewing defaults does not apply them")
    gui:Select("combat"); reset()
    equal(calls, 0, "stale resets cannot affect another page")
    gui:Select("minimap"); gui.sections[2].reset:OnClick(); reset()
    equal(calls, 1, "confirmation batches the reviewed switches")
    equal(Suite.db.squareMinimap, Suite.defaults.squareMinimap, "review restores the selected section")
    Suite.db.squareMinimap, Suite.Menus, Suite.Apply = oldSquare, menus, apply
    local oldFPS, oldStats = Suite.db.showFPS, Suite.db.minimapStats
    Suite.db.showFPS, Suite.db.minimapStats = true, false
    gui:Select("minimap")
    local row
    for index, data in ipairs(catalog.pages.minimap.rows) do if data.key == "showFPS" then row = gui.rows[index] end end
    equal(row.state.text, "Saved On", "dependency is visible next to the switch")
    equal(row.help.text:find("Requires", 1, true) ~= nil, true, "dependency names the missing feature")
    Suite.db.showFPS, Suite.db.minimapStats = oldFPS, oldStats
    gui:Select("appearance")
    gui:Action("hudLayout")
    local layout = gui.hudLayout
    equal(gui.worldPreview, layout, "HUD toolbar owns the settings return path")
    equal(layout.guides:IsShown(), true, "guides start visible")
    equal(gui:SnapHUD(507, 398, 1000, 800), 507, "center snapping starts off")
    layout.snapButton:OnClick()
    local x, y = gui:SnapHUD(507, 390, 1000, 800)
    equal(x, 500, "nearby horizontal coordinate aligns")
    equal(y, 390, "off-axis coordinate stays put")
    layout.lines:OnClick()
    equal(gui:SnapHUD(507, 398, 1000, 800), 507, "hidden guides cannot attract previews")
    equal(layout.guides:IsShown(), false, "guides can be hidden without leaving")
    layout.entries[2].button:OnClick()
    equal(Suite.Camping.preview:IsShown(), true, "camping can be positioned from Appearance")
    layout.entries[1].button:OnClick()
    equal(Suite.MissingBuffs.preview:IsShown(), true, "multiple HUD previews coexist")
    gui.previewReturn.button:OnClick()
    equal(layout.bar:IsShown(), false, "return hides the toolbar")
    equal(Suite.Camping.preview:IsShown(), false, "return ends camping preview")
    equal(Suite.MissingBuffs.preview:IsShown(), false, "return ends buff preview")
    equal(gui.frame:IsShown(), true, "HUD editor returns to settings")
    gui:Action("hudLayout")
    SetCombat(true)
    gui.frame.OnEvent(gui.frame, "PLAYER_REGEN_DISABLED")
    equal(layout.bar:IsShown(), false, "combat dismisses the preview controls")
    equal(layout.guides:IsShown(), false, "combat dismisses center guides")
    equal(type(Suite.pending.guiPreviewReturn), "function", "combat defers restoring settings")
    SetCombat(false)
    Suite.pending.guiPreviewReturn(); Suite.pending.guiPreviewReturn = nil
end

do
    local saved, oldPage = Suite.db.homeWidgets, gui.page
    Suite.db.homeWidgets = {}
    gui:Select("overview")
    local height = gui.homePanel:GetHeight()
    local function Change(label)
        gui:Select("appearance")
        ChooseMenu(function() gui:Action("homeSummaries", gui.rows[5]) end, label)
    end
    Change("Show · Recorded gold")
    Change("Show · Current session")
    Change("Show · XP per hour")
    Change("Move first · Recorded gold")
    gui:Select("overview")
    equal(gui.homePanel:GetHeight(), height + 96, "summary row leaves room for quick tools")
    equal(gui.homeSummaries[1].key, "gold", "summary moved first")
    equal(gui.homeSummaries[2].key, "history", "other summaries keep their order")
    Change("Hide · Recorded gold")
    gui:Select("overview")
    equal(gui.homeSummaries[3]:IsShown(), false, "removed summary slot is hidden")
    Suite.db.homeWidgets = { "session", "unknown", "session" }
    gui:Select("overview")
    equal(gui.homeSummaries[2]:IsShown(), false, "invalid and duplicate summaries skipped")
    Suite.db.homeWidgets = saved
    gui:Select(oldPage)
end

local previewBaseline, priorView, priorChanges = Serialize(Suite.db), Suite.CharacterDashboard.view, changes
local priorSeen = Suite.db.setupGuide.seen
equal(Suite.defaults.navigationPreview, false, "new and upgraded installations default to the current layout")
equal(Suite.Profiles:Settings({ navigationPreview = true }).navigationPreview, nil, "profiles do not copy or roll back the layout preview")
SlashCmdList.WOWFOREVERSUITE("appearance")
equal(gui.layoutPreviewExit:IsShown(), false, "the exit button is hidden before opting in")
equal(gui.rows[1].label.text, "Preview tabbed layout", "Appearance provides a visible opt-in")
gui.rows[1].OnClick()
equal(gui.page, "overview", "opting in opens the preview Home")
equal(Suite.db.navigationPreview, true, "opting in writes the account layout preference")
equal(gui.layoutPreviewExit:IsShown(), true, "the header offers an immediate return")
CheckHomeLabel(gui.homeCards[4].label, 27, "reused tabbed Home card")
equal(gui.homeCards[4].label.text, "Open Contacts", "the preview has four direct Home actions")
equal(gui.homeCards[5]:IsShown(), false, "the preview removes the old directory cards from Home")

gui.previewCategoryTabs.inventory.OnClick()
local inventorySearch = Suite.CharacterBrowser.search
local priorFocus, focused = inventorySearch.SetFocus, false
inventorySearch.SetFocus = function() focused = true end
gui.previewCategoryTabs.overview.OnClick()
gui.homeCards[1].OnClick()
equal(focused, true, "Home focuses the live inventory search field")
inventorySearch.SetFocus = priorFocus
equal(Suite.CharacterDashboard.view, "inventory", "Home opens Inventory instead of the roster")
equal(Suite.CharacterDashboard.viewTabs.inventory:IsShown(), false, "the preview shows one tab row for the two dashboard views")
gui.previewTabs[2].OnClick(gui.previewTabs[2])
equal(Suite.CharacterDashboard.view, "characters", "the Characters tab uses the existing roster")
equal(gui.heading.text, "Characters", "the page title follows the selected view")
gui.previewCategoryTabs.supplies.OnClick()
equal(gui.page, "restock", "Supplies opens Restock directly")
gui.previewTabs[2].OnClick(gui.previewTabs[2])
equal(gui.page, "shopping", "the Shopping List tab selects its own settings")
gui.previewCategoryTabs.mail.OnClick()
gui.previewCategoryTabs.supplies.OnClick()
equal(gui.page, "shopping", "the sidebar remembers the last tab visited")

local restock = Suite.MerchantRestock
local openRestock, restockFrame, opens = restock.Open, restock.frame, 0
restock.frame = nil
restock.Open = function(_, owner)
    equal(owner, gui.frame, "the preview opens the same independent restock window")
    opens = opens + 1
end
Query("restock")
equal(gui.searchRows[1].state.text, "", "tool actions have no switch state")
equal(gui.searchRows[2].state.text, Suite.db.merchantRestock and "On" or "Off", "real settings show their saved state")
equal(gui.searchRows[1].label.text, "Open Restock", "preview search distinguishes the launcher")
equal(gui.searchRows[2].label.text, "Restock Settings", "preview search distinguishes the setting")
gui.searchRows[1].OnClick()
equal(opens, 1, "the tool result invokes the native addon launcher")
Query("restock")
gui.searchRows[2].OnClick()
equal(opens, 1, "the settings result never invokes the tool")
equal(gui.page, "restock", "the settings result opens the preview Restock page")
equal(gui.settingHighlight:GetParent(), gui.rows[2], "the result highlights the real restock switch")
local restocking = Suite.db.merchantRestock
gui.rows[2].OnClick()
equal(Suite.db.merchantRestock, not restocking, "preview settings update the same live preference")
gui.rows[2].OnClick()
gui.previewCategoryTabs.overview.OnClick()
gui.homeCards[2].OnClick()
equal(opens, 2, "the Home shortcut uses the same launcher as search")
restock.Open, restock.frame = openRestock, restockFrame

gui:Select("items")
gui.scrollFrame:SetHeight(gui.viewportHeight + 0.0001)
gui.scrollFrame.OnScrollRangeChanged(gui.scrollFrame, 0, 17)
equal(gui.scrollFrame.suiteMaximum, 0, "native overhang does not scroll a fully visible item page")
equal(gui.scrollFrame.suiteScrollBar:IsShown(), false, "short settings pages hide the thumb")
gui.scrollFrame:SetHeight(gui.viewportHeight)
gui:Select("castbars")
equal(gui.castbarTabs[gui.castbarKey].selected, true, "castbar tabs mark the active unit")
equal(gui.castbarFields.width.input.suiteFlatBorder ~= nil, true, "castbar inputs use the shared field border")
equal(catalog.sections.actionbars[7], "Proc popups", "proc settings start after buff and healing options")
local visited = {}
for _, group in ipairs(catalog.previewGroups) do
    gui.previewCategoryTabs[group.key].OnClick()
    for index, entry in ipairs(group.pages) do
        if #group.pages > 1 then
            local tab = gui.previewTabs[index]
            equal(tab.point[2] + tab:GetWidth() <= gui.contentWidth, true, entry[2] .. " fits within the tab row")
            tab.OnClick(tab)
        end
        equal(gui.page, entry[1], entry[2] .. " is reachable in the preview")
        if entry[1] == "setup" then
            equal(gui.setupPanel.point[3] + gui.setupSteps[1].point[3], gui.scrollFrame.point[3], "preview guide clears its description")
        end
        equal(gui.group, group.key, entry[2] .. " selects the correct sidebar section")
        visited[entry[1]] = true
    end
end
for _, group in ipairs(catalog.groups) do
    for _, entry in ipairs(group.pages) do equal(visited[entry[1]], true, entry[2] .. " retains a preview route") end
end
gui:Select("deadlines")
gui.frame:Hide(); gui:Toggle()
equal(gui.page, "deadlines", "reopening retains the preview route")
gui.layoutPreviewExit.OnClick(gui.layoutPreviewExit)
equal(gui.page, "mail", "exiting a split page restores its original counterpart")
equal(gui.previewCategoryTabs.mail:IsShown(), false, "preview sidebar buttons hide on exit")
equal(gui.groupTabs.everyday:IsShown(), true, "the original sidebar is restored")
gui:Select("characters")
equal(Suite.CharacterDashboard.viewTabs.inventory:IsShown(), true, "the original dashboard tabs return")
Suite.CharacterDashboard.view = priorView
Suite.db.setupGuide.seen = priorSeen
equal(Serialize(Suite.db), previewBaseline, "a preview round trip preserves the existing saved settings and records")
equal(changes, priorChanges + 2, "only clicking actual feature switches reapplies addon features")

Suite.db, Suite.Apply, Suite.pending = oldDB, oldApply, oldPending
gui:Select(oldPage or "overview"); gui.frame:SetShown(oldShown)
SetCombat(false)
