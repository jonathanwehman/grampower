-- Gram Power: the buff bar.
-- One slim row per class you bless: class icon, blessing icon, time left, how many need it.
-- Left-click a row: bless the player who needs it most.   Hover: list of players, click one to bless them.
-- Right-click anything: open the assignment window.
local _, ns = ...

local bar, auraBtn, flyout
local rows = {}          -- [i] = class row button
local fbtns = {}         -- flyout player buttons
local hint
local MAXFLY = 15

local function db() return ns.db end

-------------------------------------------------------------------------------
-- building blocks
-------------------------------------------------------------------------------
local function StyleRow(b)
    local d = db()
    local c = d.bgColor
    b.fill:SetTexture(ns.Texture())
    b.fill:SetVertexColor(c[1], c[2], c[3], (d.opacity or 75) / 100)
    local bc = d.borderColor
    b:SetBorder(d.border, bc[1], bc[2], bc[3], bc[4] or 1)
    for _, fs in ipairs(b.texts or {}) do
        local _, size = fs:GetFont()
        fs:SetFont(ns.Font(), fs.size or d.fontSize, "OUTLINE")
        fs:SetShadowOffset(0, 0)
    end
end

-- an icon in its own thin black frame (like the rest of the UI)
local function IconBox(parent)
    local box = CreateFrame("Frame", nil, parent)
    ns.Fill(box, { 0, 0, 0 }, 1)
    box.icon = box:CreateTexture(nil, "ARTWORK")
    box.icon:SetPoint("TOPLEFT", 1, -1)
    box.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return box
end

local function MakeRow(parent, name, secure)
    local b = CreateFrame("Button", name, parent, secure and "SecureActionButtonTemplate" or nil)
    b:RegisterForClicks("AnyUp", "AnyDown")
    ns.Fill(b, ns.BG, 0.75)
    ns.Border(b, { 0, 0, 0 }, 1)
    local hl = ns.Tex(b, "HIGHLIGHT", { 1, 1, 1 }, 0.06); hl:SetAllPoints()
    b.box1, b.box2 = IconBox(b), IconBox(b)
    b.icon1, b.icon2 = b.box1.icon, b.box2.icon
    b.time = ns.Label(b, 12, ns.TEXT, "")
    b.label = ns.Label(b, 12, ns.TEXT, "")
    -- "how many still need it": small red number in the corner of the class icon
    b.count = ns.Label(b.box1, 10, ns.BAD, "")
    b.count:SetPoint("BOTTOMRIGHT", b.box1, "BOTTOMRIGHT", 1, -1)
    b.count:SetDrawLayer("OVERLAY", 7)
    b.count.size = 10
    b.texts = { b.time, b.count, b.label }
    return b
end

-- kind: "class" (two icons + time), "aura" (icon + name), "player" (icon + name ... time)
local function LayoutRow(b, kind, extra)
    local d = db()
    local h = d.height
    local isz = h - 2
    b:SetSize(d.width + (extra or 0), h)
    b.box1:SetSize(isz, isz)
    b.box1:ClearAllPoints(); b.box1:SetPoint("LEFT", 1, 0)
    b.box2:SetSize(isz, isz)
    b.box2:ClearAllPoints(); b.box2:SetPoint("LEFT", b.box1, "RIGHT", 1, 0)
    b.box2:SetShown(kind == "class")
    b.time:ClearAllPoints()
    b.label:ClearAllPoints()
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    if kind == "class" then
        b.time:SetPoint("LEFT", b.box2, "RIGHT", 6, 0)
        b.label:Hide()
    elseif kind == "player" then
        b.time:SetPoint("RIGHT", -5, 0)
        b.label:SetPoint("LEFT", b.box1, "RIGHT", 6, 0)
        b.label:SetPoint("RIGHT", b.time, "LEFT", -4, 0)
        b.label:Show()
    else
        b.time:SetPoint("RIGHT", -5, 0)
        b.label:SetPoint("LEFT", b.box1, "RIGHT", 6, 0)
        b.label:SetPoint("RIGHT", -4, 0)
        b.label:Show()
    end
    StyleRow(b)
end

local function OpenAssign(_, button, down)
    if down then return end   -- clicks arrive as both down and up; act once
    if button == "RightButton" and ns.ToggleAssign then ns.ToggleAssign() end
end

