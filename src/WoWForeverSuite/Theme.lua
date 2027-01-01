local addonName, Suite = ...
local Theme = { borders = setmetatable({}, { __mode = "k" }) }
Suite.Theme = Theme
Suite.modules[#Suite.modules + 1] = Theme

-- Text on opaque Suite panels, independent of user-configurable borders.
Theme.background = { 0.035, 0.05, 0.065 }
Theme.sidebar = { 0.055, 0.075, 0.09 }
Theme.row = { 0.082, 0.114, 0.145 }
Theme.hover = { 0.115, 0.17, 0.205 }
Theme.text = { 0.94, 0.96, 0.98 }
Theme.active = { 0.055, 0.24, 0.255 }
Theme.accent = { 0.41, 0.84, 0.75 }
Theme.secondary = { 0.72, 0.80, 0.86 }
Theme.heading = { 0.59, 0.83, 1 }

local fontRoot = "Interface\\AddOns\\" .. addonName .. "\\Media\\Lato\\Lato-"
local regular, bold = fontRoot .. "Regular.ttf", fontRoot .. "Bold.ttf"
local locale = GetLocale and GetLocale()
local nativeFont = locale == "zhCN" or locale == "zhTW" or locale == "koKR"

-- Only Suite-owned text uses the bundled faces. Keep native glyph coverage
-- on CJK clients and fall back if the addon was updated without its media.
function Theme:Font(widget, size, strong, flags)
    flags = flags or ""
    local face = (strong == true or strong == nil and size >= 13) and bold or regular
    if nativeFont or not widget:SetFont(face, size, flags) then
        widget:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, flags)
    end
end

-- Over the game world and icon art, retain contrast without a panel behind the label.
function Theme:HUDText(widget, size)
    self:Font(widget, size, true, "OUTLINE")
end

function Theme:PanelLabel(label, size)
    size = math.max(11, size or 12)
    self:Font(label, size)
    label:SetHeight(size + 5)
    if size >= 16 then label:SetTextColor(unpack(self.heading))
    elseif size < 12 then label:SetTextColor(unpack(self.secondary))
    else label:SetTextColor(0.93, 0.96, 1) end
end

-- Tracks supplement the numeric label and disappear for missing or invalid data.
function Theme:Progress(parent, width, top)
    local track = CreateFrame("Frame", nil, parent)
    track:SetSize(width, 3); track:SetPoint("TOPLEFT", 0, -top)
    local base = track:CreateTexture(nil, "BACKGROUND")
    base:SetAllPoints(); base:SetColorTexture(0.17, 0.24, 0.29, 1)
    local fill = track:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT"); fill:SetHeight(3); fill:SetColorTexture(unpack(self.accent))
    function track:Update(value, maximum)
        local known = Suite.IsReadable(value) and Suite.IsReadable(maximum)
            and type(value) == "number" and type(maximum) == "number"
            and value >= 0 and value <= maximum and maximum > 0 and maximum < math.huge
        self:SetShown(known)
        if not known then return end
        fill:SetShown(value > 0)
        if value > 0 then fill:SetWidth(math.max(1, width * (value / maximum))) end
    end
    track:Hide()
    return track
end

-- Measure recycled labels without their previous height constraint.
function Theme:FitWrappedLabel(label)
    label:SetHeight(0)
    local measured = label:GetStringHeight()
    local height = 18
    if Suite.IsReadable(measured) and type(measured) == "number" and measured > 0 and measured < math.huge then
        height = math.ceil(measured) + 2
    end
    label:SetHeight(height)
    return height
end

local teal = { r = Theme.accent[1], g = Theme.accent[2], b = Theme.accent[3] }

-- Route wheel input on Suite-owned frames, retaining nested controls' own
-- scrolling/resizing behavior. Leave click and keyboard input unchanged.
function Theme:RouteWheel(frame, inherited, pageScroll)
    if InCombatLockdown() or not frame or not frame.GetScript then return end
    -- A settings page owns wheel gestures over its controls. Genuine nested
    -- scroll views retain their own wheel route and remain independent.
    local kind = frame.GetObjectType and frame:GetObjectType()
    if pageScroll and (frame.suiteOwnsWheel or kind == "ScrollFrame" or kind == "Slider" and frame:GetScript("OnMouseWheel")) then
        self:RouteWheel(frame)
        return
    end
    local handler = pageScroll and inherited or frame:GetScript("OnMouseWheel") or inherited
    if handler and frame.EnableMouseWheel then
        frame:EnableMouseWheel(true)
        if pageScroll or not frame:GetScript("OnMouseWheel") then frame:SetScript("OnMouseWheel", handler) end
    end
    if frame.GetChildren then
        local forward = handler and function(_, ...) handler(frame, ...) end or nil
        for _, child in ipairs({ frame:GetChildren() }) do self:RouteWheel(child, forward, pageScroll) end
    end
