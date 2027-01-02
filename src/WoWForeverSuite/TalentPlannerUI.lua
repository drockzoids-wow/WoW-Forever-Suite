local _, Suite = ...
local Planner = Suite.TalentPlanner
local function Accessible(frame)
    if not Suite.IsReadable(frame) or not frame or type(frame.IsForbidden) ~= "function" then return false end
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    return ok and Suite.IsReadable(forbidden) and forbidden == false
end
local function Label(parent, size, x, y, text, width)
    local font = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:Font(font, size)
    font:SetTextColor(0.88, 0.91, 0.93); font:SetJustifyH("LEFT")
    font:SetHeight(size + 5)
    if size >= 14 then font:SetTextColor(unpack(Suite.Theme.heading)) end
    font:SetPoint("TOPLEFT", x, y); font:SetWidth(width or 248); font:SetText(text or "")
    return font
end
local function Surface(frame)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.035, 0.05, 0.065, 0.98); Suite.Theme:Backdrop(frame, 0.8)
end
local function Button(parent, x, y, width, text, callback)
    local button = Suite.Theme:ActionButton(parent, text, width, 26, function()
        if not InCombatLockdown() and Planner:Enabled() then callback() end
    end)
    button:SetPoint("TOPLEFT", x, y)
    return button
end
local function Input(parent, x, y, width, limit)
    local field = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    field:SetPoint("TOPLEFT", x, y); field:SetSize(width, 26); Suite.Theme:Field(field)
    Suite.Theme:Font(field, 12); field:SetTextInsets(6, 6, 0, 0)
    field:SetAutoFocus(false); field:SetMaxLetters(limit)
    field:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    return field
end

local function BuildLauncher(parent)
    local button = Suite.Theme:ActionButton(parent, "Talent Builds", 110, 20)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function()
        if InCombatLockdown() or not Planner:Enabled() then return end
        Planner.expanded = not Planner.expanded
        if not Planner.expanded then Planner:StopGuide(); Planner.preview = false end
        if GameTooltip then GameTooltip:Hide() end
        Planner:Refresh()
    end)
    button:SetScript("OnEnter", function()
        if not Planner:Ready() or not GameTooltip then return end
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:SetText(Planner.expanded and "Collapse talent builds" or "Expand talent builds")
        GameTooltip:Show(); Planner.tooltipOwner = button
    end)
    local function HideTooltip()
        if Planner.tooltipOwner == button and GameTooltip then GameTooltip:Hide(); Planner.tooltipOwner = nil end
    end
    button:SetScript("OnLeave", HideTooltip); button:SetScript("OnHide", HideTooltip)
    return button
end

function Planner:Attach(staged)
    local host = PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame
    if self.root or not host or InCombatLockdown() or not self:Enabled() then return end
    if not host.ClassBackground or not host.ApplyButton or not RegisterStateDriver or not UnregisterStateDriver then return end
    if not Accessible(host) then return end
    -- Loading the spellbook can create the talent host long before the
    -- player visits it. Only the show hook is needed while it is hidden.
    if self.showHost ~= host then
        self.showHost = host
        host:HookScript("OnShow", function()
            if self:Enabled() and not InCombatLockdown() then self:Queue("Show") end
        end)
    end
    local visible = host:IsVisible()
    if not Suite.IsReadable(visible) or not visible then
        if Suite.CountActivity then Suite.CountActivity("talentAttachDeferred") end
        return
    end
    -- Publish the root only after all controls exist. Hidden work survives
    -- a tab close or combat interruption and resumes on the next safe show.
    if self.buildHost ~= host then
        self:BuildShell(host)
        if staged then return end
    end
    if not self.libraryBuilt then
        self:BuildLibrary(self.panel)
        self.libraryBuilt = true
        if staged then return end
    end
    if not self.editorBuilt then
        self:BuildEditor(self.panel)
        self.editorBuilt = true
        if staged then return end
    end
    self:BuildOverlay(self.buildRoot, host)
    self.root, self.host = self.buildRoot, host
    self.buildRoot, self.buildHost, self.libraryBuilt, self.editorBuilt = nil, nil, nil, nil
    RegisterStateDriver(self.root, "visibility", "[combat] hide; show")
    self.root:Show()
    self.driver = true
end

function Planner:BuildShell(host)
    if Suite.CountActivity then Suite.CountActivity("talentUIBuild") end
    -- A secure visibility driver hides the entire owned planner before combat input.
    -- No native widget scripts, parent, anchors, enabled state or config are changed.
    local root = CreateFrame("Frame", nil, host, "SecureHandlerStateTemplate")
    self.buildRoot, self.buildHost, self.libraryBuilt, self.editorBuilt = root, host, nil, nil
    root:Hide()
    root:SetAllPoints(host); root:SetFrameLevel(3000)
    root:HookScript("OnHide", function()
        self:CloseImport()
        if self.tooltipOwner and GameTooltip then GameTooltip:Hide(); self.tooltipOwner = nil end
        if self.notesEdit then self.notesEdit:ClearFocus() end
        if self.starterLevelInput then self.starterLevelInput:ClearFocus() end
        if self.starterSource then self.starterSource:ClearFocus() end
    end)
    local panel = CreateFrame("Frame", nil, root, "BackdropTemplate")
    self.panel = panel; panel:SetSize(332, 662)
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 6, 0); panel:SetClampedToScreen(true)
    panel:EnableMouse(true); Suite.Theme:Panel(panel); panel:Hide()
    self.modeTitle = Label(panel, 18, 16, -15, "Talent Builds", 264)
    self.intro = Label(panel, 12, 16, -43, "", 300)
    self.intro:SetHeight(34); self.intro:SetJustifyV("TOP")
    local close = Suite.Theme:IconButton(panel, "close", function()
        if InCombatLockdown() then return end
        self:Collapse()
    end)
    close:SetPoint("TOPRIGHT", -6, -6)
    self.groupText = Label(panel, 12, 16, -43, "", 300)
    self.groupText:SetHeight(34); self.groupText:SetJustifyV("TOP")
    self.launcher = BuildLauncher(root)
    local nativeClose = PlayerSpellsFrame.CloseButton
    if Accessible(nativeClose) then
        self.launcher:SetPoint("RIGHT", nativeClose, "LEFT", -18, 0)
        local ok, level = pcall(nativeClose.GetFrameLevel, nativeClose)
        if ok and Suite.IsReadable(level) and type(level) == "number" and level >= 0 and level < 10000 then
            self.launcher:SetFrameLevel(math.max(5512, level + 1))
        else self.launcher:SetFrameLevel(5512) end
    else
        self.launcher:SetPoint("TOPRIGHT", PlayerSpellsFrame, "TOPRIGHT", -50, -4)
        self.launcher:SetFrameLevel(5512)
    end
    self.launcher:Hide()
end

function Planner:BuildLibrary(panel)
    self.presetButton = Button(panel, 16, -82, 145, "Leveling Builds", function() self:OpenPresetPicker("Leveling") end)
    self.endgameButton = Button(panel, 171, -82, 145, "Endgame Builds", function() self:OpenPresetPicker("Endgame") end)
    self.presetButton:SetHeight(34); self.endgameButton:SetHeight(34)
    Label(panel, 15, 16, -139, "My builds", 108)
    Button(panel, 128, -135, 78, "New", function() self:New() end)
    Button(panel, 214, -135, 102, "Copy live", function() if self:Ready() then self:New("Native copy", self.model.native) end end)
    self.rows, self.page = {}, 1
    self.emptyLibrary = Label(panel, 14, 16, -186, "No saved builds yet", 300)
    self.emptyHelp = Label(panel, 12, 16, -216, "Choose New to plan from scratch or Copy live to start with your current talents. Drafts save automatically.", 300)
    self.emptyHelp:SetHeight(66); self.emptyHelp:SetJustifyV("TOP")
    for index = 1, 5 do
        local row = Button(panel, 16, -174 - (index - 1) * 31, 300, "", function()
            local selected = self.visibleBuilds and self.visibleBuilds[(self.page - 1) * 5 + index]
            if selected and not (self.preview and not self.starter and self.selected == selected) then self:Select(selected) end
        end)
        row.caption:SetJustifyH("LEFT")
        self.rows[index] = row
    end
    self.previous = Button(panel, 16, -330, 52, "<", function() self.page = math.max(1, self.page - 1); self:Render() end)
    self.pageText = Label(panel, 12, 68, -334, "", 196); self.pageText:SetJustifyH("CENTER")
    self.next = Button(panel, 264, -330, 52, ">", function() self.page = self.page + 1; self:Render() end)
    self.wheelArea = Suite.Theme:PageWheel(panel, self.rows, self.previous, self.next, self.next)
end