-------------------------------------------------------------------------------
-- who to bless next in a class
-------------------------------------------------------------------------------
local function Pick(cid, b)
    local spell = ns.BLESSINGS[b] and ns.BLESSINGS[b].name
    local best, bestLeft, fallback
    local missing, minLeft = 0, nil
    for _, m in ipairs(ns.byClass[cid] or {}) do
        if ns.MyBlessingFor(m) == b then
            local left = ns.Remaining(m, b)
            if not left then missing = missing + 1
            elseif not minLeft or left < minLeft then minLeft = left end
            local score = left or -1
            fallback = fallback or m
            if ns.Castable(m, spell) and (not best or score < bestLeft) then best, bestLeft = m, score end
        end
    end
    return best or fallback, missing, minLeft
end

-------------------------------------------------------------------------------
-- player list (flyout)
-------------------------------------------------------------------------------
local function HideFlyout()
    if not flyout or InCombatLockdown() then return end
    flyout:Hide()
    flyout.owner = nil
end

local function ShowFlyout(row)
    if InCombatLockdown() or not row.cid then return end
    local d = db()
    local list = ns.byClass[row.cid] or {}
    if #list == 0 then return end
    flyout:ClearAllPoints()
    if d.flyout == "LEFT" then flyout:SetPoint("TOPRIGHT", row, "TOPLEFT", -d.spacing, 0)
    elseif d.flyout == "DOWN" then flyout:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -d.spacing)
    elseif d.flyout == "UP" then flyout:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 0, d.spacing)
    else flyout:SetPoint("TOPLEFT", row, "TOPRIGHT", d.spacing, 0) end
    local n = 0
    for i, m in ipairs(list) do
        if i > MAXFLY then break end
        n = i
        local f = fbtns[i]
        f.member = m
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", 0, -(i - 1) * (d.height + d.spacing))
        LayoutRow(f, "player", 50)
        local b = ns.MyBlessingFor(m)
        local info = ns.BLESSINGS[b]
        f:SetAttribute("type1", info and "spell" or nil)
        f:SetAttribute("spell1", info and info.name or nil)
        f:SetAttribute("unit1", m.unit)
        f:Show()
    end
    for i = n + 1, MAXFLY do fbtns[i]:Hide() end
    flyout:SetSize(d.width + 50, n * (d.height + d.spacing))
    flyout.owner = row
    flyout:Show()
    ns.UpdateBar()
end

local function UpdateFlyoutText()
    if not flyout or not flyout:IsShown() then return end
    for i = 1, MAXFLY do
        local f = fbtns[i]
        if f:IsShown() and f.member then
            local m = f.member
            local b = ns.MyBlessingFor(m)
            local info = ns.BLESSINGS[b]
            f.icon1:SetTexture(info and info.icon or ns.CLASS_ICON[m.classID])
            local short = m.name:match("^(%S+)") or m.name
            f.label:SetText(short)
            local left = info and ns.Remaining(m, b)
            local c = ns.TimeColor(left)
            f.time:SetText(info and (left and ns.FormatTime(left) or "need") or "")
            f.time:SetTextColor(c[1], c[2], c[3])
            f.count:SetText("")
            -- names in class colors, greyed out when you can't reach them
            local ok = ns.Castable(m, info and info.name)
            local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[ns.CLASSES[m.classID]]
            if not ok then f.label:SetTextColor(0.5, 0.5, 0.5)
            elseif cc then f.label:SetTextColor(cc.r, cc.g, cc.b)
            else f.label:SetTextColor(ns.TEXT[1], ns.TEXT[2], ns.TEXT[3]) end
        end
    end
end

