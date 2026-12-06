-- Gram Power: who is in the group and which blessings they have.
-- Buffs are read out of combat. In combat Forever hides aura details, so the
-- last readable expiry times keep counting down instead.
local _, ns = ...
local issecret = ns.issecret

ns.roster = {}        -- list of { unit, name, classID, guid }
ns.byClass = {}       -- [classID] = { member, ... }
ns.leaders = {}       -- [name] = true for raid leader / assistants
ns.groupPallys = {}   -- [name] = unit, paladins in my group
local expiry = {}     -- [guid][blessing] = absolute expiry time

local function Safe(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or issecret(v) then return nil end
    return v
end

function ns.MyName()
    return Safe(GetUnitName, "player", true) or UnitName("player")
end

local function UnitList()
    local list = {}
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if IsInRaid() then
        for i = 1, n do list[#list + 1] = "raid" .. i end
    else
        list[1] = "player"
        for i = 1, 4 do
            if UnitExists("party" .. i) then list[#list + 1] = "party" .. i end
        end
    end
    return list
end

function ns.UpdateRoster()
    wipe(ns.roster); wipe(ns.byClass); wipe(ns.leaders); wipe(ns.groupPallys)
    for _, unit in ipairs(UnitList()) do
        local name = Safe(GetUnitName, unit, true)
        local _, class = UnitClass(unit)
        local cid = class and ns.CLASS_ID[class]
        if name and cid then
            local m = { unit = unit, name = name, classID = cid, guid = Safe(UnitGUID, unit) or name }
            ns.roster[#ns.roster + 1] = m
            ns.byClass[cid] = ns.byClass[cid] or {}
            table.insert(ns.byClass[cid], m)
            if Safe(UnitIsGroupLeader, unit) or Safe(UnitIsGroupAssistant, unit) then ns.leaders[name] = true end
            if class == "PALADIN" then ns.groupPallys[name] = unit end
        end
    end
    for _, list in pairs(ns.byClass) do
        table.sort(list, function(a, b) return a.name < b.name end)
    end
end

function ns.IsLeader(name) return ns.leaders[name] == true end
function ns.ImLeader() return ns.leaders[ns.MyName()] == true end

-------------------------------------------------------------------------------
-- buffs
-------------------------------------------------------------------------------
local function ReadAuras(unit)
    -- returns { [blessing] = expiry } or nil when the client won't tell us
    local found = {}
    local now = GetTime()
    for i = 1, 40 do
        local name, exp
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
            if not ok then return nil end
            if not a then break end
            if issecret(a) then return nil end
            local ok2, n, e = pcall(function() return a.name, a.expirationTime end)
            if not ok2 or issecret(n) then return nil end
            name, exp = n, e
        elseif UnitBuff then
            local ok, n, _, _, _, _, e = pcall(UnitBuff, unit, i)
            if not ok or issecret(n) then return nil end
            if not n then break end
            name, exp = n, e
        else
            return nil
        end
        local b = name and ns.blessingByName[name]
        if b then
            if issecret(exp) or not exp or exp == 0 then exp = now + 3600 end
            found[b] = exp
        end
    end
    return found
end

function ns.ScanBuffs()
    if InCombatLockdown() then return end
    for _, m in ipairs(ns.roster) do
        if Safe(UnitIsConnected, m.unit) ~= false then
            local found = ReadAuras(m.unit)
            if found then expiry[m.guid] = found end
        end
    end
end

-- seconds of blessing b left on member m, nil = missing
function ns.Remaining(m, b)
    local t = expiry[m.guid]
    local e = t and t[b]
    if not e then return nil end
    local left = e - GetTime()
    if left <= 0 then return nil end
    return left
end

-- can I cast on this member right now?
function ns.Castable(m, spell)
    local u = m.unit
    if Safe(UnitIsDeadOrGhost, u) then return false end
    if Safe(UnitIsConnected, u) == false then return false end
    if Safe(UnitIsVisible, u) == false then return false end
    if spell then
        local r
        if C_Spell and C_Spell.IsSpellInRange then r = Safe(C_Spell.IsSpellInRange, spell, u)
        elseif IsSpellInRange then r = Safe(IsSpellInRange, spell, u) end
        if r == false or r == 0 then return false end
    end
    return true
end

-- which blessing do I give this member? (single-player override first, then the class)
function ns.MyBlessingFor(m)
    local over = ns.char.normal[m.classID]
    local b = over and over[m.name]
    if b and b > 0 then return b end
    return ns.char.classes[m.classID] or 0
end

-------------------------------------------------------------------------------
-- events
-------------------------------------------------------------------------------
local dirty = true
function ns.StartTracker()
    ns.LoadSpells()
    ns.UpdateRoster()
    ns.ScanBuffs()
    local f = CreateFrame("Frame")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("SPELLS_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("UNIT_AURA")
    f:SetScript("OnEvent", function(_, event)
        if event == "UNIT_AURA" then dirty = true return end
        if event == "SPELLS_CHANGED" then
            ns.LoadSpells()
            if ns.SendSelf then ns.SendSelfSoon() end
        elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
            ns.UpdateRoster()
            if ns.OnRosterChanged then ns.OnRosterChanged() end
        end
        dirty = true
        if ns.UpdateBar then ns.UpdateBar() end
    end)
    local elapsed, sinceScan = 0, 0
    f:SetScript("OnUpdate", function(_, e)
        elapsed = elapsed + e
        if elapsed < 0.5 then return end
        sinceScan = sinceScan + elapsed
        elapsed = 0
        if (dirty or sinceScan > 3) and not InCombatLockdown() then
            ns.ScanBuffs(); dirty = false; sinceScan = 0
        end
        if ns.UpdateBar then ns.UpdateBar() end
    end)
end
