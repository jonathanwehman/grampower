-- Gram Power: settings, fonts and the shared flat style (same look as Gram Frames / Trinkets).
local ADDON, ns = ...
ns.version = "1.2.2"

ns.FLAT = "Interface\\Buttons\\WHITE8X8"
ns.ACCENT = { 1, 0.31, 0.64 }        -- ff4fa3
ns.BG = { 0.11, 0.11, 0.12 }
ns.PANEL = { 0.15, 0.15, 0.16 }
ns.TEXT = { 0.92, 0.92, 0.94 }
ns.MUTED = { 0.62, 0.62, 0.66 }
ns.GOOD = { 0.35, 0.85, 0.45 }
ns.WARN = { 1.00, 0.80, 0.25 }
ns.BAD = { 1.00, 0.30, 0.30 }

local issecret = _G.issecretvalue or function() return false end
ns.issecret = issecret

-------------------------------------------------------------------------------
-- settings
-------------------------------------------------------------------------------
ns.defaults = {
    point = nil,                       -- saved spot of the bar
    scale = 1,
    width = 96,                        -- row width
    height = 26,                       -- class row height
    spacing = 2,
    growth = "DOWN",                   -- DOWN or UP
    flyout = "RIGHT",                  -- which side the player list opens on
    opacity = 75,                      -- row background opacity, percent
    skin = "Gram",
    texture = "Flat",
    bgColor = { 0.16, 0.16, 0.17 },
    border = 1,
    borderColor = { 0, 0, 0, 1 },
    font = "Expressway",
    fontSize = 12,
    showAura = true,
    showSolo = true,
    hideCombat = false,                -- hide the whole bar in combat
    refreshAt = 5,                     -- minutes left before a blessing counts as "needs it"
    freeAssign = false,                -- let other paladins change my blessings
    locked = true,
    showHandle = true,                 -- little pink drag handle on the bar
}

-- per character: what I cast
ns.charDefaults = {
    classes = {},                      -- [classID] = blessing id
    aura = 0,
    normal = {},                       -- [classID] = { [playerName] = blessing id } (single-player overrides)
}

local function Copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = Copy(v) end
    return o
end
ns.Copy = Copy

