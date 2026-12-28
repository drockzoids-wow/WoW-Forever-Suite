local Suite, equal, Frame, SetCombat = ...
local oldPopup, oldDB, oldPending = GearManagerPopupFrame, Suite.db, Suite.pending
local search = Suite.EquipmentIconSearch
local popup, grid = Frame(), Frame()
local original = { 132535, 135637, 133454, 135637, [[Interface\Icons\INV_Weapon_ShortBlade_02]], { secret = true } }
local source, selected = original, 132535
GearManagerPopupFrame = popup
popup:Show()
popup.iconDataProvider = {}
popup.IconSelector = grid
popup.BorderBox = { IconTypeDropdown = Frame(), IconSelectionText = Frame(),
    SelectedIconArea = { SelectedIconButton = { GetIconTexture = function() return selected end } } }
function popup:GetNumIcons() return #source end
function popup:GetIconByIndex(i) return source[i] end
function popup:SetSelectedIconText() end
function popup:ReevaluateSelectedIcon()
    grid.index = nil
    for i, icon in ipairs(source) do if icon == selected then grid.index = i; return end end
end
function grid:SetSelectionsDataProvider(get, count) self.getSelectionByIndex, self.getNumSelections = get, count end
function grid:SetSelectionsArray(icons)
    self:SetSelectionsDataProvider(function(i) return icons[i] end, function() return #icons end)
end
function grid:SetSelectedIndex(i) self.index = i end
function grid:ScrollToSelectedIndex() assert(self.getNumSelections() > 0) end
grid:SetSelectionsArray(original)
Suite.db, Suite.pending = Suite.InitializeDB(nil), {}
equal(Suite.db.equipmentIconSearch, false, "icon search defaults off")
Suite.db.equipmentIconSearch = true
SetCombat(true); search:Apply()
equal(search.box, nil, "search creation deferred")
SetCombat(false); search:Apply()
local box = search.box
function box:SetText(value) self.text = value; self:OnTextChanged() end
box:SetText("  DAGGer ")
search:Refresh()
equal(grid.getNumSelections(), 3, "short blades and knives, unique and readable")
equal(grid.index, nil, "filtered-out selection has no highlight")
equal(selected, 132535, "filter preserves prior icon")
selected = grid.getSelectionByIndex(2)
equal(selected, 133454, "filtered click resolves the displayed knife")
source = {132535}
popup:ReevaluateSelectedIcon()
equal(grid.getNumSelections(), 0, "dropdown restricts results")
equal(search.empty:IsShown(), true, "empty feedback")
source = original
popup:ReevaluateSelectedIcon()
equal(grid.index, 2, "dropdown remaps filtered selection")
box:OnEscapePressed()
equal(grid.index, 3, "clearing restores native selection")
equal(grid.getNumSelections(), #original, "clearing restores full list")
box:SetText("boots"); search:Refresh()
equal(grid.getNumSelections(), 1, "boots search")
equal(grid.getSelectionByIndex(1), 132535, "boot texture")
Suite.db.equipmentIconSearch = false; search:Apply()
equal(grid.getNumSelections(), #original, "disable restores provider")
equal(box:IsShown(), false, "disabled search hidden")
GearManagerPopupFrame, Suite.db, Suite.pending = oldPopup, oldDB, oldPending