-------------------------------------------------------------------------------
-- build
-------------------------------------------------------------------------------
function ns.BuildBar()
    bar = CreateFrame("Frame", "GramPowerBar", UIParent, "SecureHandlerStateTemplate")
    bar:SetSize(10, 10)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(false)
    bar:RegisterForDrag("LeftButton")
    -- moving: the bar is never re-placed while you're dragging it
    local function StartMove(force)
        if InCombatLockdown() then return end
        if db().locked and not force then return end
        bar.moving = true
        bar:StartMoving()
    end
    local function StopMove()
        if not bar.moving then return end
        bar:StopMovingOrSizing()
        bar.moving = false
        local p, _, rp, x, y = bar:GetPoint()
        db().point = { p, rp, x, y }
    end
    bar:SetScript("OnDragStart", function() StartMove() end)
    bar:SetScript("OnDragStop", StopMove)

    -- drag handle, like PallyPower's red dot: drag it any time (out of combat),
    -- right-click it for settings. Turn it off in /gp.
    local h = CreateFrame("Button", "GramPowerHandle", bar)
    h:SetSize(10, 10)
    h:SetFrameLevel(bar:GetFrameLevel() + 25)
    ns.Fill(h, ns.ACCENT, 1)
    ns.Border(h, { 0, 0, 0 }, 1)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:RegisterForClicks("RightButtonUp")
    h:SetScript("OnDragStart", function() StartMove(true) end)
    h:SetScript("OnDragStop", StopMove)
    h:SetScript("OnClick", function() if ns.OpenOptions then ns.OpenOptions() end end)
    h:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Gram Power", 1, 0.31, 0.64)
        GameTooltip:AddLine("Drag to move  ·  Right-click: settings", 1, 1, 1)
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.handle = h
    -- pink outline + name while unlocked
    bar.mover = CreateFrame("Frame", nil, bar)
    bar.mover:SetAllPoints()
    bar.mover:SetFrameLevel(bar:GetFrameLevel() + 20)
    ns.Fill(bar.mover, ns.ACCENT, 0.12)
    ns.Border(bar.mover, ns.ACCENT, 1)
    bar.mover:EnableMouse(true)
    bar.mover:RegisterForDrag("LeftButton")
    bar.mover:SetScript("OnDragStart", function() StartMove(true) end)
    bar.mover:SetScript("OnDragStop", StopMove)
    local ml = ns.Label(bar.mover, 11, ns.ACCENT, "Gram Power: drag me, /gp lock")
    ml:SetPoint("BOTTOM", bar.mover, "TOP", 0, 3)

    -- aura
    auraBtn = MakeRow(bar, "GramPowerAura", true)
    auraBtn:HookScript("OnClick", OpenAssign)

    -- class rows
    for i = 1, ns.MAXCLASSES do
        local r = MakeRow(bar, "GramPowerClass" .. i, true)
        r:HookScript("OnClick", OpenAssign)
        r:HookScript("OnEnter", function(self) ShowFlyout(self) end)
        rows[i] = r
    end

    -- "nothing assigned" hint row (not secure)
    hint = MakeRow(bar, nil, false)
    hint:RegisterForClicks("AnyUp")
    hint:SetScript("OnClick", function() if ns.ToggleAssign then ns.ToggleAssign() end end)

    -- flyout
    flyout = CreateFrame("Frame", "GramPowerFlyout", bar)
    flyout:SetFrameStrata("DIALOG")
    flyout:Hide()
    for i = 1, MAXFLY do
        local f = MakeRow(flyout, "GramPowerPlayer" .. i, true)
        f:HookScript("OnClick", OpenAssign)
        f:Hide()
        fbtns[i] = f
    end
    local t = 0
    flyout:SetScript("OnUpdate", function(self, e)
        t = t + e
        if t < 0.2 then return end
        t = 0
        if InCombatLockdown() then return end
        local owner = self.owner
        if not (self:IsMouseOver(4, -4, -4, 4) or (owner and owner:IsMouseOver())) then HideFlyout() end
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:SetScript("OnEvent", HideFlyout)

    ns.Refresh()
end

-------------------------------------------------------------------------------
-- layout (only out of combat: the rows are secure buttons)
-------------------------------------------------------------------------------
local pending = false
local function Layout()
    if InCombatLockdown() then pending = true return end
    pending = false
    local d = db()
    bar:SetScale(d.scale or 1)
    if not bar.moving then
        bar:ClearAllPoints()
        if d.point then bar:SetPoint(d.point[1], UIParent, d.point[2], d.point[3], d.point[4])
        else bar:SetPoint("LEFT", UIParent, "LEFT", 260, 120) end
    end
    bar.mover:SetShown(not d.locked)
    -- handle sits just outside the first row's top-left corner
    bar.handle:ClearAllPoints()
    bar.handle:SetPoint("BOTTOMRIGHT", bar, "TOPLEFT", 4, -4)
    bar.handle:SetShown(d.showHandle and true or false)

    UnregisterStateDriver(bar, "visibility")
    local show = ns.isPally and (IsInGroup() or d.showSolo)
    if not show then bar:Hide() return end
    if d.hideCombat then RegisterStateDriver(bar, "visibility", "[combat] hide; show")
    else bar:Show() end

    -- rows stack up/down, or sit side by side (left/right)
    local side = d.growth == "RIGHT" or d.growth == "LEFT"
    local step = side and (d.width + d.spacing) or (d.height + d.spacing)
    local count = 0
    local function Place(f)
        f:ClearAllPoints()
        local o = count * step
        if d.growth == "UP" then f:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, o)
        elseif d.growth == "RIGHT" then f:SetPoint("TOPLEFT", bar, "TOPLEFT", o, 0)
        elseif d.growth == "LEFT" then f:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -o, 0)
        else f:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -o) end
        count = count + 1
        f:Show()
    end

    -- aura row
    local a = ns.AURAS[ns.char.aura or 0]
    if d.showAura and a and a.name then
        LayoutRow(auraBtn, "aura")
        auraBtn:SetAttribute("type1", "spell")
        auraBtn:SetAttribute("spell1", a.name)
        auraBtn:SetAttribute("unit1", "player")
        Place(auraBtn)
    else
        auraBtn:Hide()
    end

    -- class rows, in PallyPower's class order
    local any = false
    for cid = 1, ns.MAXCLASSES do
        local r = rows[cid]
        local b = ns.char.classes[cid] or 0
        local info = ns.BLESSINGS[b]
        if info and info.name and ns.byClass[cid] and #ns.byClass[cid] > 0 then
            r.cid, r.blessing = cid, b
            LayoutRow(r, "class")
            r:SetAttribute("type1", "spell")
            r:SetAttribute("spell1", info.name)
            Place(r)
            any = true
        else
            r.cid = nil
            r:Hide()
        end
    end
    if not any then
        LayoutRow(hint, "aura", 50)
        Place(hint)
    else
        hint:Hide()
    end

    local span = math.max(1, count * step - d.spacing)
    if side then bar:SetSize(span, d.height) else bar:SetSize(d.width, span) end
