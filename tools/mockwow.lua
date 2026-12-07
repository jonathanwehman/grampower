-- Tiny fake WoW client, just enough to load Gram Power and click around (run with texlua).
unpack = unpack or table.unpack
local T = 1000
function GetTime() return T end
function AdvanceTime(s) T = T + s end
SENT, EVENTS, FRAMES, TIMERS = {}, {}, {}, {}
combat = false

local frameMT = {}
local function NewFrame(kind, name, parent, template)
    local f = { _kind = kind, _name = name, _scripts = {}, _hooks = {}, _attrs = {}, _shown = true, _parent = parent,
        _w = 10, _h = 10, _events = {}, _template = template, _alpha = 1 }
    setmetatable(f, frameMT)
    if name then _G[name] = f end
    FRAMES[#FRAMES + 1] = f
    return f
end
local methods = {}
function methods:SetScript(k, fn) self._scripts[k] = fn end
function methods:GetScript(k) return self._scripts[k] end
function methods:HookScript(k, fn) self._hooks[k] = self._hooks[k] or {}; table.insert(self._hooks[k], fn) end
function methods:RegisterEvent(e) self._events[e] = true; EVENTS[e] = EVENTS[e] or {}; EVENTS[e][self] = true end
function methods:UnregisterEvent(e) self._events[e] = nil; if EVENTS[e] then EVENTS[e][self] = nil end end
function methods:UnregisterAllEvents() for e in pairs(self._events) do EVENTS[e][self] = nil end end
function methods:SetAttribute(k, v)
    if combat and self._template and tostring(self._template):find("Secure") then error("SetAttribute on secure frame in combat: " .. tostring(self._name)) end
    self._attrs[k] = v
end
function methods:GetAttribute(k) return self._attrs[k] end
function methods:Show()
    if combat and self._template and tostring(self._template):find("Secure") then error("Show secure in combat") end
    self._shown = true
end
function methods:Hide()
    if combat and self._template and tostring(self._template):find("Secure") then error("Hide secure in combat") end
    self._shown = false
end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:IsShown() return self._shown end
function methods:IsVisible() return self._shown end
function methods:SetSize(w, h) self._w, self._h = w, h end
function methods:SetWidth(w) self._w = w end
function methods:SetHeight(h) self._h = h end
function methods:GetWidth() return self._w end
function methods:GetHeight() return self._h end
function methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function methods:GetFont() return self._font or "Fonts\\ARIALN.TTF", self._fsize or 12, "" end
function methods:SetFont(p, s) if type(p) ~= "string" then error("bad font") end self._font, self._fsize = p, s return true end
function methods:SetText(t) self._text = t end
function methods:GetText() return self._text end
function methods:CreateTexture() return NewFrame("Texture") end
function methods:CreateFontString() return NewFrame("FontString") end
function methods:GetFrameLevel() return 1 end
function methods:GetRegions() return end
function methods:GetChildren() return end
function methods:IsMouseOver() return false end
function methods:GetVerticalScroll() return 0 end
function methods:GetObjectType() return self._kind end
function methods:SetAlpha(a) self._alpha = a end
function methods:GetName() return self._name end
function methods:SetPoint(...) self._point = { ... } end
frameMT.__index = function(t, k)
    if methods[k] then return methods[k] end
    return function() end -- every other widget method: no-op
end
function CreateFrame(kind, name, parent, template) return NewFrame(kind, name, parent, template) end
function Fire(event, ...)
    for f in pairs(EVENTS[event] or {}) do
        local s = f._scripts.OnEvent
        if s then s(f, event, ...) end
    end
end
function Click(f, button, down)
    if f._scripts.OnClick then f._scripts.OnClick(f, button or "LeftButton", down) end
    for _, h in ipairs(f._hooks.OnClick or {}) do h(f, button or "LeftButton", down) end
end
function Update(f, e) if f._scripts.OnUpdate then f._scripts.OnUpdate(f, e or 1) end end
function Enter(f)
    if f._scripts.OnEnter then f._scripts.OnEnter(f) end
    for _, h in ipairs(f._hooks.OnEnter or {}) do h(f) end
end

UIParent = NewFrame("Frame", "UIParent")
GameTooltip = NewFrame("GameTooltip", "GameTooltip")
ColorPickerFrame = NewFrame("Frame", "ColorPickerFrame")
UISpecialFrames = {}
tinsert, tremove = table.insert, table.remove
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strsplit(sep, s)
    local out, i = {}, 1
    while true do
        local a, b = s:find(sep, i, true)
        if not a then out[#out + 1] = s:sub(i) break end
        out[#out + 1] = s:sub(i, a - 1); i = b + 1
    end
    return unpack(out)
end
C_Timer = { After = function(d, fn) TIMERS[#TIMERS + 1] = fn end }
function RunTimers() local n = 0 while #TIMERS > 0 and n < 500 do n = n + 1; table.remove(TIMERS, 1)() end end
function InCombatLockdown() return combat end
function RegisterStateDriver() end
function UnregisterStateDriver() end
function IsShiftKeyDown() return false end
function Ambiguate(n) return n end
function GetNormalizedRealmName() return "Forever" end
LE_PARTY_CATEGORY_INSTANCE = 2
function IsInInstance() return false end

-- group: me (paladin, leader), a warrior, a mage, another paladin
GROUP = {
    player = { name = "Graham Aton", first = "Graham", class = "PALADIN", leader = true },
    party1 = { name = "Tank Guy", class = "WARRIOR" },
    party2 = { name = "Holy Dude", class = "PALADIN" },
    party3 = { name = "Fire Mage", class = "MAGE" },
}
function IsInRaid() return false end
function IsInGroup() return true end
function GetNumGroupMembers() return 4 end
function UnitExists(u) return GROUP[u] ~= nil end
function GetUnitName(u) return GROUP[u] and GROUP[u].name end
function UnitName(u) return GROUP[u] and (GROUP[u].first or GROUP[u].name) end
function UnitClass(u) local g = GROUP[u]; if g then return g.class, g.class end end
function UnitGUID(u) return GROUP[u] and ("GUID-" .. GROUP[u].name) end
function UnitIsGroupLeader(u) return GROUP[u] and GROUP[u].leader or false end
function UnitIsGroupAssistant() return false end
function UnitIsDeadOrGhost() return false end
function UnitIsConnected() return true end
function UnitIsVisible() return true end

SPELLNAMES = {
    [19742] = "Blessing of Wisdom", [25290] = "Blessing of Wisdom", [19740] = "Blessing of Might", [25291] = "Blessing of Might",
    [20217] = "Blessing of Kings", [1038] = "Blessing of Salvation", [19977] = "Blessing of Light", [20911] = "Blessing of Sanctuary",
    [465] = "Devotion Aura", [10293] = "Devotion Aura", [7294] = "Retribution Aura", [19746] = "Concentration Aura",
}
KNOWN = { [19742] = true, [25290] = true, [19740] = true, [25291] = true, [20217] = true, [465] = true, [10293] = true, [7294] = true }
C_Spell = {
    GetSpellInfo = function(id) if SPELLNAMES[id] then return { name = SPELLNAMES[id], iconID = 1 } end end,
    IsSpellInRange = function() return true end,
}
C_SpellBook = { IsSpellKnown = function(id) return KNOWN[id] or false end }
AURAS = { party1 = { { name = "Blessing of Might", expirationTime = 1000 + 2400 } } }
C_UnitAuras = { GetAuraDataByIndex = function(u, i) local a = AURAS[GROUP[u] and u or ""]; return a and a[i] end }
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    SendAddonMessage = function(p, m, ch, t) SENT[#SENT + 1] = { p, m, ch, t } end,
}
C_AddOns = { IsAddOnLoaded = function() return false end }
SlashCmdList = {}
function print(...) io.write("[print] ", table.concat({ ... }, " "), "\n") end