end

function Theme:PageWheel(parent, rows, previous, following, bottom)
    if InCombatLockdown() or not rows[1] then return end
    local function Wheel(_, delta)
        if InCombatLockdown() or not Suite.IsReadable(delta) or type(delta) ~= "number"
            or delta ~= delta or delta == 0 or math.abs(delta) == math.huge then return end
        local button = delta > 0 and previous or following
        if not button:IsShown() or not button:IsEnabled() then return end
        local click = button:GetScript("OnClick")
        if click then click(button, "LeftButton") end
    end
    local area = CreateFrame("Frame", nil, parent)
    area:SetFrameLevel(parent:GetFrameLevel())
    area:SetPoint("TOPLEFT", rows[1], "TOPLEFT")
    area:SetPoint("TOPRIGHT", rows[1], "TOPRIGHT")
    area:SetPoint("BOTTOMLEFT", bottom or rows[#rows], "BOTTOMLEFT")
    area:EnableMouse(false); area:SetScript("OnMouseWheel", Wheel)
    self:RouteWheel(area, Wheel)
    for _, row in ipairs(rows) do self:RouteWheel(row, Wheel) end
    self:RouteWheel(previous, Wheel); self:RouteWheel(following, Wheel)
    return area
end
local function Channel(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and value >= 0 and value <= 1
end
-- Character and contact rows recycle icons. An unknown class must never
-- retain the previous person's icon or reserve space for an empty square.
function Theme:ClassMark(row, class, x, y, size)
    local coords = Suite.IsReadable(class) and type(class) == "string" and Suite.IsReadable(CLASS_ICON_TCOORDS)
        and type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[class]
    if not Suite.IsReadable(coords) or type(coords) ~= "table" or not Channel(coords[1]) or not Channel(coords[2])
        or not Channel(coords[3]) or not Channel(coords[4]) or coords[1] >= coords[2] or coords[3] >= coords[4] then
        if row.classMark then row.classMark:Hide() end
        return 0
    end
    if not row.classMark then
        row.classMark = row:CreateTexture(nil, "ARTWORK")
        row.classMark:SetSize(size, size); row.classMark:SetPoint("TOPLEFT", x, y)
        row.classMark:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    end
    row.classMark:SetTexCoord(coords[1], coords[2], coords[3], coords[4]); row.classMark:Show()
    return size + 6
end

local function Color(value)
    return Suite.IsReadable(value) and type(value) == "table" and Channel(value.r) and Channel(value.g) and Channel(value.b)
end
local function Mode(value)
    return Suite.IsReadable(value) and type(value) == "string" and (value == "default" or value == "class" or value == "custom")
end

function Theme:Initialize(db)
    local size = db.settingsScale
    if not Suite.IsReadable(size) or type(size) ~= "number" or not (size == 85 or size == 90 or size == 100
        or size == 110 or size == 120 or size == 130) then db.settingsScale = 100 end
    if not Suite.IsReadable(db.settingsDensity) or db.settingsDensity ~= "compact" then db.settingsDensity = "standard" end
    if not Mode(db.borderColorMode) then db.borderColorMode = "default" end
    local color = Color(db.customBorderColor) and db.customBorderColor or teal
    -- Store only ordinary RGB channels; discard unrelated or malformed saved fields.
    db.customBorderColor = { r = color.r, g = color.g, b = color.b }
end

function Theme:RGB(mode)
    local db = Suite.db or Suite.defaults
    if not Mode(mode) then mode = Mode(db.borderColorMode) and db.borderColorMode or "default" end
    local color
    if mode == "custom" then
        color = db.customBorderColor
    elseif mode == "class" and type(UnitClass) == "function" then
        local ok, _, token = pcall(UnitClass, "player")
        if ok and Suite.IsReadable(token) and type(token) == "string" then
            if Suite.IsReadable(C_ClassColor) and type(C_ClassColor) == "table" and type(C_ClassColor.GetClassColor) == "function" then
                local success, result = pcall(C_ClassColor.GetClassColor, token)
                if success and Color(result) then color = result end
            end
            if not color and Suite.IsReadable(RAID_CLASS_COLORS) and type(RAID_CLASS_COLORS) == "table" then
                color = RAID_CLASS_COLORS[token]
            end
        end
    end
    if not Color(color) then color = teal end
    return color.r, color.g, color.b
end

local function Writable(object)
    if not Suite.IsReadable(object) or not object or (type(object) ~= "table" and type(object) ~= "userdata") then return false end
    if type(object.IsForbidden) == "function" then
        local ok, forbidden = pcall(object.IsForbidden, object)
        if not ok or not Suite.IsReadable(forbidden) or forbidden ~= false then return false end
    end
    return true
end

function Theme:Paint(object, style, feedback)
    if not Writable(object) or type(object[style.method]) ~= "function" then return end
    local r, g, b
    if InCombatLockdown() then
        -- Existing flat textures already support cosmetic hover feedback in combat.
        -- Retain their last applied RGB until the queued theme change is safe.
        if not feedback or style.r == nil then return end
        r, g, b = style.r, style.g, style.b
    elseif Color(style.color) then
        r, g, b = style.color.r, style.color.g, style.color.b
    else r, g, b = self:RGB() end
    if style.method == "SetColorTexture" then
        -- A texture can forbid SetTexture independently of IsForbidden, even
        -- after combat ends. Recheck on each paint, including hover feedback.
        local aspect = Enum and Enum.ForbiddenAspect and Enum.ForbiddenAspect.SetTexture
        if aspect and type(object.HasAnyForbiddenAspects) == "function" then
            local ok, blocked = pcall(object.HasAnyForbiddenAspects, object, aspect)
            if not ok or not Suite.IsReadable(blocked) or blocked ~= false then return end
        end
        -- A rejected native write must not abort other borders or queued work.
        if not pcall(object.SetColorTexture, object, r, g, b, style.alpha) then return end
    else
        object[style.method](object, r, g, b, style.alpha)
    end
    style.r, style.g, style.b = r, g, b
end

-- A palette change supersedes individual registrations in either order.
local function FlushBorders()
    local all, dirty = Theme.repaintAll, Theme.dirtyBorders
    Theme.repaintAll, Theme.dirtyBorders = nil, nil
    local count = 0
    for object in pairs(all and Theme.borders or dirty or {}) do
        local style = Theme.borders[object]
        if style then
            Theme:Paint(object, style)
            count = count + 1
        end
    end
    if Suite.CountWork then Suite.CountWork(all and "borderFullPaints" or "borderDirtyPaints", count) end
end

function Theme:Register(object, method, alpha, color)
    if not Writable(object) or type(object[method]) ~= "function" then return end
    local style = self.borders[object]
    if not style then style = {}; self.borders[object] = style end
    style.method, style.alpha = method, Channel(alpha) and alpha or 1
    -- Semantic borders can retain a validated display color through shared theme refreshes.
    style.color = Color(color) and { r = color.r, g = color.g, b = color.b } or nil
    if InCombatLockdown() then
        if method == "SetColorTexture" then self:Paint(object, style, true) end
        if not self.repaintAll then
            self.dirtyBorders = self.dirtyBorders or setmetatable({}, { __mode = "k" })
            self.dirtyBorders[object] = true
        end
        if not Suite.pending.borderTheme then Suite.AfterCombat("borderTheme", FlushBorders) end
    else
        if self.dirtyBorders then self.dirtyBorders[object] = nil end
        self:Paint(object, style)
    end
end

function Theme:Backdrop(object, alpha, color)
    if Writable(object) and object.suiteFlatBorder then
        for _, edge in ipairs(object.suiteFlatBorder) do self:Register(edge, "SetColorTexture", alpha, color) end
    else
        self:Register(object, "SetBackdropBorderColor", alpha, color)
    end
end
function Theme:Texture(object, alpha) self:Register(object, "SetColorTexture", alpha) end
function Theme:Vertex(object, alpha) self:Register(object, "SetVertexColor", alpha) end

local function BorderEdges(frame, thickness)
    local top, bottom, left, right = frame:CreateTexture(nil, "BORDER"), frame:CreateTexture(nil, "BORDER"),
        frame:CreateTexture(nil, "BORDER"), frame:CreateTexture(nil, "BORDER")
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0); top:SetHeight(thickness)
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0); bottom:SetHeight(thickness)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -thickness)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, thickness); left:SetWidth(thickness)
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -thickness)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, thickness); right:SetWidth(thickness)
    return { top, bottom, left, right }