end

-- point each class row at the player who needs it most (out of combat only)
local function Retarget()
    if InCombatLockdown() then return end
    for cid = 1, ns.MAXCLASSES do
        local r = rows[cid]
        if r.cid then
            local m = Pick(cid, r.blessing)
            r:SetAttribute("unit1", m and m.unit or nil)
        end
    end
end

-------------------------------------------------------------------------------
-- text (safe any time, even in combat)
-------------------------------------------------------------------------------
local lastLayout = 0
function ns.UpdateBar(relayout)
    if not bar then return end
    if relayout or pending or GetTime() - lastLayout > 5 then
        Layout(); lastLayout = GetTime()
    end
    if not bar:IsShown() then return end
    Retarget()

    -- aura
    if auraBtn:IsShown() then
        local a = ns.AURAS[ns.char.aura or 0]
        auraBtn.icon1:SetTexture(a and a.icon)
        auraBtn.label:SetText(a and a.short or "")
        auraBtn.time:SetText("")
        auraBtn.count:SetText("")
    end

    for cid = 1, ns.MAXCLASSES do
        local r = rows[cid]
        if r.cid and r:IsShown() then
            local info = ns.BLESSINGS[r.blessing]
            r.icon1:SetTexture(ns.CLASS_ICON[cid])
            r.icon2:SetTexture(info.icon)
            local _, missing, minLeft = Pick(cid, r.blessing)
            r.label:SetText("")
            -- time left on whoever runs out first; "need" when nobody has it
            r.count:SetText(missing > 0 and minLeft and missing or "")
            local c = ns.TimeColor(minLeft)
            r.time:SetText(minLeft and ns.FormatTime(minLeft) or "need")
            r.time:SetTextColor(c[1], c[2], c[3])
        end
    end

    if hint:IsShown() then
        hint.icon1:SetTexture("Interface\\AddOns\\GramPower\\Media\\icon")
        hint.icon1:SetTexCoord(0, 1, 0, 1)
        hint.label:SetText("Click to set blessings")
        hint.label:SetTextColor(ns.MUTED[1], ns.MUTED[2], ns.MUTED[3])
        hint.time:SetText(""); hint.count:SetText("")
    end

    UpdateFlyoutText()
end

function ns.Refresh()
    if not bar then return end
    for _, r in ipairs(rows) do StyleRow(r) end
    ns.UpdateBar(true)
    if ns.RefreshOptions then ns.RefreshOptions() end
end