local function Fill(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then dst[k] = Copy(v)
        elseif type(v) == "table" and type(dst[k]) == "table" then Fill(dst[k], v) end
    end
end

function ns.InitDB()
    GramPowerDB = GramPowerDB or {}
    GramPowerCharDB = GramPowerCharDB or {}
    Fill(GramPowerDB, ns.defaults)
    Fill(GramPowerCharDB, ns.charDefaults)
    ns.db = GramPowerDB
    ns.char = GramPowerCharDB
    -- 1.1: compact rows. Move people off the old wide default and lock the bar.
    if not GramPowerDB.v11 then
        if GramPowerDB.width == 120 then GramPowerDB.width = 96 end
        GramPowerDB.locked = true
        GramPowerDB.v11 = true
    end
end

function ns.Get(k) return ns.db and ns.db[k] end
function ns.Set(k, v)
    ns.db[k] = v
    if ns.Refresh then ns.Refresh() end
end

function ns.Reset()
    local point = ns.db.point
    wipe(ns.db)
    Fill(ns.db, ns.defaults)
    ns.db.point = point
    if ns.Refresh then ns.Refresh() end
end

-------------------------------------------------------------------------------
-- skins: one click sets the look; every part can still be changed after
-------------------------------------------------------------------------------
ns.SKINS = {
    { "Gram",  "Gram (dark grey)", { bgColor = { 0.16, 0.16, 0.17 }, opacity = 75, border = 1, borderColor = { 0, 0, 0, 1 } } },
    { "Clear", "Clear (icons only)", { bgColor = { 0, 0, 0 }, opacity = 0, border = 0, borderColor = { 0, 0, 0, 1 } } },
    { "Glass", "Glass (see-through)", { bgColor = { 0, 0, 0 }, opacity = 40, border = 1, borderColor = { 0, 0, 0, 1 } } },
    { "Solid", "Solid (near black)", { bgColor = { 0.06, 0.06, 0.07 }, opacity = 95, border = 1, borderColor = { 0, 0, 0, 1 } } },
    { "Pink",  "Gram Pink edge", { bgColor = { 0.12, 0.12, 0.13 }, opacity = 80, border = 1, borderColor = { 1, 0.31, 0.64, 1 } } },
}
function ns.SkinChoices()
    local t = {}
    for _, s in ipairs(ns.SKINS) do t[#t + 1] = { s[1], s[2] } end
    return t
end
function ns.ApplySkin(name)
    for _, s in ipairs(ns.SKINS) do
        if s[1] == name then
            for k, v in pairs(s[3]) do ns.db[k] = Copy(v) end
        end
    end
    ns.Set("skin", name)
end

-- background textures: flat, plus every bar texture your UI shares (LibSharedMedia)
function ns.TextureChoices()
    local t = { { "Flat", "Flat" } }
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if lsm then
        local names = {}
        for _, n in ipairs(lsm:List("statusbar")) do if n ~= "Flat" then names[#names + 1] = n end end
        table.sort(names)
        for _, n in ipairs(names) do t[#t + 1] = { n, n } end
    end
    return t
end
function ns.Texture()
    local key = ns.db and ns.db.texture or "Flat"
    if key == "Flat" then return ns.FLAT end
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    return lsm and lsm:Fetch("statusbar", key, true) or ns.FLAT
end

-------------------------------------------------------------------------------
-- fonts: Expressway from whatever addon has it (it's a paid font, never shipped)
-------------------------------------------------------------------------------
local EXPRESSWAY = {
    "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF",
    "Interface\\AddOns\\ElvUI\\Core\\Media\\Fonts\\Expressway.ttf",
    "Interface\\AddOns\\ElvUI\\Media\\Fonts\\Expressway.ttf",
    "Interface\\AddOns\\SharedMedia_MyMedia\\font\\Expressway.ttf",
}
ns.fontChoices = {
    { "Expressway", "Expressway" },
    { "ArialNarrow", "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "Friz", "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
}

local function AddonLoaded(name)
    local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not f then return false end
    local ok, loaded = pcall(f, name)
    return ok and loaded and true or false
end
ns.AddonLoaded = AddonLoaded

local probe
local function CanLoad(path)
    probe = probe or CreateFrame("Frame")
    local fs = probe:CreateFontString()
    local ok, res = pcall(fs.SetFont, fs, path, 12, "")
    if not ok or res == false then return false end
    return fs:GetFont() ~= nil
end

local cache = {}
function ns.Font(key)
    key = key or (ns.db and ns.db.font) or "Expressway"
    if cache[key] then return cache[key] end
    local found
    if key == "Expressway" then
        local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
        found = lsm and lsm:Fetch("font", "Expressway", true)
        if not found then
            for _, p in ipairs(EXPRESSWAY) do
                local owner = p:match("^Interface\\AddOns\\([^\\]+)\\")
                if owner and AddonLoaded(owner) and CanLoad(p) then found = p; break end
            end
        end
    else
        for _, c in ipairs(ns.fontChoices) do
            if c[1] == key then found = c[3] end
        end
    end
    found = found or "Fonts\\ARIALN.TTF"
    cache[key] = found
    return found
end

-------------------------------------------------------------------------------
-- flat style helpers
-------------------------------------------------------------------------------
function ns.Tex(parent, layer, col, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(ns.FLAT)
    t:SetVertexColor(col[1], col[2], col[3], a or col[4] or 1)
    return t
end

function ns.Fill(f, col, a)
    local t = ns.Tex(f, "BACKGROUND", col, a)
    t:SetAllPoints()
    f.fill = t
    return t
end

-- four thin edges drawn on the INSIDE of the frame
function ns.Border(f, col, size, layer)
    local edges = {}
    for i = 1, 4 do edges[i] = ns.Tex(f, layer or "OVERLAY", col or { 0, 0, 0 }, 1) end
    f.edges = edges
    function f:SetBorder(sz, r, g, b, a)
        sz = math.max(0, sz or 1)
        local e = self.edges
        for _, t in ipairs(e) do t:ClearAllPoints(); t:SetVertexColor(r or 0, g or 0, b or 0, a or 1); t:SetShown(sz > 0) end
        e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(sz)
        e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(sz)
        e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(sz)
        e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(sz)
        self.borderSize = sz
    end
    function f:SetBorderColor(r, g, b, a)
        for _, t in ipairs(self.edges) do t:SetVertexColor(r, g, b, a or 1) end
    end
    f:SetBorder(size or 1, (col or {})[1], (col or {})[2], (col or {})[3], 1)
    return edges
end

function ns.Label(parent, size, col, text, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.Font(), size or 12, flags or "")
    col = col or ns.TEXT
    fs:SetTextColor(col[1], col[2], col[3])
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
    if text then fs:SetText(text) end
    return fs
end

function ns.Icon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

function ns.Print(msg)
    print("|cffff4fa3Gram|r Power: " .. tostring(msg))
end

-- 3725 -> "62m", 95 -> "1:35"
function ns.FormatTime(sec)
    if not sec then return "" end
    if sec >= 600 then return ("%dm"):format(math.floor(sec / 60 + 0.5)) end
    if sec >= 60 then return ("%d:%02d"):format(math.floor(sec / 60), math.floor(sec % 60)) end
    return ("%ds"):format(math.max(0, math.floor(sec)))
end

-- green when plenty is left, yellow under the refresh mark, red when missing
function ns.TimeColor(sec)
    if not sec then return ns.BAD end
    if sec < (ns.db.refreshAt or 5) * 60 then return ns.WARN end
    return ns.GOOD
end

-------------------------------------------------------------------------------
-- start-up + /gp
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        ns.InitDB()
        return
    end
    -- PLAYER_LOGIN: spells and the roster are ready
    self:UnregisterAllEvents()
    if ns.StartTracker then ns.StartTracker() end
    if ns.BuildBar then ns.BuildBar() end
    if ns.StartComm then ns.StartComm() end
end)

SLASH_GRAMPOWER1 = "/gp"
SLASH_GRAMPOWER2 = "/gpow"
SLASH_GRAMPOWER3 = "/grampower"
SlashCmdList.GRAMPOWER = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "unlock" or msg == "move" then
        ns.Set("locked", false); ns.Print("bar unlocked: drag it, then /gp lock.")
    elseif msg == "lock" then
        ns.Set("locked", true); ns.Print("bar locked.")
    elseif msg == "assign" or msg == "a" or msg == "blessings" then
        if ns.ToggleAssign then ns.ToggleAssign() end
    elseif msg == "who" then
        if ns.PrintWho then ns.PrintWho() end
    elseif msg == "reset" then
        ns.Reset(); ns.Print("settings reset.")
    else
        if ns.OpenOptions then ns.OpenOptions() end
    end
end