function Planner:BuildEditor(panel)
    self.comparisonBox = CreateFrame("Frame", nil, panel)
    self.comparisonBox:SetSize(300, 122)
    self.comparisonTitle = Label(self.comparisonBox, 15, 0, 0, "Current comparison", 300)
    self.resume = Button(self.comparisonBox, 0, -28, 300, "", function()
        local comparison = self:FullBuild()
        if comparison and comparison.starter then self:ChoosePreset(comparison.data.id) end
    end)
    self.resume:SetHeight(36)
    self.legend = Label(self.comparisonBox, 12, 0, -73, "|cff66e68c+N|r  Next talent     |cffff4d40+N|r  Other ranks missing", 300)
    self.legendMatches = Label(self.comparisonBox, 12, 0, 0, self.matchIcon .. "   Matches          |cffff4d40X|r  Different talent or rank", 300)
    self.legendMatches:ClearAllPoints()
    self.legendMatches:SetPoint("TOPLEFT", self.legend, "TOPLEFT", 0, -19)
    self.live = Button(panel, 16, -362, 124, "Edit draft", function()
        if self.starter then self:OpenStarterPanel()
        elseif self:Current() then self:Select(self.selected) end
    end)
    self.guideButton = Button(panel, 148, -362, 168, "Learn this build", function()
        if self.guiding then self:StopGuide(); self:Render() else self:StartGuide() end
    end)
    self.name = Input(panel, 16, -395, 208, 48)
    self.favorite = Button(panel, 232, -395, 84, "Favorite", function() self:ToggleFavorite() end)
    self.name:SetScript("OnEnterPressed", function(box)
        if not InCombatLockdown() then self:Rename(box:GetText()); box:ClearFocus() end
    end)
    self.name:SetScript("OnEditFocusLost", function(box)
        if not InCombatLockdown() and self:Current() then self:Rename(box:GetText()) end
    end)
    self.duplicate = Button(panel, 16, -428, 78, "Copy", function()
        if self.starter then self:CustomizeStarter(); return end
        local b = self:Current(); if b then self:New(b.name:sub(1, 41) .. " (copy)", b.ranks, b.notes, b.sequence) end
    end)
    self.notesButton = Button(panel, 102, -428, 64, "Notes", function() self:OpenNotes() end)
    self.orderButton = Button(panel, 174, -428, 64, "Order", function() self:OpenOrder() end)
    self.delete = Button(panel, 246, -428, 70, "Delete", function() self:Delete() end)
    Suite.Theme:StyleAction(self.guideButton, "primary")
    Suite.Theme:StyleAction(self.delete, "danger")
    self.undoButton = Button(panel, 16, -461, 145, "Undo", function() self:History(false) end)
    self.redoButton = Button(panel, 171, -461, 145, "Redo", function() self:History(true) end)
    self.draftControls = {self.name, self.favorite, self.notesButton, self.orderButton, self.delete, self.undoButton, self.redoButton}
    self.code = Input(panel, 16, -515, 300, self.shareLimit)
    Label(panel, 12, 16, -493, "Plan code  ·  Includes order and notes", 300)
    self.import = Button(panel, 16, -548, 145, "Review import", function() self:OpenImport(); self.code:ClearFocus() end)
    self.export = Button(panel, 171, -548, 145, "Export", function()
        local code = self:Export()
        if code then
            self.code:SetText(code); self.code:SetFocus()
            self.code:SetCursorPosition(0); self.code:HighlightText()
        end
    end)
    self.status = Label(panel, 12, 16, -579, "", 300)
    self.status:SetHeight(44)
    self.ruleHint = Label(panel, 11, 16, -625, "", 300); self.ruleHint:SetHeight(34); self.ruleHint:SetJustifyV("TOP")
end

function Planner:BuildOverlay(root, host)
    local overlay = CreateFrame("Frame", nil, root)
    self.overlay = overlay; overlay:SetAllPoints(host.ClassBackground)
    overlay:EnableMouse(true); overlay:EnableMouseWheel(true)
    overlay:SetScript("OnMouseWheel", function() end)
    local wash = overlay:CreateTexture(nil, "BACKGROUND"); wash:SetAllPoints(); wash:SetColorTexture(0.015, 0.025, 0.035, 0.72)
    self.banner = Label(overlay, 12, 12, -8, "DRAFT • Left-click adds • Right-click removes • Shift-click changes choice", 700)
    self.banner:SetTextColor(0.41, 0.84, 0.75)
    self.rulesButton = Button(overlay, 0, 0, 168, "", function()
        Suite.Set("talentPlannerRules", not self:RulesEnabled())
    end)
    self.rulesButton.caption:SetText("Limit to current level:")
    self.rulesButton.caption:ClearAllPoints(); self.rulesButton.caption:SetHeight(16)
    self.rulesState = Label(self.rulesButton, 12, 0, 0, "", 30)
    self.rulesState:ClearAllPoints(); self.rulesState:SetHeight(16)
    Suite.Theme:HUDText(self.rulesState, 12)
    self.rulesState:SetTextColor(1, 1, 1); self.rulesState:SetWordWrap(false)
    -- A small same-color shadow thickens only the state lettering inside its outline.
    self.rulesState:SetShadowColor(1, 1, 1, 1); self.rulesState:SetShadowOffset(0.5, 0)
    self.rulesState:SetPoint("LEFT", self.rulesButton.caption, "RIGHT", 5, 0)
    self.rulesButton:ClearAllPoints(); self.rulesButton:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", -12, -4)
    self.resetButton = Button(overlay, 0, 0, 104, "Reset draft", function() self:ResetDraft() end)
    Suite.Theme:StyleAction(self.resetButton, "danger")
    self.resetButton:ClearAllPoints(); self.resetButton:SetPoint("TOPRIGHT", self.rulesButton, "TOPLEFT", -8, 0)
    overlay:Hide(); self.buttons, self.headers, self.edgeFrames = {}, {}, {}
    -- Cover the native commit/reset footer while a draft is visible, without changing it.
    local footer = CreateFrame("Frame", nil, root, "BackdropTemplate")
    self.footer = footer; footer:SetPoint("TOPLEFT", host.ApplyButton, "TOPLEFT", -200, 22)
    footer:SetPoint("BOTTOMRIGHT", host.ApplyButton, "BOTTOMRIGHT", 200, -4)
    footer:EnableMouse(true); Surface(footer)
    self.budgetText = Label(footer, 11, 6, -8, "", 550); self.budgetText:SetJustifyH("CENTER")
    self.buildLevelText = Label(footer, 11, 6, -26, "", 550); self.buildLevelText:SetJustifyH("CENTER")
    self.budgetText:SetHeight(16); self.buildLevelText:SetHeight(16)
    footer:Hide()
    host:HookScript("OnHide", function()
        if self.timer then self.timer:Cancel(); self.timer = nil end
        -- Owned protected descendants inherit the native hide; cleanup waits for safety.
        if not InCombatLockdown() then
            self.preview = false; self.code:ClearFocus(); self.name:ClearFocus(); self:CloseNotes(); self:CloseOrder()
            self:CloseStarterPanel(); self:Render()
        end
    end)
    if hooksecurefunc then
        for _, method in ipairs({ "SetConfigID", "UpdateTree", "InstantiateTalentButton", "UpdateInspecting" }) do
            if type(host[method]) == "function" then hooksecurefunc(host, method, function() self:Queue() end) end
        end
    end
end

function Planner:Tooltip(button)
    if not self:Ready() or not GameTooltip then return end
    local node, build = self.model.nodes[button.nodeID], self:Current()
    if not node or not build then return end
    local rank = build.ranks[button.nodeID]
    local entryID = rank and rank.entry or node.order[1]
    local entry = node.entries[entryID]
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(entry.name)
    local function Description(value, caption)
        local description = self:RankDescription(entryID, value)
        GameTooltip:AddLine(caption .. " " .. value, 0.9, 0.72, 0.4)
        if description then GameTooltip:AddLine(description, 1, 0.85, 0.2, true)
        else GameTooltip:AddLine("Description unavailable for this rank.", 0.55, 0.65, 0.7, true) end
    end
    if rank then Description(rank.rank, "Draft rank") end
    if not rank or rank.rank < entry.max then Description(rank and rank.rank + 1 or 1, "Next rank") end
    local native = self.model.native[button.nodeID]
    GameTooltip:AddLine("Draft " .. (rank and rank.rank or 0) .. "/" .. entry.max .. " • Native " .. (native and native.rank or 0), 0.41, 0.84, 0.75)
    if self.analysis then
        local level = self:Budget()
        local reason = self.analysis.blocked[button.nodeID]
            or self:RuleReason(button.nodeID, rank and rank.entry or node.order[1], self.analysis.state, level, self:RulesEnabled())
        if reason then GameTooltip:AddLine(reason, 1, 0.65, 0.35, true) end
    end
    if self.starter then GameTooltip:AddLine("Starter preview. Customize a copy to edit.", 0.41, 0.84, 0.75)
    elseif #node.order > 1 then GameTooltip:AddLine("Shift-left-click: next talent choice", 0.9, 0.72, 0.4) end
    GameTooltip:Show(); self.tooltipOwner = button
end

function Planner:BaselineLevelText(points)
    if not Suite.IsReadable(points) or type(points) ~= "number" or points ~= points
        or points < 0 or points > 512 or points % 1 ~= 0 then return "Point baseline unavailable." end
    if points == 0 then return "No talent points selected." end
    if points > 51 then return "More than 51 points: bonus talent points required at level 60." end
    -- Reference schedule only. Earned native currency remains the authority for
    -- actual editing limits and learning, including bonus talent points.
    return "Without bonus talent points: level " .. (points + 9) .. " for " .. points
        .. (points == 1 and " planned point." or " planned points.")
end

