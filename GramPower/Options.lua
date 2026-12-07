-- Gram Power: /gp settings, laid out like EllesmereUI's options:
-- grey section titles, two columns of rows, dropdowns, sliders with a number box,
-- pill toggles, color squares, and a ⋮ button that pops out extra settings.
local _, ns = ...

local ACCENT, TEXT, MUTED = ns.ACCENT, ns.TEXT, ns.MUTED
local WIN_BG   = { 0.075, 0.078, 0.086 }
local ROW_BG   = { 0.115, 0.118, 0.128 }
local BOX_BG   = { 0.085, 0.088, 0.096 }
local BOX_EDGE = { 0.26, 0.27, 0.29 }
local LINE     = { 1, 1, 1 }
local CIRCLE = "Interface\\AddOns\\GramPower\\Media\\circle"
local PILL = "Interface\\AddOns\\GramPower\\Media\\pill"

-- let round art scale smoothly instead of snapping to whole pixels
local function Smooth(t)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

local panel, content
local refreshers = {}
local openPopup -- the one dropdown list or ⋮ popover that's open

local function CloseOpen()
    if openPopup then openPopup:Hide(); openPopup = nil end
end

local function Watch(w) refreshers[#refreshers + 1] = w; return w end

local function Box(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    ns.Fill(f, BOX_BG, 1)
    ns.Border(f, BOX_EDGE, 1)
    return f
end

local function Round(parent, size, col, layer)
    local t = parent:CreateTexture(nil, layer or "OVERLAY")
    t:SetTexture(CIRCLE, "CLAMP", "CLAMP", "TRILINEAR")
    t:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
    t:SetSize(size, size)
    return Smooth(t)
end

-- little chevron made of two rotated bars
local function Chevron(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(12, 8)
    for i, rot in ipairs({ -0.785, 0.785 }) do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.FLAT)
        t:SetVertexColor(0.75, 0.75, 0.78, 1)
        t:SetSize(7, 1.5)
        t:SetPoint("CENTER", i == 1 and -2.4 or 2.4, 0)
        if t.SetRotation then t:SetRotation(rot) end
    end
    return f
end

-------------------------------------------------------------------------------
-- controls
-------------------------------------------------------------------------------
local function Toggle(parent, get, set)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(36, 18)
    local track = f:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(PILL, "CLAMP", "CLAMP", "TRILINEAR")
    track:SetAllPoints()
    Smooth(track)
    local knob = Round(f, 14, { 0.96, 0.96, 0.98 }, "OVERLAY")
    function f:Refresh()
        self.on = get() and true or false
        local c = self.on and ACCENT or { 0.32, 0.32, 0.35 }
        track:SetVertexColor(c[1], c[2], c[3], 1)
        knob:ClearAllPoints()
        knob:SetPoint(self.on and "RIGHT" or "LEFT", self.on and -2 or 2, 0)
    end
    f:SetScript("OnClick", function(self) set(not self.on); self:Refresh() end)
    f:Refresh()
    return Watch(f)
end

local function Slider(parent, min, max, step, get, set, width)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize((width or 160) + 50, 26)
    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetPoint("LEFT"); s:SetWidth(width or 160); s:SetHeight(16)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = ns.Tex(s, "BACKGROUND", { 0.30, 0.31, 0.33 })
    track:SetHeight(2); track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(CIRCLE, "CLAMP", "CLAMP", "TRILINEAR")
    thumb:SetVertexColor(0.97, 0.97, 0.99)
    thumb:SetSize(14, 14)
    Smooth(thumb)
    s:SetThumbTexture(thumb)

    local box = Box(f, 38, 24)
    box:SetPoint("RIGHT")
    local eb = CreateFrame("EditBox", nil, box)
    eb:SetAllPoints()
    eb:SetAutoFocus(false)
    eb:SetJustifyH("CENTER")
    eb:SetFont(ns.Font(), 12, "")
    eb:SetTextColor(TEXT[1], TEXT[2], TEXT[3])

    local busy = false
    local function Fmt(v)
        if step < 1 then return ("%.2f"):format(v) end
        return tostring(math.floor(v + 0.5))
    end
    local function Snap(v)
        v = math.floor(v / step + 0.5) * step
        return math.min(max, math.max(min, v))
    end
    function f:Refresh()
        busy = true
        local v = get()
        s:SetValue(v)
        eb:SetText(Fmt(v))
        busy = false
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        eb:SetText(Fmt(v))
        if not busy then set(v) end
    end)
    eb:SetScript("OnEnterPressed", function(self)
        local v = tonumber(self:GetText())
        if v then s:SetValue(Snap(v)) end
        self:ClearFocus()
    end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Refresh() end)
    f:Refresh()
    return Watch(f)
end

-- choices: { {value, label}, ... } or a function that returns that (for lists that change, like textures)
local function Dropdown(parent, choices, get, set, width)
    local function List() return type(choices) == "function" and choices() or choices end
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(width or 160, 26)
    ns.Fill(f, BOX_BG, 1)
    ns.Border(f, BOX_EDGE, 1)
    f.text = ns.Label(f, 12, TEXT, "")
    f.text:SetPoint("LEFT", 10, 0)
    f.text:SetPoint("RIGHT", -24, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(false)
    local chev = Chevron(f)
    chev:SetPoint("RIGHT", -10, 0)
    function f:Refresh()
        local cur = get()
        self.text:SetText(tostring(cur or ""))
        for _, c in ipairs(List()) do if c[1] == cur then self.text:SetText(c[2]) end end
    end
    f:SetScript("OnEnter", function(self) self:SetBorderColor(0.45, 0.45, 0.48, 1) end)
    f:SetScript("OnLeave", function(self) self:SetBorderColor(BOX_EDGE[1], BOX_EDGE[2], BOX_EDGE[3], 1) end)
    f:SetScript("OnClick", function(self)
        if openPopup and openPopup.owner == self then CloseOpen(); return end
        CloseOpen()
        local items = List()
        local MAXV = 12
        local shown = math.min(#items, MAXV)
        local list = CreateFrame("Frame", nil, self)
        list:SetFrameStrata("FULLSCREEN_DIALOG")
        list.owner = self
        ns.Fill(list, BOX_BG, 1)
        ns.Border(list, BOX_EDGE, 1)
        list:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        list:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -2)
        list:SetHeight(shown * 24 + 4)
        local btns, offset = {}, 0
        for i = 1, shown do
            local b = CreateFrame("Button", nil, list)
            b:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 24)
            b:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * 24)
            b:SetHeight(24)
            local hl = ns.Tex(b, "HIGHLIGHT", ACCENT, 0.25); hl:SetAllPoints()
            b.l = ns.Label(b, 12, TEXT, "")
            b.l:SetPoint("LEFT", 8, 0)
            b:SetScript("OnClick", function(bb) set(bb.value); CloseOpen(); self:Refresh() end)
            btns[i] = b
        end
        local function Fill()
            for i, b in ipairs(btns) do
                local c = items[i + offset]
                b.value = c[1]
                b.l:SetText(c[2])
                local col = c[1] == get() and ACCENT or TEXT
                b.l:SetTextColor(col[1], col[2], col[3])
            end
        end
        -- long lists scroll with the mouse wheel
        list:EnableMouseWheel(true)
        list:SetScript("OnMouseWheel", function(_, d)
            offset = math.max(0, math.min(#items - shown, offset - d))
            Fill()
        end)
        for i, c in ipairs(items) do if c[1] == get() then offset = math.max(0, math.min(#items - shown, i - 1)) end end
        Fill()
        openPopup = list
        list:Show()
    end)
    f:Refresh()
    return Watch(f)
end

local function Swatch(parent, key, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b.color = ns.Fill(b, { 1, 1, 1 })
    ns.Border(b, { 0, 0, 0 }, 1)
    local hl = ns.Tex(b, "HIGHLIGHT", { 1, 1, 1 }, 0.15); hl:SetAllPoints()
    function b:Refresh()
        local c = ns.Get(key)
        self.color:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b:SetScript("OnEnter", function(self)
        if label then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(label); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local c = ns.Get(key)
        local old = { c[1], c[2], c[3], c[4] }
        local hasAlpha = false
        local function apply()
            local r, g, bl = ColorPickerFrame:GetColorRGB()
            local a = old[4] or 1
            if hasAlpha and ColorPickerFrame.GetColorAlpha then a = ColorPickerFrame:GetColorAlpha() end
            ns.Set(key, { r, g, bl, a }); self:Refresh()
        end
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = c[1], g = c[2], b = c[3], opacity = c[4] or 1, hasOpacity = hasAlpha,
                swatchFunc = apply, opacityFunc = apply,
                cancelFunc = function() ns.Set(key, old); self:Refresh() end,
            })
        end
    end)
    b:Refresh()
    return Watch(b)
end

-- ⋮ button: opens a small box of extra settings under it
local function Dots(parent, title, build)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(10, 20)
    for i = 1, 3 do
        local d = Round(b, 3, { 0.70, 0.70, 0.73 }, "OVERLAY")
        d:ClearAllPoints(); d:SetPoint("CENTER", 0, (2 - i) * 5)
    end
    b:SetScript("OnClick", function(self)
        if openPopup and openPopup.owner == self then CloseOpen(); return end
        CloseOpen()
        local p = CreateFrame("Frame", nil, self)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p.owner = self
        ns.Fill(p, WIN_BG, 0.98)
        ns.Border(p, BOX_EDGE, 1)
        p:SetPoint("TOP", self, "BOTTOM", 0, -6)
        local t = ns.Label(p, 12, TEXT, title)
        t:SetPoint("TOP", 0, -10)
        local h = build(p)
        p:SetSize(300, 34 + h)
        openPopup = p
        p:Show()
    end)
    return b
end

-------------------------------------------------------------------------------
-- layout helpers
-------------------------------------------------------------------------------
local COL_W, ROW_H = 385, 44
local y

local function Section(text)
    local s = ns.Label(content, 11, MUTED, text:upper())
    s:SetPoint("TOPLEFT", 4, y)
    y = y - 20
    local bg = ns.Tex(content, "BACKGROUND", ROW_BG, 0.85)
    bg:SetPoint("TOPLEFT", 0, y)
    bg:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    return bg
end

local function EndSection(bg, rows)
    bg:SetHeight(rows * ROW_H + 8)
    local div = ns.Tex(content, "BORDER", LINE, 0.07)
    div:SetWidth(1)
    div:SetPoint("TOP", bg, "TOP", 0, -6)
    div:SetPoint("BOTTOM", bg, "BOTTOM", 0, 6)
    y = y - rows * ROW_H - 8 - 22
end

-- one cell: label on the left, controls lined up to the right
local function Cell(row, col, label, sub, controls)
    local x = col == 1 and 0 or (COL_W + 12)
    local top = y - 4 - (row - 1) * ROW_H
    local l = ns.Label(content, 13, TEXT, label)
    l:SetPoint("LEFT", content, "TOPLEFT", x + 18, top - ROW_H / 2)
    if sub then
        local sl = ns.Label(content, 10, MUTED, sub)
        sl:SetPoint("LEFT", l, "RIGHT", 6, -1)
    end
    local right = x + COL_W - 14
    for i = #controls, 1, -1 do
        local c = controls[i]
        c:SetPoint("RIGHT", content, "TOPLEFT", right, top - ROW_H / 2)
        right = right - c:GetWidth() - 10
    end
end

-------------------------------------------------------------------------------
-- the window
-------------------------------------------------------------------------------
local function Build()
    local f = CreateFrame("Frame", "GramPowerPanel", UIParent)
    f:SetSize(820, 560)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    ns.Fill(f, WIN_BG, 0.97)
    ns.Border(f, { 0, 0, 0 }, 1)
    tinsert(UISpecialFrames, "GramPowerPanel")
    f:SetScript("OnHide", CloseOpen)

    -- header: logo, name, version, close
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(52)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\GramPower\\Media\\icon")
    logo:SetSize(30, 30)
    logo:SetPoint("LEFT", 16, 0)
    local title = ns.Label(head, 20, TEXT, "|cffff4fa3Gram|r Power")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local ver = ns.Label(head, 11, MUTED, "v" .. ns.version)
    ver:SetPoint("LEFT", title, "RIGHT", 8, -2)
    local close = CreateFrame("Button", nil, head)
    close:SetSize(24, 24)
    close:SetPoint("RIGHT", -14, 0)
    for _, rot in ipairs({ 0.785, -0.785 }) do
        local t = close:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.FLAT); t:SetVertexColor(0.75, 0.75, 0.78); t:SetSize(14, 1.5); t:SetPoint("CENTER")
        if t.SetRotation then t:SetRotation(rot) end
    end
    close:SetScript("OnClick", function() f:Hide() end)
    local cow = ns.Label(head, 11, MUTED, "Inspired by |cffff4fa3CowClassic|r  ·  twitch.tv/cowclassic")
    cow:SetPoint("RIGHT", close, "LEFT", -14, 0)
    local hline = ns.Tex(head, "ARTWORK", LINE, 0.06)
    hline:SetHeight(1); hline:SetPoint("BOTTOMLEFT", 12, 0); hline:SetPoint("BOTTOMRIGHT", -12, 0)

    -- scroll area
    local sf = CreateFrame("ScrollFrame", nil, f)
    sf:SetPoint("TOPLEFT", 12, -62)
    sf:SetPoint("BOTTOMRIGHT", -12, 56)
    content = CreateFrame("Frame", nil, sf)
    content:SetSize(COL_W * 2 + 12, 10)
    sf:SetScrollChild(content)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, d)
        CloseOpen()
        local maxS = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(maxS, math.max(0, self:GetVerticalScroll() - d * 40)))
    end)

    local function Num(k, lo, hi, step, w) return Slider(content, lo, hi, step or 1, function() return ns.Get(k) end, function(v) ns.Set(k, v) end, w) end
    local function Bool(k) return Toggle(content, function() return ns.Get(k) end, function(v) ns.Set(k, v) end) end
    local function Pick(k, choices, w) return Dropdown(content, choices, function() return ns.Get(k) end, function(v) ns.Set(k, v) end, w) end

    y = -4
    -- BAR LAYOUT ------------------------------------------------------------
    local bg = Section("Bar Layout")
    Cell(1, 1, "Row Width", nil, { Num("width", 80, 260, 1, 130) })
    Cell(1, 2, "Row Height", nil, { Num("height", 18, 40, 1, 130) })
    Cell(2, 1, "Row Spacing", nil, { Num("spacing", 0, 10, 1, 130) })
    Cell(2, 2, "Scale", nil, { Num("scale", 0.5, 2, 0.05, 130) })
    Cell(3, 1, "Rows Grow", nil, { Pick("growth", { { "DOWN", "Down" }, { "UP", "Up" }, { "RIGHT", "Right (side by side)" }, { "LEFT", "Left (side by side)" } }, 160) })
    Cell(3, 2, "Player List Opens", nil, { Pick("flyout", { { "RIGHT", "Right" }, { "LEFT", "Left" }, { "DOWN", "Below" }, { "UP", "Above" } }, 130) })
    EndSection(bg, 3)

    -- SKIN ------------------------------------------------------------------
    bg = Section("Skin")
    Cell(1, 1, "Skin", nil, { Dropdown(content, ns.SkinChoices, function() return ns.Get("skin") end, function(v) ns.ApplySkin(v) end, 160) })
    Cell(1, 2, "Texture", nil, { Dropdown(content, ns.TextureChoices, function() return ns.Get("texture") end, function(v) ns.Set("texture", v) end, 160) })
    Cell(2, 1, "Background", "(opacity)", { Swatch(content, "bgColor", "Background color"), Num("opacity", 0, 100, 1, 100) })
    Cell(2, 2, "Border Size", nil, { Swatch(content, "borderColor", "Border color"), Num("border", 0, 4, 1, 100) })
    Cell(3, 1, "Font", nil, { Pick("font", { { "Expressway", "Expressway" }, { "ArialNarrow", "Arial Narrow" }, { "Friz", "Friz Quadrata" } }, 160) })
    Cell(3, 2, "Font Size", nil, { Num("fontSize", 8, 20, 1, 130) })
    EndSection(bg, 3)

    -- BEHAVIOR ----------------------------------------------------------------
    bg = Section("Behavior")
    Cell(1, 1, "Show Aura Row", nil, { Bool("showAura") })
    Cell(1, 2, "Show When Solo", nil, { Bool("showSolo") })
    Cell(2, 1, "Hide In Combat", nil, { Bool("hideCombat") })
    Cell(2, 2, "Rebuff Under", "(minutes)", { Num("refreshAt", 1, 30, 1, 130) })
    Cell(3, 2, "Show Drag Handle", nil, { Bool("showHandle") })
    Cell(3, 1, "Others Can Set Mine", "(free assign)", { Toggle(content, function() return ns.Get("freeAssign") end, function(v)
        ns.Set("freeAssign", v); if ns.SendSelfSoon then ns.SendSelfSoon() end
    end) })
    EndSection(bg, 3)

    content:SetHeight(-y + 4)

    -- bottom buttons
    local function Btn(text, w, onClick)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(w, 28)
        ns.Fill(b, BOX_BG, 1)
        ns.Border(b, BOX_EDGE, 1)
        b.text = ns.Label(b, 12, TEXT, text); b.text:SetPoint("CENTER")
        b:SetScript("OnEnter", function(self) self:SetBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1) end)
        b:SetScript("OnLeave", function(self) self:SetBorderColor(BOX_EDGE[1], BOX_EDGE[2], BOX_EDGE[3], 1) end)
        b:SetScript("OnClick", onClick)
        return b
    end
    f.unlock = Btn("Unlock & Move", 140, function() ns.Set("locked", not ns.Get("locked")) end)
    f.unlock:SetPoint("BOTTOMLEFT", 16, 16)
    local assign = Btn("Blessings", 120, function() f:Hide(); if ns.ToggleAssign then ns.ToggleAssign() end end)
    assign:SetPoint("LEFT", f.unlock, "RIGHT", 8, 0)
    local reset = Btn("Reset", 90, function() ns.Reset(); ns.RefreshOptions() end)
    reset:SetPoint("LEFT", assign, "RIGHT", 8, 0)
    local hint = ns.Label(f, 11, MUTED, "Right-click the bar: blessings   ·   /gp who: who runs what")
    hint:SetPoint("BOTTOMRIGHT", -18, 24)

    f:Hide()
    panel = f
end

function ns.RefreshOptions()
    if not panel then return end
    for _, w in ipairs(refreshers) do if w.Refresh then w:Refresh() end end
    panel.unlock.text:SetText(ns.Get("locked") and "Unlock & Move" or "Lock")
end

function ns.OpenOptions()
    if not panel then Build() end
    if panel:IsShown() then panel:Hide() return end
    ns.RefreshOptions()
    panel:Show()
end