end

-- Flat borders use solid strips above the fill. A little extra thickness
-- keeps the edges visible when the window is fitted at a fractional scale.
function Theme:FlatBackdrop(frame, alpha)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame.suiteFlatBorder = BorderEdges(frame, 1.5)
    for _, edge in ipairs(frame.suiteFlatBorder) do
        if edge.SetRoundLayoutToNearestPixel then edge:SetRoundLayoutToNearestPixel(true) end
    end
    self:Backdrop(frame, alpha)
end

-- For Suite windows and inputs created outside combat. Always reuse existing
-- edge textures when a caller reapplies the surface.
function Theme:Panel(frame, opacity)
    if not frame.suiteFlatBorder then self:FlatBackdrop(frame, 0.85) end
    local color = self.background
    frame:SetBackdropColor(color[1], color[2], color[3], opacity or 1)
end

function Theme:Field(frame)
    if not frame.suiteFlatBorder then self:FlatBackdrop(frame, 0.65) end
    frame:SetBackdropColor(unpack(self.row))
    -- Some fields are containers. Only edit boxes receive focus scripts.
    if not frame.suiteFocusLine and frame.GetObjectType and frame:GetObjectType() == "EditBox" and frame.HookScript then
        local line = frame:CreateTexture(nil, "OVERLAY")
        line:SetPoint("BOTTOMLEFT", 2, 1); line:SetPoint("BOTTOMRIGHT", -2, 1)
        line:SetHeight(2); line:SetColorTexture(unpack(self.accent)); line:Hide()
        frame.suiteFocusLine = line
        frame:HookScript("OnEditFocusGained", function() line:Show() end)
        frame:HookScript("OnEditFocusLost", function() line:Hide() end)
    end
