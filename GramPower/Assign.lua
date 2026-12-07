-- Gram Power: who blesses which class. Paladins down the side, classes across the top.
-- Left-click a square: next blessing.  Right-click: clear.  Syncs with PallyPower users.
local _, ns = ...

local ACCENT, TEXT, MUTED = ns.ACCENT, ns.TEXT, ns.MUTED
local WIN_BG   = { 0.075, 0.078, 0.086 }
local ROW_BG   = { 0.115, 0.118, 0.128 }
local BOX_BG   = { 0.085, 0.088, 0.096 }
local BOX_EDGE = { 0.26, 0.27, 0.29 }
local LINE     = { 1, 1, 1 }

local NAME_W, CELL, GAP, ROW_H = 190, 32, 6, 42
local MAXROWS = 10
local win, rowFrames, colHeads = nil, {}, {}

local function Btn(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 28)
    ns.Fill(b, BOX_BG, 1)
    ns.Border(b, BOX_EDGE, 1)
    b.text = ns.Label(b, 12, TEXT, text); b.text:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self) self:SetBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1) end)
    b:SetScript("OnLeave", function(self) self:SetBorderColor(BOX_EDGE[1], BOX_EDGE[2], BOX_EDGE[3], 1) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- paladins to show: me first, then the rest of the group by name
local function PallyList()
    local me = ns.MyName()
    local list = { me }
    local others = {}
    for name in pairs(ns.groupPallys) do if name ~= me then others[#others + 1] = name end end
    table.sort(others)
    for _, n in ipairs(others) do list[#list + 1] = n end
    return list
end

local function Knows(name, kind, i)
    if name == ns.MyName() then
        return kind == "b" and ns.BlessingKnown(i) or (kind == "a" and ns.AuraKnown(i))
    end
    local p = ns.pallys[name]
    if not p then return true end -- unknown paladin (no addon): let the leader pick anything
    local t = kind == "b" and p.blessings or p.auras
    if next(t) == nil then return true end
    return (t[i] or 0) > 0
end

local function Current(name, kind, cid)
    if name == ns.MyName() then
        if kind == "a" then return ns.char.aura or 0 end
        return ns.char.classes[cid] or 0
    end
    local p = ns.pallys[name]
    if not p then return 0 end
    if kind == "a" then return p.aura or 0 end
    return p.classes[cid] or 0
end

local function Next(name, kind, cur, back)
    local max = kind == "b" and ns.NUM_BLESSINGS or ns.NUM_AURAS
    local i = cur
    for _ = 1, max + 1 do
        i = back and (i - 1) or (i + 1)
        if i > max then i = 0 elseif i < 0 then i = max end
        if i == 0 or Knows(name, kind, i) then return i end
    end
    return 0
end

-------------------------------------------------------------------------------
-- auto: hand out different blessings per class across the paladins
-------------------------------------------------------------------------------
local MELEE = { WARRIOR = true, ROGUE = true, HUNTER = true }
local function Priority(cid)
    if MELEE[ns.CLASSES[cid]] then return { 3, 2, 5, 6, 1 } end
    return { 3, 1, 5, 6, 2 }
end

function ns.AutoAssign()
    local list = PallyList()
    for cid = 1, ns.MAXCLASSES do
        local taken = {}
        for _, name in ipairs(list) do
            if ns.CanEdit(name) then
                local pick = 0
                for _, b in ipairs(Priority(cid)) do
                    if not taken[b] and Knows(name, "b", b) then pick = b break end
                end
                taken[pick] = true
                ns.SetClassBlessing(name, cid, pick)
            else
                taken[Current(name, "b", cid)] = true
            end
        end
    end
    ns.SendSelfSoon()
end

-------------------------------------------------------------------------------
-- window
-------------------------------------------------------------------------------
local function Cell(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(CELL, CELL)
    ns.Fill(c, BOX_BG, 1)
    ns.Border(c, BOX_EDGE, 1)
    c.icon = ns.Icon(c, CELL - 4)
    c.icon:SetPoint("CENTER")
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnEnter", function(self)
        if self.editable then self:SetBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1) end
        if self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tip, 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    c:SetScript("OnLeave", function(self)
        self:SetBorderColor(BOX_EDGE[1], BOX_EDGE[2], BOX_EDGE[3], 1)
        GameTooltip:Hide()
    end)
    c:SetScript("OnClick", function(self, button)
        if not self.editable then return end
        local name, kind, cid = self.pname, self.kind, self.cid
        local cur = Current(name, kind, cid)
        local v
        if button == "RightButton" then v = 0
        else v = Next(name, kind, cur, IsShiftKeyDown()) end
        if kind == "a" then ns.SetAura(name, v) else ns.SetClassBlessing(name, cid, v) end
        if name == ns.MyName() then ns.SendSelfSoon() end
    end)
    return c
end

local function Build()
    local cols = ns.MAXCLASSES + 1
    local W = NAME_W + cols * (CELL + GAP) + 40
    local f = CreateFrame("Frame", "GramPowerAssign", UIParent)
    f:SetSize(W, 52 + 40 + MAXROWS * ROW_H + 60)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    ns.Fill(f, WIN_BG, 0.97)
    ns.Border(f, { 0, 0, 0 }, 1)
    tinsert(UISpecialFrames, "GramPowerAssign")

    -- header
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(52)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\GramPower\\Media\\icon")
    logo:SetSize(30, 30); logo:SetPoint("LEFT", 16, 0)
    local title = ns.Label(head, 20, TEXT, "|cffff4fa3Gram|r Power")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local sub = ns.Label(head, 11, MUTED, "Blessings  ·  v" .. ns.version)
    sub:SetPoint("LEFT", title, "RIGHT", 8, -2)
    local close = CreateFrame("Button", nil, head)
    close:SetSize(24, 24); close:SetPoint("RIGHT", -14, 0)
    for _, rot in ipairs({ 0.785, -0.785 }) do
        local t = close:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.FLAT); t:SetVertexColor(0.75, 0.75, 0.78); t:SetSize(14, 1.5); t:SetPoint("CENTER")
        if t.SetRotation then t:SetRotation(rot) end
    end
    close:SetScript("OnClick", function() f:Hide() end)
    local cow = ns.CowCredit(head, title, 11)
    cow:SetPoint("RIGHT", close, "LEFT", -14, 0)
    local hline = ns.Tex(head, "ARTWORK", LINE, 0.06)
    hline:SetHeight(1); hline:SetPoint("BOTTOMLEFT", 12, 0); hline:SetPoint("BOTTOMRIGHT", -12, 0)

    -- column heads: class icons with how many are in the group, then aura
    local x0 = 16 + NAME_W
    local sec = ns.Label(f, 11, MUTED, "PALADIN")
    sec:SetPoint("TOPLEFT", 20, -72)
    for c = 1, cols do
        local h = CreateFrame("Frame", nil, f)
        h:SetSize(CELL, CELL)
        h:SetPoint("TOPLEFT", x0 + (c - 1) * (CELL + GAP), -62)
        h.icon = ns.Icon(h, CELL - 8)
        h.icon:SetPoint("TOP")
        h.icon:SetTexture(c <= ns.MAXCLASSES and ns.CLASS_ICON[c] or "Interface\\Icons\\Spell_Holy_DevotionAura")
        h.n = ns.Label(h, 10, MUTED, "")
        h.n:SetPoint("TOP", h.icon, "BOTTOM", 0, -2)
        colHeads[c] = h
    end

    -- paladin rows
    for r = 1, MAXROWS do
        local row = CreateFrame("Frame", nil, f)
        row:SetPoint("TOPLEFT", 12, -100 - (r - 1) * ROW_H)
        row:SetPoint("RIGHT", f, "RIGHT", -12, 0)
        row:SetHeight(ROW_H - 4)
        ns.Fill(row, ROW_BG, 0.85)
        row.name = ns.Label(row, 13, TEXT, "")
        row.name:SetPoint("TOPLEFT", 10, -6)
        row.tag = ns.Label(row, 10, MUTED, "")
        row.tag:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.cells = {}
        for c = 1, cols do
            local cell = Cell(row)
            cell:SetPoint("LEFT", row, "LEFT", NAME_W + 4 + (c - 1) * (CELL + GAP), 0)
            cell.kind = c <= ns.MAXCLASSES and "b" or "a"
            cell.cid = c <= ns.MAXCLASSES and c or nil
            row.cells[c] = cell
        end
        rowFrames[r] = row
    end

    -- footer
    local auto = Btn(f, "Auto Assign", 120, function() ns.AutoAssign() end)
    auto:SetPoint("BOTTOMLEFT", 16, 16)
    f.clear = Btn(f, "Clear", 90, function() ns.ClearAll() end)
    f.clear:SetPoint("LEFT", auto, "RIGHT", 8, 0)
    local opts = Btn(f, "Settings", 100, function() f:Hide(); if ns.OpenOptions then ns.OpenOptions() end end)
    opts:SetPoint("LEFT", f.clear, "RIGHT", 8, 0)
    local hint = ns.Label(f, 11, MUTED, "Click: next blessing   ·   Shift-click: back   ·   Right-click: clear")
    hint:SetPoint("BOTTOMLEFT", 20, 54)
    f.empty = ns.Label(f, 12, MUTED, "")
    f.empty:SetPoint("BOTTOMLEFT", 20, 74)

    f:Hide()
    win = f
end

function ns.RefreshAssign()
    if not win or not win:IsShown() then return end
    local list = PallyList()
    local me = ns.MyName()

    for c = 1, ns.MAXCLASSES do
        local n = ns.byClass[c] and #ns.byClass[c] or 0
        colHeads[c].n:SetText(n > 0 and n or "")
        colHeads[c].icon:SetDesaturated(n == 0)
        colHeads[c].icon:SetAlpha(n == 0 and 0.4 or 1)
    end
    colHeads[ns.MAXCLASSES + 1].n:SetText("Aura")

    for r = 1, MAXROWS do
        local row = rowFrames[r]
        local name = list[r]
        if name then
            row:Show()
            local p = ns.pallys[name]
            local short = name:match("^(%S+)") or name
            row.name:SetText(name == me and (short .. " |cffff4fa3(you)|r") or short)
            local tag, tc
            if name == me then tag, tc = "Gram Power", ACCENT
            elseif p and p.addon == "Gram Power" then tag, tc = "Gram Power", ACCENT
            elseif p and p.addon then tag, tc = "PallyPower", MUTED
            else tag, tc = "No PallyPower", ns.BAD end
            if name ~= me and ns.IsLeader(name) then tag = tag .. "  ·  leader" end
            row.tag:SetText(tag)
            row.tag:SetTextColor(tc[1], tc[2], tc[3])
            local editable = ns.CanEdit(name)
            for c, cell in ipairs(row.cells) do
                cell.pname = name
                cell.editable = editable
                local v = Current(name, cell.kind, cell.cid)
                local info = cell.kind == "b" and ns.BLESSINGS[v] or ns.AURAS[v]
                cell.icon:SetTexture(info and info.icon or nil)
                cell.icon:SetShown(info ~= nil)
                cell.icon:SetAlpha(editable and 1 or 0.6)
                cell.tip = info and info.short or (editable and "Click to pick" or nil)
                if cell.kind == "b" then
                    local present = ns.byClass[cell.cid] and #ns.byClass[cell.cid] > 0
                    cell:SetAlpha(present and 1 or 0.45)
                end
            end
        else
            row:Hide()
        end
    end
    win:SetHeight(100 + math.min(MAXROWS, math.max(1, #list)) * ROW_H + 104)
    win.clear.text:SetText(ns.ImLeader() and "Clear All" or "Clear Mine")
    if #list == 1 and IsInGroup() then
        win.empty:SetText("No other paladins in your group.")
    elseif not IsInGroup() then
        win.empty:SetText("Solo: set your own blessings. Join a group to see other paladins.")
    else
        win.empty:SetText("")
    end
end

function ns.ToggleAssign()
    if not win then Build() end
    if win:IsShown() then win:Hide() return end
    win:Show()
    ns.RefreshAssign()
end