local function TreeTotals(model, build)
    local totals = {}
    for _, group in ipairs(model.groupInfo) do
        local total = 0
        for id, rank in pairs(build.ranks) do
            for _, member in ipairs(model.rules[id].groups) do
                if member == group.id then total = total + rank.rank; break end
            end
        end
        totals[#totals + 1] = group.name .. ": " .. total
    end
    return table.concat(totals, " / ")
end

function Planner:Render()
    if InCombatLockdown() or not self.root then return end
    local build = self.model and self:Current()
    local active = self.expanded == true and self.preview == true and not self.starter and build ~= nil and self:Ready()
    local learning = self.guiding and not self.preview
    self.modeTitle:SetText(learning and "Learning · Real points" or active and "Planning · Draft"
        or build and "Comparing talents" or "Talent Builds")
    self.modeTitle:SetTextColor(unpack(learning and { 1, 0.79, 0.36 } or active and Suite.Theme.accent or Suite.Theme.heading))
    self.overlay:SetShown(active); self.footer:SetShown(active)
    self.resetButton:SetShown(active)
    self.resetButton:SetEnabled(active and next(build.ranks) ~= nil)
    if self.guideHighlight then self.guideHighlight:Hide() end
    self.guidePass = (self.guidePass or 0) + 1
    if self.guideInstruction then self.guideInstruction:Hide() end
    if self.notesFrame and (not self.expanded or self.notesBuild ~= build) then self:CloseNotes() end
    if self.orderFrame and (not self.expanded or self.orderBuild ~= build) then self:CloseOrder() end
    if self.importFrame and (not self.expanded or not self.importCode or self.importOwner ~= build
        or not self:Ready() or self.importContext ~= self.model.config
        or self.importTree ~= self.model.tree or self.importHash ~= self.model.hash
        or self.importClass ~= self.model.class) then self:CloseImport() end
    if self.starterPanel and self.starterPanel:IsShown() and (not self.expanded or not self.starter or not self.model) then self:CloseStarterPanel() end
    if self.presetPicker and (not self.expanded or not self.model) then self.presetPicker:Hide() end
    if self.tooltipOwner and GameTooltip then GameTooltip:Hide(); self.tooltipOwner = nil end
    for _, button in pairs(self.buttons) do button:Hide() end
    for _, header in pairs(self.headers) do header:Hide() end
    for _, edge in pairs(self.edgeFrames) do edge:Hide() end
    if not self.model then self:HideGuideMarks(); return end
    self.launcher:Show()
    local rulesEnabled = self:RulesEnabled()
    self.rulesState:SetText(rulesEnabled and "ON" or "OFF")
    local prefixWidth = self.rulesButton.caption:GetUnboundedStringWidth()
    local stateWidth = self.rulesState:GetUnboundedStringWidth() + 1
    self.rulesButton.caption:SetWidth(prefixWidth); self.rulesState:SetWidth(stateWidth)
    self.rulesButton.caption:ClearAllPoints()
    self.rulesButton.caption:SetPoint("LEFT", self.rulesButton, "CENTER", -(prefixWidth + 5 + stateWidth) / 2, 0)
    if rulesEnabled then self.rulesButton:SetBackdropColor(0.42, 0.22, 0.08, 1)
    else self.rulesButton:SetBackdropColor(0.08, 0.32, 0.19, 1) end
    self.ruleHint:SetText(self:RulesEnabled() and "Use your current level and earned points.\nTree tiers and prerequisites always apply."
        or "Plan beyond your current level and points.\nTree tiers and prerequisites still apply.")
    self.analysis = build and self:Analyze(build.ranks, not self.starter and self:RulesEnabled()) or nil
    self.groupText:SetText(active and build and #self.model.groupInfo > 0 and TreeTotals(self.model, build) or table.concat(self.model.groups, " / "))
    local builds = self:Library()
    self.visibleBuilds = self:BuildOrder()
    local pages = math.max(1, math.ceil(#builds / 5))
    self.emptyLibrary:SetShown(#builds == 0); self.emptyHelp:SetShown(#builds == 0)
    self.previous:SetShown(pages > 1); self.next:SetShown(pages > 1); self.pageText:SetShown(pages > 1)
    self.page = math.min(self.page or 1, pages)
    self.pageText:SetText(self.page .. " / " .. pages)
    self.previous:SetEnabled(self.page > 1); self.next:SetEnabled(self.page < pages)
    for i, row in ipairs(self.rows) do
        local index = self.visibleBuilds[(self.page - 1) * 5 + i]
        local b = index and builds[index]; row:SetShown(b ~= nil)
        if b then
            local compatible = b.tree == self.model.tree and b.hash == self.model.hash
            Suite.Theme:StyleAction(row, "normal", not self.starter and index == self.selected)
            local number = 1
            for earlier = 1, index - 1 do
                if builds[earlier].name == b.name then number = number + 1 end
            end
            local suffix = number > 1 and (" (" .. number .. ")") or ""
            row.caption:SetText((b.favorite and "[Fav] " or "") .. b.name .. suffix .. (compatible and "" or " (outdated)"))
        end
    end
    if not (self.name.HasFocus and self.name:HasFocus() and self.nameOwner == build) then
        self.name:SetText(build and build.name or "")
        self.nameOwner = build
    end
    self.name:SetEnabled(build ~= nil); self.duplicate:SetEnabled(build ~= nil); self.delete:SetEnabled(build ~= nil)
    self.favorite:SetEnabled(build ~= nil); self.favorite.caption:SetText(build and build.favorite and "Unstar" or "Star")
    self.notesButton:SetEnabled(build ~= nil)
    self.orderButton:SetEnabled(build ~= nil); self.guideButton:SetEnabled(build ~= nil and (not self.starter or build.verified))
    self.live:SetEnabled(build ~= nil)
    self.live.caption:SetText(self.starter and "Preview" or "Edit draft")
    self.duplicate.caption:SetText(self.starter and "Edit copy" or "Copy")
    self.presetButton.caption:SetText("Leveling Builds")
    if self.presetPicker and self.presetPicker:IsShown() then self:RenderPresetPicker() end
    if self.starter then
        self.name:SetEnabled(false); self.favorite:SetEnabled(false); self.delete:SetEnabled(false); self.notesButton:SetEnabled(false)
        self.orderButton:SetEnabled(false)
        self.duplicate:SetEnabled(build ~= nil and build.verified)
    end
    self.guideButton.caption:SetText(self.guiding and "Stop learning guide" or "Learn this build")
    Suite.Theme:StyleAction(self.guideButton, "primary", self.guiding == true)
    self.export:SetEnabled(build ~= nil)
    self.undoButton:SetEnabled(build ~= nil and self.undo ~= nil and #self.undo > 0)
    self.redoButton:SetEnabled(build ~= nil and self.redo ~= nil and #self.redo > 0)
    if self.starter then self.undoButton:SetEnabled(false); self.redoButton:SetEnabled(false) end
    local level, budget = self:Budget()
    local points, added, removed = 0, 0, 0
    if build then
        for _, id in ipairs(self.model.order) do
            local node, draft, native = self.model.nodes[id], build.ranks[id], self.model.native[id]
            local rank, learned = draft and draft.rank or 0, native and native.rank or 0
            points = points + rank
            if draft and native and draft.entry ~= native.entry then added, removed = added + rank, removed + learned
            else added, removed = added + math.max(0, rank - learned), removed + math.max(0, learned - rank) end
            if active then self:RenderNode(id, node, draft, level, budget) end
        end
    end
    local comparisonBuild = self:RenderFullBuild(active)
    local status = ""
    local resume = not build and comparisonBuild and comparisonBuild.starter == true
    self.intro:SetShown(not build)
    self.intro:SetText("Choose a build to compare with your talents. Previewing spends no points.")
    self.groupText:SetShown(build ~= nil)
    self.comparisonBox:SetShown(not build and (resume == true or #builds == 0))
    self.comparisonBox:ClearAllPoints()
    self.comparisonBox:SetPoint("TOPLEFT", 16, #builds == 0 and -286 or -360)
    local title = resume and "Current comparison" or "Reading the talent tree"
    if resume and comparisonBuild.data.kind == "Leveling" then title = "Current comparison • Level 60" end
    self.comparisonTitle:SetText(title)
    self.resume:SetShown(resume == true)
    self.legend:ClearAllPoints()
    self.legend:SetPoint("TOPLEFT", 0, resume and -73 or -30)
    if resume then self.resume.caption:SetText(comparisonBuild.name) end
    self.live:SetShown(build ~= nil and not active); self.guideButton:SetShown(build ~= nil)
    self.duplicate:SetShown(build ~= nil); self.export:SetShown(build ~= nil)
    for _, control in ipairs(self.draftControls) do control:SetShown(build ~= nil and not self.starter) end
    if active then
        self:RenderConnections(build)
        self.buildLevelText:SetText(self:BaselineLevelText(points))
        if self.starter then
            self.budgetText:SetText((build.data.kind == "Leveling" and "Level " .. (self.starterLevel or 60) .. " preview" or "Full build preview")
                .. " • " .. points .. " planned points • Read-only")
        elseif budget then
            local remaining = budget - points
            local color = remaining > 0 and "|cff66dd77" or remaining == 0 and "|cffffd24d" or "|cffff5555"
            self.budgetText:SetText("At level " .. level .. " you have " .. budget .. " talent points to spend with "
                .. color .. remaining .. "|r remaining.")
        else
            self.budgetText:SetText(level and ("At level " .. level .. ", your talent-point budget is unavailable.")
                or "Your level and talent-point budget are unavailable.")
        end
        local comparison = added .. (added == 1 and " rank added" or " ranks added") .. " · "
            .. removed .. (removed == 1 and " rank removed" or " ranks removed")
        status = points .. " points planned · Saved\n" .. comparison
        if self.starter then status = build.name .. "\nEdit copy creates an editable draft." end
        if self.analysis.unplaced > 0 then
            status = self.analysis.unplaced .. " ranks need review • see tooltip\n" .. comparison
        end
    elseif build then status = "Selected: " .. build.name .. "\nClick Learn this build to spend real points."
    elseif self.model.dualSpec then
        local group = self.model.specGroup
        if comparisonBuild then status = (group == 1 and "Primary" or "Secondary") .. " · " .. comparisonBuild.name
        elseif group then status = "No comparison for " .. (group == 1 and "Primary" or "Secondary") .. ".\nChoose a build to compare."
        else status = "Talent spec unavailable.\nChoose a build to preview it." end
    elseif resume then status = ""
    elseif comparisonBuild then status = "Comparing with " .. comparisonBuild.name
    elseif #builds == 0 then status = "Paste a plan code above to review it\nbefore saving a copy."
    else status = "Choose a saved build above.\nThen click Learn this build." end
    if resume then self.ruleHint:SetText("")
    elseif comparisonBuild and not build then self.ruleHint:SetText("+N: ranks to add • " .. self.matchIcon .. " Matches • X: differs") end
    if build and not self.guiding then
        self.ruleHint:SetText(self.starter and "Preview compares the built-in plan.\nEdit copy creates your own editable draft."
            or "Edit draft changes your saved plan.\nLearn this build guides real talent selection.")
        if active then self.ruleHint:SetText("Orange outline: next rank available.\nColored icon: points in this draft.") end
    end
    self.banner:SetText(self.starter and "BUILT-IN PREVIEW • Preview to compare • Edit copy to edit • Learn this build to follow"
        or "DRAFT • Left-click adds • Right-click removes • Shift-click changes choice")
    self.rulesButton:SetShown(not self.starter)
    status = self.notice or status
    if self.model.staged then
        status = (status ~= "" and status .. "\n" or "") .. "Native tree has uncommitted changes."
    end
    self.status:SetText(status)
    if self.guiding and not self.preview then
        local render = {}
        local step, message = self:GuideStep(render)
        self:RenderGuideMarks(nil, step, render.order)
        self.status:SetText(message or "Choose a saved build to follow.")
        self.ruleHint:SetText("+N: ranks to add • " .. self.matchIcon .. " Matches • X: differs\nGold outline: next point. Use native Apply.")
        self:ShowGuideInstruction(step, message)
        if step then self:HighlightGuide(step) end
    end
    if self.starter and self.starterPanel and self.starterPanel:IsShown() then self:RenderStarterPanel() end
    self:RenderStarterHelper()
    for _, mark in pairs(self.guideMarks or {}) do
        if mark.pass ~= self.guidePass and mark:IsShown() then mark:Hide() end
    end
end

function Planner:HideGuideMarks()
    for _, mark in pairs(self.guideMarks or {}) do mark:Hide() end
    if self.guideInstruction then self.guideInstruction:Hide() end
end

function Planner:PresetChoices()
    local list = {}
    local leveling = self.presetKind ~= "Endgame"
    for _, data in ipairs(self.model and self.presets[self.model.class] or {}) do
        if (data.kind == "Leveling") == leveling then list[#list + 1] = data end
    end
    return list
end

function Planner:RenderPresetPicker()
    if not self:Ready() or not self.presetPicker then return end
    local list = self:PresetChoices()
    local leveling = self.presetKind ~= "Endgame"
    self.presetTitle:SetText(leveling and "Leveling Builds" or "Endgame Builds")
    Suite.Theme:StyleAction(self.levelTab, "filter", leveling)
    Suite.Theme:StyleAction(self.endTab, "filter", not leveling)
    self.presetDetails:SetText(leveling and "Start at your level or explore the full path to 60. Bonus points can change when you reach each talent."
        or "PvE builds cover raids and dungeons. World builds focus on open-world play and PvP. Each preview compares all 51 points.")
    local comparison = self:FullBuild()
    local selectedID = comparison and comparison.starter and comparison.data.id or self.presetID
    local pages = math.max(1, math.ceil(#list / 8))
    self.presetPage = math.max(1, math.min(self.presetPage or 1, pages))
    for i, row in ipairs(self.presetRows) do
        local data = list[(self.presetPage - 1) * 8 + i]
        row.presetID = data and data.id
        row:SetShown(data ~= nil)
        if data then
            row.caption:SetText(data.name)
            Suite.Theme:StyleAction(row, "normal", data.id == selectedID)
        end
    end
    self.presetPageText:SetText(self.presetPage .. " / " .. pages)
    self.presetPrevious:SetShown(pages > 1); self.presetNext:SetShown(pages > 1); self.presetPageText:SetShown(pages > 1)
    self.presetPrevious:SetEnabled(self.presetPage > 1); self.presetNext:SetEnabled(self.presetPage < pages)
end

function Planner:OpenPresetPicker(kind)
    if not self:Ready() then return end
    if not Suite.IsReadable(kind) or kind ~= nil and kind ~= "Leveling" and kind ~= "Endgame" then return end
    self.presetKind = kind or self.presetKind or "Leveling"
    self:StopGuide(); self:CloseImport(); self:CloseNotes(); self:CloseOrder(); self:CloseStarterPanel()
    self.preview = false
    if not self.presetPicker then
        local frame = CreateFrame("Frame", nil, self.panel, "BackdropTemplate"); self.presetPicker = frame
        frame:SetAllPoints(self.panel); frame:SetFrameLevel(self.panel:GetFrameLevel() + 30)
        frame:EnableMouse(true); Suite.Theme:Panel(frame)
        self.presetTitle = Label(frame, 18, 16, -16, "", 300)
        Label(frame, 12, 16, -46, "Choose a build to preview it on your tree.", 300)
        self.levelTab = Button(frame, 16, -78, 145, "Leveling", function() self:OpenPresetPicker("Leveling") end)
        self.endTab = Button(frame, 171, -78, 145, "Endgame", function() self:OpenPresetPicker("Endgame") end)
        self.presetRows = {}
        for i = 1, 8 do
            local row
            row = Button(frame, 16, -122 - (i - 1) * 42, 300, "", function() self:ChoosePreset(row.presetID) end)
            row:SetHeight(34)
            self.presetRows[i] = row
        end
        self.presetPrevious = Button(frame, 16, -464, 56, "<", function() self.presetPage = self.presetPage - 1; self:RenderPresetPicker() end)
        self.presetPageText = Label(frame, 12, 72, -469, "", 188); self.presetPageText:SetJustifyH("CENTER")
        self.presetNext = Button(frame, 260, -464, 56, ">", function() self.presetPage = self.presetPage + 1; self:RenderPresetPicker() end)
        Suite.Theme:PageWheel(frame, self.presetRows, self.presetPrevious, self.presetNext, self.presetNext)
        self.presetDetails = Label(frame, 12, 16, -515, "", 300); self.presetDetails:SetHeight(80); self.presetDetails:SetJustifyV("TOP")
        self.presetBack = Button(frame, 16, -614, 300, "Back to my builds", function()
            self.starter, self.preview = false, false
            frame:Hide(); self:Render()
        end)
    end
    self.presetPage = 1; self.expanded = true
    self:Render(); self.presetPicker:Show(); self:RenderPresetPicker()
end

function Planner:RenderStarterPanel()
    if not self:Ready() or not self.starterPanel or not self.starter then return end
    local full, reason = self:StarterBuild(60)
    local data = self:PresetData(self.presetID)
    local leveling = data and data.kind == "Leveling"
    self.starterTitle:SetText(data and data.name or "Built-in build")
    self.starterTiming:SetText(leveling and "Leveling guide  ·  Preview only" or "Level 60  ·  Full build preview")
    self.stepHeading:SetText(leveling and "Level" or "Point")
    self.allocation:SetShown(not leveling and full ~= nil)
    if not leveling and full then self.allocation:SetText("All 51 points are compared on the tree.") end
    for _, control in ipairs(self.starterLevelControls) do control:SetShown(leveling == true) end
    self.starterLevelInput:SetText(tostring(self.starterLevel or 60))
    self.previousLevel:SetEnabled((self.starterLevel or 60) > 1)
    self.nextLevel:SetEnabled((self.starterLevel or 60) < 60)
    self.starterLearn:SetEnabled(full ~= nil and full.verified); self.starterCustomize:SetEnabled(full ~= nil and full.verified)
    self.starterDetails:SetText(data and data.tip or "No starter available for this class.")
    local source = data and data.source or ""
    if self.starterSource:GetText() ~= source then
        self.starterSource:SetText(source); self.starterSource:SetCursorPosition(0)
    end
    local paged = full ~= nil and not leveling
    self.pointPrevious:SetShown(paged); self.pointNext:SetShown(paged); self.pointRange:SetShown(paged)
    self.pointFirst:SetShown(paged); self.pointLast:SetShown(paged)
    self.pointWheel:SetShown(paged)
    self.levelWheel:SetShown(leveling == true)
    local wheel = (paged and self.pointWheel or self.levelWheel):GetScript("OnMouseWheel")
    self.scheduleError:SetText(not full and (reason or "Talent data unavailable.") or "")
    for _, row in ipairs(self.steps) do row:Hide(); row:SetScript("OnMouseWheel", wheel) end
    if not full then self.starterMilestone:SetText(""); return end
    local level = self.starterLevel or 60
    local first = math.max(1, math.min(46, level - 9))
    if paged then
        local count = #full.sequence
        local pages = math.max(1, math.ceil(count / 6))
        self.pointPage = math.min(pages, math.max(1, self.pointPage or 1))
        self.pointPages = pages
        self.pointFirst:SetEnabled(self.pointPage > 1); self.pointLast:SetEnabled(self.pointPage < pages)
        first = (self.pointPage - 1) * 6 + 1
        self.pointPrevious:SetEnabled(self.pointPage > 1); self.pointNext:SetEnabled(self.pointPage < pages)
        self.pointRange:SetText("Points " .. first .. "–" .. math.min(first + 5, count) .. " of " .. count)
    end
    for index = first, math.min(first + 5, #full.sequence) do
        local step = full.sequence[index]
        local entry = self.model.nodes[step.node].entries[step.entry]
        local row = self.steps[index - first + 1]
        local selected = leveling and index + 9 == level
        row.position:SetText(tostring(leveling and index + 9 or index))
        row.icon:SetTexture(entry.icon)
        row.talent:SetText(entry.name)
        row.rank:SetText(step.rank .. "/" .. entry.max)
        row.highlight:SetShown(selected == true)
        row.position:SetTextColor(unpack(selected and {1, 0.82, 0.38} or Suite.Theme.secondary))
        row:Show()
    end
    local milestone = level == 60 and "Level 60  ·  Full leveling path" or "No further single-rank milestones."
    for index, step in ipairs(full.sequence) do
        local entry = self.model.nodes[step.node].entries[step.entry]
        if index + 9 > level and entry.max == 1 then
            milestone = "Level " .. (index + 9) .. " milestone  ·  " .. entry.name; break
        end
    end
    self.starterMilestone:SetText(leveling and milestone or TreeTotals(self.model, full))
end

function Planner:CloseStarterPanel()
    if InCombatLockdown() then return end
    if self.starterLevelInput then self.starterLevelInput:ClearFocus() end
    if self.starterSource then self.starterSource:ClearFocus() end
    if self.starterPanel then self.starterPanel:Hide() end
    if self.presetPicker then self.presetPicker:Hide() end
end

function Planner:OpenStarterPanel()
    if not self:Ready() then return end
    self:StopGuide(); self:CloseNotes(); self:CloseOrder()
    if not self.starterPanel then
        local frame = CreateFrame("Frame", nil, self.panel, "BackdropTemplate"); self.starterPanel = frame
        frame:SetAllPoints(self.panel); frame:SetFrameLevel(self.panel:GetFrameLevel() + 25)
        frame:EnableMouse(true); Suite.Theme:Panel(frame)
        self.starterTitle = Label(frame, 16, 16, -10, "", 300); self.starterTitle:SetHeight(38)
        self.starterTiming = Label(frame, 12, 16, -50, "", 300)
        local previousLevel = Button(frame, 16, -76, 48, "<", function() self:ChooseStarterLevel(math.max(1, (self.starterLevel or 60) - 1)) end)
        self.starterLevelInput = Input(frame, 168, -76, 48, 2)
        local levelLabel = Label(frame, 13, 112, -80, "Level", 50)
        self.starterLevelInput:SetScript("OnEnterPressed", function(box)
            local text = box:GetText()
            if Suite.IsReadable(text) and type(text) == "string" then self:ChooseStarterLevel(tonumber(text)) end
            box:ClearFocus()
        end)
        local nextLevel = Button(frame, 268, -76, 48, ">", function() self:ChooseStarterLevel(math.min(60, (self.starterLevel or 1) + 1)) end)
        self.previousLevel, self.nextLevel = previousLevel, nextLevel
        self.starterLevelInput:SetScript("OnEditFocusLost", function(box)
            box:SetText(tostring(self.starterLevel or 60))
        end)
        local myLevel = Button(frame, 16, -111, 145, "My level", function()
            local level = self:Budget()
            if Suite.IsReadable(level) and type(level) == "number" then self:ChooseStarterLevel(math.max(1, math.min(60, level))) end
        end)
        local fullBuild = Button(frame, 171, -111, 145, "Full build", function() self:ChooseStarterLevel(60) end)
        self.starterLevelControls = {previousLevel, self.starterLevelInput, levelLabel, nextLevel, myLevel, fullBuild}
        self.allocation = Label(frame, 12, 16, -81, "", 300)
        self.stepHeading = Label(frame, 12, 16, -152, "", 52)
        Label(frame, 12, 72, -152, "Talent", 180)
        Label(frame, 12, 263, -152, "Rank", 50):SetJustifyH("RIGHT")
        self.scheduleError = Label(frame, 13, 16, -183, "", 300); self.scheduleError:SetHeight(140)
        self.steps = {}
        for i = 1, 6 do
            local row = CreateFrame("Frame", nil, frame)
            row:SetSize(300, 32); row:SetPoint("TOPLEFT", 16, -174 - (i - 1) * 32)
            row.highlight = row:CreateTexture(nil, "BACKGROUND"); row.highlight:SetAllPoints()
            row.highlight:SetColorTexture(0.19, 0.45, 0.58, 0.38)
            row.position = Label(row, 13, 4, -7, "", 32)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(24, 24); row.icon:SetPoint("LEFT", 40, 0)
            row.talent = Label(row, 13, 72, 0, "", 183); row.talent:SetHeight(32)
            row.rank = Label(row, 13, 256, -7, "", 40); row.rank:SetJustifyH("RIGHT")
            self.steps[i] = row
        end
        self.pointFirst = Button(frame, 16, -111, 50, "First", function()
            self.pointPage = 1; self:RenderStarterPanel()
        end)
        self.pointLast = Button(frame, 266, -111, 50, "Last", function()
            self.pointPage = self.pointPages; self:RenderStarterPanel()
        end)
        self.pointPrevious = Button(frame, 70, -111, 28, "<", function()
            self.pointPage = self.pointPage - 1; self:RenderStarterPanel()
        end)
        self.pointNext = Button(frame, 234, -111, 28, ">", function()
            self.pointPage = self.pointPage + 1; self:RenderStarterPanel()
        end)
        self.pointRange = Label(frame, 13, 98, -115, "", 136); self.pointRange:SetJustifyH("CENTER")
        self.pointWheel = Suite.Theme:PageWheel(frame, self.steps, self.pointPrevious, self.pointNext)
        self.levelWheel = Suite.Theme:PageWheel(frame, self.steps, previousLevel, nextLevel)
        self.starterMilestone = Label(frame, 14, 16, -372, "", 300); self.starterMilestone:SetHeight(38)
        self.starterDetails = Label(frame, 12, 16, -416, "", 300); self.starterDetails:SetHeight(48)
        Button(frame, 16, -572, 300, "Choose another build", function()
            local data = self:PresetData(self.presetID)
            self:OpenPresetPicker(data and data.kind == "Leveling" and "Leveling" or "Endgame")
        end)
        Label(frame, 12, 16, -469, "Icy Veins guide  ·  Click to select the URL", 300)
        self.starterSource = Input(frame, 16, -491, 300, 256)
        self.starterSource:SetScript("OnMouseUp", function(box) box:HighlightText() end)
        self.starterSource:SetScript("OnEditFocusLost", function(box)
            local data = self:PresetData(self.presetID)
            box:SetText(data and data.source or ""); box:SetCursorPosition(0)
        end)
        self.starterLearn = Button(frame, 16, -530, 145, "Learn this build", function() self:StartGuide() end)
        Suite.Theme:StyleAction(self.starterLearn, "primary")
        self.starterCustomize = Button(frame, 171, -530, 145, "Customize a copy", function() self:CustomizeStarter() end)
        self.starterLearn:SetHeight(32); self.starterCustomize:SetHeight(32)
        Button(frame, 16, -612, 300, "Back to my builds", function()
            self:StopGuide(); self.starter, self.preview = false, false; frame:Hide(); self:Render()
        end)
    end
    local level = self:Budget()
    if not self.starter then self.starterLevel = type(level) == "number" and math.max(1, math.min(60, level)) or 10 end
    self.starter, self.preview, self.expanded = true, true, true
    self.pointPage = 1
    self:RememberFullBuild()
    self.notice = nil; self.starterPanel:Show(); self:Render(); self:RenderStarterPanel()
end

function Planner:ShowGuideInstruction(step, message, reference)
    if InCombatLockdown() or not self:Ready() then return end
    if not self.guideInstruction then
        local frame = CreateFrame("Frame", nil, self.root, "BackdropTemplate")
        self.guideInstruction = frame; frame:SetFrameLevel(3002)
        frame:EnableMouse(false); frame:EnableMouseWheel(false)
        frame:SetPoint("TOPLEFT", self.model.host.ClassBackground, "TOPLEFT", 12, -4)
        frame:SetSize(700, 38); Surface(frame)
        frame.caption = Label(frame, 12, 8, -5, "", 684); frame.caption:SetHeight(30)
    end
    local instruction = message or "Choose a saved build."
    if step then
        instruction = "Click the gold-outlined talent: " .. self.model.nodes[step.node].entries[step.entry].name
            .. " (rank " .. step.rank .. ").\nThen click the game's Apply Changes button below the tree."
    elseif not reference and self.model.staged then
        instruction = "Talent selected. Click Apply Changes below the tree to confirm, or undo the pending changes."
    end
    self.guideInstruction:SetHeight(38); self.guideInstruction.caption:SetHeight(30)
    self.guideInstruction.caption:SetText(instruction); self.guideInstruction:Show()
end
function Planner:RenderGuideMarks(reference, nextStep, checkedOrder)
    if InCombatLockdown() or not self:Ready() then return end
    local comparison = self:GuideComparison(reference)
    local host = self.model.host
    if not comparison or type(host.GetTalentButtonByNodeID) ~= "function" then return end
    -- Fall back to the earliest missing point in the reference order even when
    -- live guidance pauses for a mismatch or no points. This does not enable learning.
    if not nextStep then
        local build = reference or self:Current()
        if checkedOrder and Suite.CountActivity then Suite.CountActivity("talentOrderReuse") end
        local order = checkedOrder or build and (build.starter and self:CleanOrder(build.sequence)
            or self:ValidateOrder(build.ranks, build.sequence) or self:BuildSequence(build.ranks, build.sequence))
        for _, step in ipairs(order or {}) do
            local value = comparison[step.node]
            if value and value.kind == "planned" then
                local actual = self.model.native[step.node]
                if not actual or actual.rank < step.rank then nextStep = step; break end
            end
        end
    end
    self.guideMarks = self.guideMarks or {}
    for id, value in pairs(comparison) do
        local ok, native = pcall(host.GetTalentButtonByNodeID, host, id)
        if ok and Accessible(native) then
            local shown = native:IsShown()
            if Suite.IsReadable(shown) and shown == true then
                local mark = self.guideMarks[id]
                if not mark then
                    mark = CreateFrame("Frame", nil, self.root, "BackdropTemplate")
                    self.guideMarks[id] = mark
                    mark:SetFrameLevel(3002); mark:EnableMouse(false); mark:EnableMouseWheel(false)
                    -- Native rows leave 20 UI units between adjacent icons.
                    mark:SetSize(18, 16); Surface(mark)
                    Suite.Theme:Backdrop(mark, 1, {r=0.7,g=0.72,b=0.75})
                    -- Leave room for the outline when measuring rank text.
                    mark.caption = Label(mark, 11, 0, 0, "", 24)
                    mark.caption:ClearAllPoints(); mark.caption:SetPoint("CENTER", mark, "CENTER", 0, 0)
                    mark.caption:SetWordWrap(false)
                    mark.caption:SetJustifyH("CENTER"); Suite.Theme:HUDText(mark.caption, 11)
                end
                local r, g, b = 1, 0.3, 0.25
                if value.kind == "complete" or (value.kind == "planned" and nextStep and nextStep.node == id) then
                    r, g, b = 0.4, 0.9, 0.55
                end
                mark.pass = self.guidePass
                if mark.anchor ~= native then
                    mark:ClearAllPoints(); mark:SetPoint("TOPLEFT", native, "TOPRIGHT", 1, 0)
                    mark.anchor = native
                end
                if mark.text ~= value.text or mark.red ~= r then
                    mark.caption:SetText(value.text); mark.caption:SetTextColor(r, g, b)
                    mark.text, mark.red = value.text, r
                elseif Suite.CountActivity then Suite.CountActivity("talentMarkReuse") end
                if not mark:IsShown() then mark:Show() end
            end
        end
    end
end

function Planner:HighlightGuide(step, caption)
    if InCombatLockdown() or not self:Ready() then return end
    local host = self.model.host
    if type(host.GetTalentButtonByNodeID) ~= "function" then return end
    local ok, native = pcall(host.GetTalentButtonByNodeID, host, step.node)
    if not ok or not Accessible(native) then return end
    local shown = native:IsShown()
    if not Suite.IsReadable(shown) or shown ~= true then return end
    if not self.guideHighlight then
        local frame = CreateFrame("Frame", nil, self.root, "BackdropTemplate"); self.guideHighlight = frame
        -- Rank badges sit above the outline where their corners overlap.
        frame:SetFrameLevel(3001); frame:EnableMouse(false); frame:EnableMouseWheel(false)
        frame:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
        Suite.Theme:Backdrop(frame, 1, {r=1,g=0.78,b=0.25})
        frame.label = Label(frame, 10, 0, 0, "NEXT", 50)
        frame.label:ClearAllPoints(); frame.label:SetPoint("BOTTOM", frame, "TOP", 0, 2)
        frame.label:SetJustifyH("CENTER"); Suite.Theme:HUDText(frame.label, 10)
        frame.label:SetTextColor(1, 0.78, 0.25)
    end
    self.guideHighlight:ClearAllPoints()
    self.guideHighlight.label:SetText(caption or "NEXT")
    self.guideHighlight:SetPoint("TOPLEFT", native, "TOPLEFT", -5, 5)
    self.guideHighlight:SetPoint("BOTTOMRIGHT", native, "BOTTOMRIGHT", 5, -5)
    self.guideHighlight:Show()
end

function Planner:CloseOrder()
    if InCombatLockdown() then return end
    if self.orderFrame then self.orderFrame:Hide() end
    self.orderBuild, self.orderDraft = nil, nil
end
function Planner:RenderOrder()
    if not self:Ready() or not self.orderDraft or self.orderBuild ~= self:Current() then return end
    local pages = math.max(1, math.ceil(#self.orderDraft / 10))
    self.orderPage = math.min(self.orderPage or 1, pages)
    local first = (self.orderPage - 1) * 10 + 1
    if self.orderSelected and (self.orderSelected < first or self.orderSelected >= first + 10) then
        self.orderSelected = nil
        self.orderStatus:SetText("Select a point on this page to move it.")
    end
    self.orderPageText:SetText(#self.orderDraft == 0 and "No points planned" or
        "Points " .. first .. "–" .. math.min(first + 9, #self.orderDraft) .. " of " .. #self.orderDraft)
    self.orderPrevious:SetEnabled(self.orderPage > 1); self.orderNext:SetEnabled(self.orderPage < pages)
    for index, row in ipairs(self.orderRows) do
        local position = (self.orderPage - 1) * 10 + index
        local step = self.orderDraft[position]; row:SetShown(step ~= nil)
        if step then
            local entry = self.model.nodes[step.node].entries[step.entry]
            Suite.Theme:StyleAction(row, "normal", position == self.orderSelected)
            row.position:SetText(tostring(position))
            row.icon:SetTexture(entry.icon)
            row.caption:SetText(entry.name)
            row.rank:SetText(step.rank .. "/" .. entry.max)
        end
    end
    self.orderUp:SetEnabled(self.orderSelected ~= nil and self.orderSelected > 1)
    self.orderDown:SetEnabled(self.orderSelected ~= nil and self.orderSelected < #self.orderDraft)
end
function Planner:MoveOrder(delta)
    if not self:Ready() or self.orderBuild ~= self:Current() or not self.orderSelected then return end
    local target = self.orderSelected + delta
    if target < 1 or target > #self.orderDraft then return end
    local order = Suite.Copy(self.orderDraft)
    order[target], order[self.orderSelected] = order[self.orderSelected], order[target]
    local clean, reason = self:ValidateOrder(self:Current().ranks, order)
    if not clean then self.orderStatus:SetText(reason); return end
    self.orderDraft, self.orderSelected = clean, target
    self.orderPage = math.ceil(target / 10); self.orderStatus:SetText("Point " .. target .. " selected. Choose Save order to keep your changes."); self:RenderOrder()
end
function Planner:OpenOrder()
    if not self:Ready() or self.starter or not self:Current() then return end
    local order = self:Sequence(self:Current())
    if not order then self:Message("Resolve this draft's requirements before editing its order."); return end
    self:CloseImport()
    self:CloseNotes()
    if not self.orderFrame then
        local frame = CreateFrame("Frame", nil, self.panel, "BackdropTemplate"); self.orderFrame = frame
        frame:SetAllPoints(self.panel); frame:SetFrameLevel(self.panel:GetFrameLevel() + 20)
        Suite.Theme:Panel(frame); frame:EnableMouse(true)
        Label(frame, 17, 14, -16, "Leveling order")
        self.orderTitle = Label(frame, 13, 14, -42, "", 304)
        self.orderTitle:SetWordWrap(false)
        Label(frame, 12, 18, -76, "Point", 42)
        Label(frame, 12, 80, -76, "Talent", 176)
        Label(frame, 12, 262, -76, "Rank", 50):SetJustifyH("RIGHT")
        self.orderRows = {}
        for index = 1, 10 do
            local row = Button(frame, 14, -100 - (index - 1) * 29, 304, "", function()
                self.orderSelected = (self.orderPage - 1) * 10 + index
                self.orderStatus:SetText("Move this point earlier or later. Ranks and prerequisites must stay in order.")
                self:RenderOrder()
            end)
            row.position = Label(row, 13, 5, -4, "", 32)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT", 37, 0)
            row.caption:ClearAllPoints(); row.caption:SetPoint("LEFT", 66, 0)
            row.caption:SetSize(191, 24); row.caption:SetJustifyH("LEFT")
            row.rank = Label(row, 13, 258, -4, "", 40); row.rank:SetJustifyH("RIGHT")
            self.orderRows[index] = row
        end
        self.orderPrevious = Button(frame, 14, -404, 56, "<", function() self.orderPage = math.max(1, self.orderPage - 1); self:RenderOrder() end)
        self.orderPageText = Label(frame, 13, 82, -408, "", 168); self.orderPageText:SetJustifyH("CENTER")
        self.orderNext = Button(frame, 262, -404, 56, ">", function() self.orderPage = self.orderPage + 1; self:RenderOrder() end)
        Suite.Theme:PageWheel(frame, self.orderRows, self.orderPrevious, self.orderNext, self.orderNext)
        self.orderUp = Button(frame, 14, -442, 148, "Move earlier", function() self:MoveOrder(-1) end)
        self.orderDown = Button(frame, 170, -442, 148, "Move later", function() self:MoveOrder(1) end)
        Button(frame, 14, -480, 304, "Generate order", function()
            if not self:Ready() or self.orderBuild ~= self:Current() then return end
            local generated = self:BuildSequence(self:Current().ranks)
            if generated then
                self.orderDraft, self.orderPage, self.orderSelected = generated, 1, nil
                self.orderStatus:SetText("Generated a new order. Choose Save order to keep it or Cancel to discard it.")
                self:RenderOrder()
            end
        end)
        self.orderStatus = Label(frame, 12, 14, -514, "", 304); self.orderStatus:SetHeight(46)
        self.orderSave = Button(frame, 14, -578, 148, "Save order", function()
            if self.orderBuild == self:Current() then
                if self:SaveOrder(self.orderDraft) then self:CloseOrder()
                else self.orderStatus:SetText(self.notice or "Unable to save this order.") end
            end
        end)
        Suite.Theme:StyleAction(self.orderSave, "primary")
        self.orderCancel = Button(frame, 170, -578, 148, "Cancel", function() self:CloseOrder() end)
    end
    self.orderBuild, self.orderDraft, self.orderPage, self.orderSelected = self:Current(), Suite.Copy(order), 1, nil
    self.orderTitle:SetText(self.orderBuild.name)
    self.orderStatus:SetText(#order == 0 and "Add points to your draft before arranging them." or "Select a point to move it. This only changes your draft.")
    self:RenderOrder(); self.orderFrame:Show()
end

local function ConfigurePlanText(scroll)
    -- InputScrollFrameTemplate draws its scrollbar inside the right edge.
    local edit = scroll.EditBox
    edit:SetWidth(262); Suite.Theme:Font(edit, 13)
    local function wheel(_, delta)
        local offset = scroll:GetVerticalScroll() - delta * 39
        scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange(), offset)))
    end
    scroll:EnableMouseWheel(true); scroll:SetScript("OnMouseWheel", wheel)
    edit:EnableMouseWheel(true); edit:SetScript("OnMouseWheel", wheel)
end

function Planner:CloseImport()
    self.importCode, self.importText, self.importOwner = nil, nil, nil
    self.importContext, self.importTree, self.importHash, self.importClass = nil, nil, nil, nil
    if self.importEdit then self.importEdit:ClearFocus(); self.importEdit:SetText("") end
    if self.importFrame and not InCombatLockdown() then self.importFrame:Hide() end
end

function Planner:OpenImport()
    if not self:Ready() or not self.panel or not self.expanded then return end
    local text = self.code:GetText()
    local plan, reason = self:DecodeImport(text)
    if not plan then self:CloseImport(); self:Message(reason); return end
    self:CloseNotes(); self:CloseOrder()
    if not self.importFrame then
        local frame = CreateFrame("Frame", nil, self.panel, "BackdropTemplate"); self.importFrame = frame
        frame:SetAllPoints(self.panel); frame:SetFrameLevel(self.panel:GetFrameLevel() + 20)
        Suite.Theme:Panel(frame); frame:EnableMouse(true)
        Label(frame, 17, 14, -16, "Review talent plan")
        self.importTitle = Label(frame, 14, 14, -46, "", 304); self.importTitle:SetWordWrap(false)
        self.importSummary = Label(frame, 12, 14, -74, "", 304); self.importSummary:SetHeight(64)
        local scroll = CreateFrame("ScrollFrame", nil, frame, "InputScrollFrameTemplate")
        self.importScroll, self.importEdit = scroll, scroll.EditBox
        scroll:SetPoint("TOPLEFT", 14, -148); scroll:SetPoint("BOTTOMRIGHT", -34, 126)
        if scroll.CharCount then scroll.CharCount:Hide() end
        local edit = self.importEdit
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetMaxLetters(0)
        ConfigurePlanText(scroll)
        edit:HookScript("OnTextChanged", function(box, user) if user then box:SetText(self.importText or "") end end)
        edit:SetScript("OnEscapePressed", function() self:CloseImport() end)
        self.importConfirm = Button(frame, 14, -550, 148, "Import as new", function()
            if not self:Ready() or not self.importCode or self.importOwner ~= self:Current()
                or self.importContext ~= self.model.config or self.importTree ~= self.model.tree
                or self.importHash ~= self.model.hash or self.importClass ~= self.model.class then self:CloseImport(); return end
            -- Reparse the reviewed code, not mutable preview widgets or a newer
            -- paste. New rechecks library capacity and current-level rules.
            if self:Import(self.importCode) then self:CloseImport()
            else self.importStatus:SetText(self.notice or "Unable to import this plan.") end
        end)
        self.importCancel = Button(frame, 170, -550, 148, "Cancel", function() self:CloseImport() end)
        self.importConfirm:SetFrameLevel(edit:GetFrameLevel() + 2)
        self.importCancel:SetFrameLevel(edit:GetFrameLevel() + 2)
        Suite.Theme:StyleAction(self.importConfirm, "primary")
        self.importStatus = Label(frame, 12, 14, -593, "", 304); self.importStatus:SetHeight(48)
        frame:SetScript("OnHide", function()
            self.importCode, self.importText, self.importOwner = nil, nil, nil
            self.importContext, self.importTree, self.importHash, self.importClass = nil, nil, nil, nil
            edit:ClearFocus(); edit:SetText("")
        end)
    end
    local lines = { "Build: " .. plan.name, "", "Notes", plan.notes ~= "" and plan.notes or "(No notes)", "", "Point order" }
    for index, step in ipairs(plan.sequence) do
        local entry = self.model.nodes[step.node].entries[step.entry]
        lines[#lines + 1] = index .. ". " .. entry.name .. "  " .. step.rank .. "/" .. entry.max
    end
    if #plan.sequence == 0 then lines[#lines + 1] = "(Empty plan)" end
    self.importCode, self.importText, self.importOwner = text, table.concat(lines, "\n"), self:Current()
    self.importContext, self.importTree, self.importHash, self.importClass = self.model.config, self.model.tree, self.model.hash, self.model.class
    self.importTitle:SetText(plan.name)
    self.importSummary:SetText(#plan.sequence .. " planned points. Creates a separate saved draft.\n"
        .. (plan.version == 1 and "Legacy code: generated order, no notes." or "Includes the shared point order and notes."))
    local analysis = self:Analyze(plan.ranks, self:RulesEnabled())
    self.importStatus:SetText(analysis.valid and "No talent points are learned. Notes are included when you share this plan."
        or "To import the full plan, turn off Limit to current level or resolve its requirements.")
    self.importEdit:SetText(self.importText); self.importEdit:SetCursorPosition(0)
    self.importFrame:Show(); self.importScroll:SetVerticalScroll(0)
end

function Planner:CloseNotes()
    if InCombatLockdown() then return end
    if self.notesEdit then self.notesEdit:ClearFocus() end
    if self.notesFrame then self.notesFrame:Hide() end
    self.notesBuild = nil
end
function Planner:OpenNotes()
    if self.starter then return end
    if not self:Ready() or not self:Current() then return end
    self:CloseImport()
    self:CloseOrder()
    if not self.notesFrame then
        local frame = CreateFrame("Frame", nil, self.panel, "BackdropTemplate")
        self.notesFrame = frame; frame:SetAllPoints(self.panel); frame:SetFrameLevel(self.panel:GetFrameLevel() + 20)
        Suite.Theme:Panel(frame); frame:EnableMouse(true)
        Label(frame, 17, 14, -16, "Build notes")
        self.notesTitle = Label(frame, 14, 14, -44, "", 304)
        self.notesTitle:SetWordWrap(false)
        Label(frame, 12, 14, -70, "Up to 512 characters. Exports include these notes.", 304)
        local scroll = CreateFrame("ScrollFrame", nil, frame, "InputScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 14, -100); scroll:SetPoint("BOTTOMRIGHT", -34, 130)
        if scroll.CharCount then scroll.CharCount:Hide() end
        self.notesEdit = scroll.EditBox
        self.notesEdit:SetMultiLine(true); self.notesEdit:SetAutoFocus(false); self.notesEdit:SetMaxLetters(512)
        ConfigurePlanText(scroll)
        self.notesEdit:SetScript("OnEscapePressed", function() self:CloseNotes() end)
        local save = Button(frame, 14, -550, 148, "Save notes", function()
            if self:Ready() and self.notesBuild == self:Current() then
                if self:SetNotes(self.notesEdit:GetText()) then self:CloseNotes()
                else self.notesStatus:SetText(self.notice or "Unable to save these notes.") end
            end
        end)
        local cancel = Button(frame, 170, -550, 148, "Cancel", function() self:CloseNotes() end)
        save:SetFrameLevel(self.notesEdit:GetFrameLevel() + 2); cancel:SetFrameLevel(self.notesEdit:GetFrameLevel() + 2)
        self.notesSave, self.notesCancel = save, cancel
        Suite.Theme:StyleAction(save, "primary")
        self.notesStatus = Label(frame, 12, 14, -593, "", 304); self.notesStatus:SetHeight(46); self.notesStatus:SetJustifyV("TOP")
    end
    self.notesBuild = self:Current(); self.notesTitle:SetText(self.notesBuild.name)
    self.notesStatus:SetText("Save notes to keep your changes. Cancel leaves the original notes intact.")
    self.notesEdit:SetText(self.notesBuild.notes); self.notesFrame:Show(); self.notesEdit:SetFocus()
end

function Planner:RenderNode(id, node, draft, level, budget)
    local host = self.model.host
    if type(host.GetTalentButtonByNodeID) ~= "function" then return end
    local ok, nativeButton = pcall(host.GetTalentButtonByNodeID, host, id)
    if not ok or not Accessible(nativeButton) then return end
    local shownOK, shown = pcall(nativeButton.IsShown, nativeButton)
    if not shownOK or not Suite.IsReadable(shown) or shown ~= true then return end
    local button = self.buttons[id]
    if not button then
        button = CreateFrame("Button", nil, self.overlay, "BackdropTemplate")
        self.buttons[id] = button; button.nodeID = id
        Surface(button); button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetPoint("TOPLEFT", 3, -3); button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
        button.rank = Label(button, 11, 0, -24, "", 40); button.rank:SetJustifyH("CENTER")
        button.rank:ClearAllPoints(); button.rank:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
        Suite.Theme:HUDText(button.rank, 11)
        button:SetScript("OnClick", function(_, mouse)
            if InCombatLockdown() then return end
            self:Change(id, mouse == "RightButton" and -1 or 1, mouse == "LeftButton" and IsShiftKeyDown())
        end)
        button:SetScript("OnEnter", function() self:Tooltip(button) end)
        button:SetScript("OnLeave", function()
            if self.tooltipOwner == button and GameTooltip then GameTooltip:Hide(); self.tooltipOwner = nil end
        end)
    end
    button:ClearAllPoints(); button:SetAllPoints(nativeButton)
    local entry = node.entries[draft and draft.entry or node.order[1]]
    button.icon:SetTexture(entry.icon)
    button.icon:SetDesaturated(not draft)
    button.rank:SetText((draft and draft.rank or 0) .. "/" .. entry.max)
    -- Draft spending controls icon color; live allocations do not mark an empty
    -- draft. Availability uses the reconstructed draft, never native isAvailable.
    local r, g, b = 0.55, 0.65, 0.7
    if draft then r, g, b = 0.41, 0.84, 0.75 end
    button.rank:SetTextColor(r, g, b)
    local analysis = self.analysis
    local blocked = analysis and analysis.blocked[id]
    local available = analysis and not blocked and (not draft or draft.rank < entry.max)
        and not self:RuleReason(id, draft and draft.entry or node.order[1], analysis.state, level, self:RulesEnabled())
        and (not self:RulesEnabled() or budget ~= nil and analysis.points < budget)
    if draft and blocked then
        r, g, b = 1, 0.33, 0.3
        button.rank:SetTextColor(r, g, b)
    elseif available then
        r, g, b = 1, 0.62, 0.2
    end
    Suite.Theme:Backdrop(button, 1, { r = r, g = g, b = b })
    button:Show()
end

function Planner:RenderConnections(build)
    -- These are owned overlays. Blizzard retains every original label/edge and
    -- immediately regains the complete native view when the draft is dismissed.
    local headers = self.model.host.treeHeaders
    if Suite.IsReadable(headers) and type(headers) == "table" and #headers <= 8 then
        for index, native in ipairs(headers) do
            local info = Accessible(native) and native.displayInfo
            local group = Suite.IsReadable(info) and type(info) == "table" and info.groupID
            local knownGroup
            if Suite.IsReadable(group) and type(group) == "number" then
                for _, display in ipairs(self.model.groupInfo) do if display.id == group then knownGroup = display; break end end
            end
            local target = knownGroup and native.Text
            if knownGroup and Suite.IsReadable(target) and (type(target) == "table" or type(target) == "userdata") then
                local total = 0
                for id, value in pairs(build.ranks) do
                    for _, member in ipairs(self.model.rules[id].groups) do if member == group then total = total + value.rank; break end end
                end
                local header = self.headers[index]
                if not header then
                    header = CreateFrame("Frame", nil, self.overlay, "BackdropTemplate"); self.headers[index] = header
                    Surface(header); header:SetSize(300, 56); header:SetBackdropColor(0.035, 0.05, 0.065, 1)
                    header.icon = header:CreateTexture(nil, "ARTWORK"); header.icon:SetSize(36, 36)
                    header.icon:SetPoint("LEFT", header, "LEFT", 12, 0)
                    header.name = Label(header, 16, 0, 0, "", 190)
                    header.name:ClearAllPoints(); header.name:SetPoint("LEFT", header, "LEFT", 60, 0); header.name:SetHeight(26)
                    Suite.Theme:HUDText(header.name, 16)
                    header.name:SetTextColor(0.96, 0.97, 0.98); header.name:SetWordWrap(false)
                    header.text = Label(header, 16, 0, 0, "", 40)
                    Suite.Theme:HUDText(header.text, 16); header.text:SetTextColor(0.96, 0.97, 0.98)
                    header.text:SetWordWrap(false)
                    header.text:ClearAllPoints(); header.text:SetPoint("LEFT", header.name, "RIGHT", 10, 0)
                    header.text:SetHeight(26); header.text:SetJustifyH("LEFT")
                end
                -- Cover the entire dim native heading, including its old portrait
                -- counter. The owned name and total share one readable line.
                -- Camelot places the native heading at x=140 in each 400-unit
                -- column. Center our 300-unit box at x=200, leaving 50 per side.
                header:ClearAllPoints(); header:SetPoint("CENTER", native, "CENTER", 60, 0)
                header.name:SetText(knownGroup.name)
                header.text:SetText(tostring(total))
                local totalWidth = math.max(1, header.text:GetUnboundedStringWidth())
                local nameWidth = math.min(math.max(1, 180 - 10 - totalWidth), header.name:GetUnboundedStringWidth())
                header.name:SetWidth(nameWidth); header.text:SetWidth(totalWidth)
                header.name:ClearAllPoints()
                header.name:SetPoint("LEFT", header, "CENTER", -(nameWidth + 10 + totalWidth) / 2, 0)
                local icon = info.icon
                if Suite.IsReadable(icon) and type(icon) == "number" and icon > 0 and icon < 100000000 and icon % 1 == 0 then
                    header.icon:SetTexture(icon); header.icon:Show()
                else header.icon:Hide() end
                header:Show()
            end
        end
    end
    for index, data in ipairs(self.model.edges) do
        local source, target = self.buttons[data.from], self.buttons[data.to]
        local from, to = self.model.rules[data.from], self.model.rules[data.to]
        if source and target and source:IsShown() and target:IsShown() and from.x and to.x then
            local edge = self.edgeFrames[index]
            if not edge then
                edge = CreateFrame("Frame", nil, self.overlay); self.edgeFrames[index] = edge; edge:SetAllPoints(self.overlay)
                edge.mask = edge:CreateLine(nil, "BACKGROUND"); edge.mask:SetThickness(12); edge.mask:SetColorTexture(0.015, 0.025, 0.035, 1)
                edge.line = edge:CreateLine(nil, "ARTWORK"); edge.line:SetThickness(2)
                edge.left = edge:CreateLine(nil, "ARTWORK"); edge.left:SetThickness(2)
                edge.right = edge:CreateLine(nil, "ARTWORK"); edge.right:SetThickness(2)
                -- Talent buttons sit over their connecting strokes.
                for _, button in pairs(self.buttons) do button:SetFrameLevel(edge:GetFrameLevel() + 1) end
            end
            local r, g, b = 0.3, 0.34, 0.37
            local sourceRank, targetRank = build.ranks[data.from], build.ranks[data.to]
            local reachable = self.analysis.state.ranks[data.from] or 0
            local enabled = reachable >= (from.firstRank and 1 or self.model.nodes[data.from].max)
            if data.type == 4 then
                if sourceRank and targetRank then r, g, b = 1, 0.33, 0.3 end
            elseif enabled then r, g, b = 0.41, 0.84, 0.75
            elseif targetRank then r, g, b = 1, 0.33, 0.3 end
            for _, line in ipairs({edge.mask, edge.line}) do
                line:SetStartPoint("CENTER", source); line:SetEndPoint("CENTER", target)
            end
            local dx, dy = to.x - from.x, from.y - to.y
            local length = math.sqrt(dx * dx + dy * dy)
            edge.left:Hide(); edge.right:Hide()
            if length > 0 and data.type ~= 4 then
                local nx, ny = dx / length, dy / length
                for _, spec in ipairs({{edge.left, 1}, {edge.right, -1}}) do
                    local line, side = spec[1], spec[2]
                    line:SetStartPoint("CENTER", target, -nx * 22, -ny * 22)
                    line:SetEndPoint("CENTER", target, -nx * 29 - ny * 4 * side, -ny * 29 + nx * 4 * side)
                    line:SetColorTexture(r, g, b, 1); line:Show()
                end
            end
            edge.line:SetColorTexture(r, g, b, 1); edge:Show()
        end
    end
end