end

-- Bind after the field's own scripts. Use the displayed text, since filters
-- may trim whitespace or update later than the edit box.
function Theme:SearchHint(box, hint)
    local focused = false
    local function Update()
        local value = box:GetText()
        hint:SetShown(not focused and Suite.IsReadable(value) and (value == nil or value == ""))
    end
    box:HookScript("OnEditFocusGained", function() focused = true; hint:Hide() end)
    box:HookScript("OnEditFocusLost", function() focused = false; Update() end)
    box:HookScript("OnTextChanged", Update)
    Update()
end

-- Buff icons resize independently in combat. Flat strips avoid the separate
-- one-pixel corner pieces and UV tiling of a WHITE8X8 nine-slice edge.
function Theme:BuffIconBorder(frame, alpha)
    if not frame.buffIconEdges then frame.buffIconEdges = BorderEdges(frame, 1) end
    for _, edge in ipairs(frame.buffIconEdges) do self:Texture(edge, alpha) end
end

-- Native button states handle hover, press, release and disabling without Lua
-- mouse handlers. Keep existing selection colors, labels and tooltip scripts.
function Theme:ButtonFeedback(button)
    if button.suiteButtonFeedback then return end
    button.suiteButtonFeedback = true
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(); self:Texture(hover, 0.13)
    button:SetHighlightTexture(hover, "BLEND")
    local pressed = button:CreateTexture(nil, "ARTWORK")
    pressed:SetAllPoints(); self:Texture(pressed, 0.24)
    button:SetPushedTexture(pressed, "BLEND")
end

-- Selection and action meaning stay visible with any player border color.
local surfaces = {
    normal = { 0.105, 0.16, 0.21 }, selected = { 0.045, 0.30, 0.31 },
    primary = { 0.10, 0.27, 0.45 }, danger = { 0.35, 0.14, 0.16 },
    filter = { 0.20, 0.18, 0.32 }, disabled = { 0.065, 0.085, 0.105 },
}
local inks = {
    normal = { 0.88, 0.93, 0.98 }, selected = { 0.82, 1, 0.96 },
    primary = { 0.93, 0.97, 1 }, danger = { 1, 0.84, 0.81 }, filter = { 0.91, 0.86, 1 },
}

function Theme:StyleAction(button, role, selected)
    selected = selected == true
    if button.actionRole == role and button.selected == selected then return end
    button.actionRole, button.selected = role, selected
    button.paint()
end

