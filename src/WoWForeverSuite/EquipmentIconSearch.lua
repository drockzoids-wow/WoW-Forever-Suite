local _, Suite = ...
local Search = {}
Suite.EquipmentIconSearch = Search
table.insert(Suite.modules, Search)

local function Matches(popup, query)
    local ids, words = {}, {}
    for label, list in pairs(Suite.EquipmentIconGroups) do
        if label:find(query, 1, true) then
            for id in list:gmatch("%d+") do ids[tonumber(id)] = true end
            for word in label:gmatch("%a+") do words[word] = true end
        end
    end

    local icons, seen = {}, {}
    local count = popup:GetNumIcons()
    if not Suite.IsReadable(count) or type(count) ~= "number" then return icons end
    for index = 1, count do
        local icon = popup:GetIconByIndex(index)
        if Suite.IsReadable(icon) and icon and not seen[icon] then
            seen[icon] = true
            local match = ids[icon] or tostring(icon) == query
            if type(icon) == "string" then
                local name = icon:lower():match("[^\\/]+$") or ""
                match = name:find(query, 1, true)
                if not match then
                    for word in name:gmatch("%a+") do
                        if words[word] then match = true; break end
                    end
                end
            end
            if match then icons[#icons + 1] = icon end
        end
    end
    return icons
end

function Search:Refresh()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    local popup, box = self.popup, self.box
    if not box or not popup:IsShown() or not popup.iconDataProvider then return end
    if InCombatLockdown() then
        Suite.AfterCombat("equipmentIconFilter", function() self:Refresh() end)
        return
    end
    local text = box:GetText()
    if not Suite.IsReadable(text) then return end
    local query = text:lower():match("^%s*(.-)%s*$")
    local grid = popup.IconSelector
    if query == "" then
        if self.original then
            grid:SetSelectionsDataProvider(self.original.get, self.original.count)
            self.original = nil
            popup:ReevaluateSelectedIcon()
            grid:ScrollToSelectedIndex()
        end
        self.empty:Hide()
        return
    end

    -- Only change the grid's view. Blizzard saves from SelectedIconButton.
    if not self.original then
        self.original = { get = grid.getSelectionByIndex, count = grid.getNumSelections }
    end
    local icons = Matches(popup, query)
    local current = popup.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture()
    local selected
    if Suite.IsReadable(current) then
        for index, icon in ipairs(icons) do
            if icon == current then selected = index; break end
        end
    end
    grid:SetSelectionsArray(icons)
    grid:SetSelectedIndex(selected)
    popup:SetSelectedIconText()
    self.empty:SetShown(#icons == 0)
    if #icons > 0 then grid:ScrollToSelectedIndex() end
end

function Search:Attach(popup)
    local border, grid = popup.BorderBox, popup.IconSelector
    if not border or not border.IconTypeDropdown or not border.IconSelectionText or not grid
        or not grid.SetSelectionsArray or not grid.SetSelectionsDataProvider or not grid.ScrollToSelectedIndex
        or not popup.ReevaluateSelectedIcon or not popup.GetNumIcons or not popup.GetIconByIndex then return end
    local box = CreateFrame("EditBox", nil, border, "SearchBoxTemplate")
    self.popup, self.box = popup, box
    box:SetAutoFocus(false)
    box:SetMaxLetters(48)
    box:SetHeight(20)
    box:SetPoint("LEFT", border.IconSelectionText, "RIGHT", 16, 1)
    box:SetPoint("RIGHT", border.IconTypeDropdown, "LEFT", -12, 0)
    self.empty = grid:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.empty:SetPoint("CENTER")
    self.empty:SetText("No matching icons")
    self.empty:Hide()
    box:HookScript("OnTextChanged", function(edit)
        if self.timer then self.timer:Cancel(); self.timer = nil end
        local text = edit:GetText()
        if not Suite.IsReadable(text) then return end
        if text == "" then self:Refresh(); return end
        self.timer = C_Timer.NewTimer(0.12, function()
            self.timer = nil
            self:Refresh()
        end)
    end)
    box:SetScript("OnEscapePressed", function(edit) edit:SetText(""); edit:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(edit) edit:ClearFocus() end)
    popup:HookScript("OnHide", function()
        self.original = nil
        self.empty:Hide()
        box:ClearFocus()
        box:SetText("")
    end)
    -- Native dropdown and cursor drops calculate indices in the unfiltered provider.
    local function remap()
        if self.original then self:Refresh() end
    end
    hooksecurefunc(popup, "ReevaluateSelectedIcon", remap)
    if popup.SetIconFromMouse then hooksecurefunc(popup, "SetIconFromMouse", remap) end
    if popup.UpdateStateFromCursorType then
        hooksecurefunc(popup, "UpdateStateFromCursorType", function()
            box:SetShown(Suite.db.equipmentIconSearch and grid:IsShown())
        end)
    end
end

function Search:Apply()
    Suite.AfterCombat("equipmentIconSearch", function()
        local enabled = Suite.db and Suite.db.equipmentIconSearch == true
        if enabled and not self.box then
            if GearManagerPopupFrame then
                self:Attach(GearManagerPopupFrame)
            elseif not self.loader then
                self.loader = CreateFrame("Frame")
                self.loader:SetScript("OnEvent", function()
                    if GearManagerPopupFrame then self:Apply() end
                end)
            end
        end
        if self.loader then
            if enabled and not GearManagerPopupFrame then self.loader:RegisterEvent("ADDON_LOADED")
            else self.loader:UnregisterAllEvents() end
        end
        if self.box then
            if not enabled then self.box:SetText(""); self.box:ClearFocus() end
            self.box:SetShown(enabled)
        end
    end)
end