-- Shared action surface. Callers own sizing, placement, selection and actions;
-- native button textures retain hover/press feedback without tooltip handlers.
function Theme:ActionButton(parent, text, width, height, callback)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height or 26)
    self:FlatBackdrop(button, 0.52)
    local label = button:CreateFontString(nil, "OVERLAY")
    self:Font(label, (height or 26) >= 24 and 13 or 12, true)
    label:SetPoint("LEFT", 6, 0); label:SetPoint("RIGHT", -6, 0)
    -- Fixed-width Lato captions can disappear with native automatic height.
    -- Leave room for the glyphs even when the button is hidden during layout.
    label:SetSize(math.max(1, width - 12), math.min(18, height or 26))
    label:SetJustifyV("MIDDLE")
    label:SetJustifyH("CENTER"); label:SetWordWrap(false)
    button.label, button.caption = label, label
    button:SetFontString(label); button:SetText(text or "")
    label:SetText(text or "")
    self:ButtonFeedback(button)
    local mark = button:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("BOTTOMLEFT", 5, 2); mark:SetPoint("BOTTOMRIGHT", -5, 2)
    mark:SetHeight(2); mark:SetColorTexture(0.48, 0.96, 0.85, 1)
    button.selectionMark = mark
    local function Paint()
        local enabled = button:IsEnabled()
        local role = button.selected and "selected" or button.actionRole or "normal"
        local ink = inks[role]
        label:SetTextColor(ink[1], ink[2], ink[3], enabled and 1 or 0.74)
        mark:SetShown(button.selected == true)
        self:Backdrop(button, button.selected and 1 or enabled and 0.52 or 0.28)
        button:SetBackdropColor(unpack(surfaces[enabled and role or "disabled"]))
    end
    button.paint = Paint
    button:SetScript("OnEnable", Paint); button:SetScript("OnDisable", Paint)
    button:SetScript("OnHide", Paint)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function(...)
        if button:IsEnabled() and callback then callback(...) end
    end)
    Paint()
    return button
end

function Theme:DropdownIndicator(button)
    self:StyleAction(button, "filter", button.selected)
    button.label:ClearAllPoints(); button.label:SetPoint("LEFT", 9, 0)
    button.label:SetWidth(button:GetWidth() - 40); button.label:SetJustifyH("LEFT")
    local divider = button:CreateTexture(nil, "ARTWORK")
    divider:SetSize(1, 13); divider:SetPoint("RIGHT", -28, 0)
    divider:SetColorTexture(0.22, 0.43, 0.46, 0.7)
    -- Keep the chevron distinct from the label, including when long names are truncated.
    for side = 1, 2 do
        local line = button:CreateLine(nil, "OVERLAY")
        line:SetThickness(1.5); line:SetColorTexture(0.55, 0.85, 0.81, 1)
        line:SetStartPoint("RIGHT", button, side == 1 and -21 or -13, 2)
        line:SetEndPoint("RIGHT", button, -17, -2)
    end
end

-- Suite checkboxes use the same slate surface, theme border and disabled text
-- as actions. Preserve the native CheckButton checked-state/input semantics.
function Theme:CheckButton(parent)
    local button = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    button:SetSize(24, 24)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(unpack(self.row)); self:Backdrop(button, 0.65)
    local check = button:CreateTexture(nil, "ARTWORK")
    check:SetPoint("TOPLEFT", 5, -5); check:SetPoint("BOTTOMRIGHT", -5, 5)
    self:Texture(check, 1); button:SetCheckedTexture(check)
    self:ButtonFeedback(button)
    local function Paint()
        local enabled = button:IsEnabled()
        self:Backdrop(button, enabled and 0.85 or 0.35)
        check:SetAlpha(enabled and 1 or 0.35)
        if button.label then button.label:SetTextColor(0.88, 0.91, 0.93, enabled and 1 or 0.64) end
    end
    button:SetScript("OnEnable", Paint); button:SetScript("OnDisable", Paint)
    return button
end

-- Suite-owned dismiss/remove controls: a font-independent cross with a quiet,
-- borderless hit target. Callers retain their own placement and action guards.
function Theme:IconButton(parent, caption, callback, destructive, symbol)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(24, 24)
    button:EnableMouse(true); button:RegisterForClicks("LeftButtonUp")
    local wash = button:CreateTexture(nil, "BACKGROUND")
    wash:SetAllPoints(); wash:SetColorTexture(0.41, 0.84, 0.75, 0)
    local strokes = {}
    local icon = symbol == "trash" and {
        { -6, 4, 6, 4 }, { -2, 6, 2, 6 }, { -4, 2, -3, -5 },
        { 4, 2, 3, -5 }, { -3, -5, 3, -5 }, { 0, 2, 0, -3 },
    } or { { -4, 4, 4, -4 }, { -4, -4, 4, 4 } }
    for index, line in ipairs(icon) do
        local stroke = button:CreateLine(nil, "ARTWORK")
        stroke:SetThickness(1.5)
        stroke:SetStartPoint("CENTER", button, line[1], line[2])
        stroke:SetEndPoint("CENTER", button, line[3], line[4])
        strokes[index] = stroke
    end
    local hovered, pressed = false, false
    local function Enabled()
        return not button.IsEnabled or button:IsEnabled()
    end
    local function Paint()
        local active = (hovered or button.pending) and Enabled()
        local r, g, b = 0.55, 0.65, 0.7
        if active then
            if destructive then r, g, b = 1, 0.48, 0.44
            else r, g, b = self:RGB() end
        end
        wash:SetColorTexture(r, g, b, active and (pressed and 0.25 or 0.13) or 0)
        for _, stroke in ipairs(strokes) do
            stroke:SetColorTexture(r, g, b, Enabled() and 1 or 0.35)
        end
    end
    local function HideTooltip()
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end
    local function ShowTooltip()
        if Enabled() and GameTooltip and GameTooltip.SetOwner and GameTooltip.SetText then
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetText(button.pending and "Click again to confirm removal" or caption)
            GameTooltip:Show()
        end
    end
    button:SetScript("OnEnter", function()
        hovered = true; Paint(); ShowTooltip()
    end)
    button:SetScript("OnLeave", function() hovered, pressed = false, false; Paint(); HideTooltip() end)
    button:SetScript("OnMouseDown", function(_, mouse) if mouse == "LeftButton" then pressed = true; Paint() end end)
    button:SetScript("OnMouseUp", function() pressed = false; Paint() end)
    button:SetScript("OnHide", function() hovered, pressed = false, false; Paint(); HideTooltip() end)
    button:SetScript("OnDisable", function() hovered, pressed = false, false; Paint(); HideTooltip() end)
    button:SetScript("OnEnable", Paint)
    button:SetScript("OnClick", callback)
    Paint()
    if symbol == "trash" then
        function button:SetPending(pending)
            if self.pending == pending then return end
            self.pending = pending; Paint()
            if hovered then ShowTooltip() end
        end
    end
    return button
end

function Theme:RemoveButton(parent, caption, callback)
    return self:IconButton(parent, caption, callback, true, "trash")
end

function Theme:Refresh()
    self.repaintAll = true
    Suite.AfterCombat("borderTheme", FlushBorders)
    if Suite.GUI and Suite.GUI.RefreshAppearance then Suite.GUI:RefreshAppearance() end
end

function Theme:Apply()
    local r, g, b = self:RGB()
    if self.r ~= r or self.g ~= g or self.b ~= b then
        self.r, self.g, self.b = r, g, b
        self:Refresh()
    end
end

function Theme:SetMode(mode)
    if not Suite.db or not Mode(mode) then return end
    Suite.db.borderColorMode = mode
    self:Apply()
    if Suite.GUI then Suite.GUI:RefreshAppearance() end
end

function Theme:SetCustom(r, g, b)
    if not Suite.db or not Channel(r) or not Channel(g) or not Channel(b) then return end
    Suite.db.customBorderColor = { r = r, g = g, b = b }
    self:SetMode("custom")
end

function Theme:OpenPicker()
    if not Suite.db then return end
    if InCombatLockdown() then Suite.Print("Choose a custom border color outside combat."); return end
    local picker = ColorPickerFrame
    if not Writable(picker) or type(picker.SetupColorPickerAndShow) ~= "function" or type(picker.GetColorRGB) ~= "function" then
        Suite.Print("The color picker is unavailable on this client."); return
    end
    if type(picker.IsShown) == "function" then
        local ok, shown = pcall(picker.IsShown, picker)
        if not ok or not Suite.IsReadable(shown) or shown ~= false then
            Suite.Print("Finish the open color selection first."); return
        end
    end
    local previousMode, previousColor = Suite.db.borderColorMode, Suite.Copy(Suite.db.customBorderColor)
    local r, g, b = self:RGB()
    local swatch, cancel
    swatch = function()
        if picker.swatchFunc ~= swatch or picker.cancelFunc ~= cancel then return end
        local ok, red, green, blue = pcall(picker.GetColorRGB, picker)
        if ok then self:SetCustom(red, green, blue) end
    end
    cancel = function()
        if picker.swatchFunc ~= swatch or picker.cancelFunc ~= cancel then return end
        Suite.db.customBorderColor = previousColor
        self:SetMode(previousMode)
    end
    picker:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false,
        swatchFunc = swatch, cancelFunc = cancel })
end
