-- Gram Power: talks PallyPower's language ("PLPWR" addon messages), so paladins
-- running PallyPower and paladins running Gram Power share one set of assignments.
local _, ns = ...

local PREFIX = "PLPWR"
ns.pallys = {}      -- [name] = { addon, blessings = {[b]=rank}, auras = {[a]=rank}, classes = {[cid]=b}, aura, normal, freeAssign, seen }

local function P(name)
    local p = ns.pallys[name]
    if not p then
        p = { blessings = {}, auras = {}, classes = {}, normal = {}, aura = 0 }
        ns.pallys[name] = p
    end
    return p
end
ns.PallyInfo = P

-- names: drop a "-Realm" that matches our realm; Forever "First Last" names stay whole
local myRealm
local function Clean(name)
    if not name then return nil end
    local base, realm = strsplit("-", name)
    myRealm = myRealm or (GetNormalizedRealmName and GetNormalizedRealmName())
    if realm and realm ~= myRealm then return name end
    if base == UnitName("player") then return ns.MyName() end
    return base
end
local function Wire(name) return (name:gsub(" ", "_")) end
local function Unwire(name) return (name:gsub("_", " ")) end

-------------------------------------------------------------------------------
-- sending (spaced out a little so a burst never trips the chat throttle)
-------------------------------------------------------------------------------
local queue, sending = {}, false
local function Channel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and IsInInstance() then
        return "INSTANCE_CHAT"
    end
    return IsInRaid() and "RAID" or "PARTY"
end
local function Pump()
    local item = table.remove(queue, 1)
    if not item then sending = false return end
    if IsInGroup() then
        local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
        if item.target then pcall(send, PREFIX, item.msg, "WHISPER", item.target)
        else pcall(send, PREFIX, item.msg, Channel()) end
    end
    C_Timer.After(0.15, Pump)
end
function ns.Send(msg, target)
    if not IsInGroup() then return end
    queue[#queue + 1] = { msg = msg, target = target }
    if not sending then sending = true; Pump() end
end

-------------------------------------------------------------------------------
-- my own info
-------------------------------------------------------------------------------
function ns.SendSelf(target)
    if not IsInGroup() then return end
    local me = ns.MyName()
    if ns.ImLeader() then ns.Send("PPLEADER " .. me) end
    if not ns.isPally then return end

    local s = ""
    for i = 1, 6 do
        local b = ns.BLESSINGS[i]
        local r = b and b.syncRank or 0
        if r > 0 then s = s .. ("%x0"):format(math.min(15, r)) else s = s .. "nn" end
    end
    s = s .. "@"
    for i = 1, ns.MAXCLASSES do
        local b = ns.char.classes[i] or 0
        s = s .. (b > 0 and tostring(b) or "n")
    end
    ns.Send("SELF " .. s, target)

    s = ""
    for i = 1, ns.NUM_AURAS do
        local r = ns.AURAS[i].known or 0
        if r > 0 then s = s .. ("%x0"):format(math.min(15, r)) else s = s .. "nn" end
    end
    ns.Send("ASELF " .. s .. "@" .. (ns.char.aura or 0), target)

    local list = {}
    for cid, names in pairs(ns.char.normal) do
        for tname, b in pairs(names) do
            if b and b > 0 then list[#list + 1] = ("%s %d %s %d"):format(Wire(me), cid, Wire(tname), b) end
        end
    end
    for i = 1, #list, 5 do
        ns.Send("NASSIGN " .. table.concat(list, "@", i, math.min(i + 4, #list)), target)
    end
    ns.Send(("FREEASSIGN %s | SYMCOUNT 0 | COOLDOWNS:n:n:n:n"):format(ns.db.freeAssign and "YES" or "NO"), target)
    ns.Send("GPVER " .. ns.version, target)

    -- keep my own row in the table the assignment window reads
    local p = P(me)
    p.addon = "Gram Power"; p.seen = GetTime(); p.freeAssign = ns.db.freeAssign
    for i = 1, ns.NUM_BLESSINGS do p.blessings[i] = ns.BLESSINGS[i].known end
    for i = 1, ns.NUM_AURAS do p.auras[i] = ns.AURAS[i].known end
    p.classes = ns.char.classes; p.aura = ns.char.aura; p.normal = ns.char.normal
end

local soon
function ns.SendSelfSoon()
    if soon then return end
    soon = true
    C_Timer.After(1.5, function() soon = false; ns.SendSelf() end)
end

-------------------------------------------------------------------------------
-- changing assignments
-------------------------------------------------------------------------------
-- may I change this paladin's blessings?
function ns.CanEdit(name)
    if name == ns.MyName() then return true end
    if ns.ImLeader() then return true end
    local p = ns.pallys[name]
    return p and p.freeAssign or false
end

function ns.SetClassBlessing(name, cid, b)
    if not ns.CanEdit(name) then return end
    b = b or 0
    if name == ns.MyName() then ns.char.classes[cid] = b end
    P(name).classes[cid] = b
    ns.Send(("ASSIGN %s %d %d"):format(name, cid, b))
    if ns.UpdateBar then ns.UpdateBar(true) end
    if ns.RefreshAssign then ns.RefreshAssign() end
end

function ns.SetAura(name, a)
    if not ns.CanEdit(name) then return end
    a = a or 0
    if name == ns.MyName() then ns.char.aura = a end
    P(name).aura = a
    ns.Send(("AASSIGN %s %d"):format(name, a))
    if ns.UpdateBar then ns.UpdateBar(true) end
    if ns.RefreshAssign then ns.RefreshAssign() end
end

function ns.ClearAll()
    if ns.ImLeader() then
        for name, p in pairs(ns.pallys) do wipe(p.classes); p.aura = 0; wipe(p.normal) end
        ns.Send("CLEAR")
    end
    wipe(ns.char.classes); ns.char.aura = 0; wipe(ns.char.normal)
    ns.SendSelf()
    if ns.UpdateBar then ns.UpdateBar(true) end
    if ns.RefreshAssign then ns.RefreshAssign() end
end

-------------------------------------------------------------------------------
-- receiving
-------------------------------------------------------------------------------
local function Allowed(sender, target)
    return target == sender or ns.IsLeader(sender)
        or (target == ns.MyName() and ns.db.freeAssign)
        or (target ~= ns.MyName() and P(target).freeAssign)
end

local function ApplyMine(name)
    -- someone changed MY assignments: copy them into my saved settings
    if name ~= ns.MyName() then return end
    local p = P(name)
    ns.char.classes = p.classes
    ns.char.aura = p.aura
    ns.char.normal = p.normal
end

local function Parse(sender, msg)
    local me = ns.MyName()
    local leaderName = msg:match("^PPLEADER (.+)")
    if leaderName then ns.leaders[Clean(leaderName)] = true return end
    if sender == me then return end

    if msg == "REQ" then
        ns.SendSelf(IsInRaid() and nil or sender)
        return
    end

    local nums, assign = msg:match("^SELF ([0-9a-fn]*)@([0-9n]*)")
    if nums then
        local p = P(sender)
        p.seen = GetTime()
        p.addon = p.addon or "PallyPower"
        wipe(p.blessings)
        for i = 1, 6 do
            local r = nums:sub(i * 2 - 1, i * 2 - 1)
            if r ~= "" and r ~= "n" then p.blessings[i] = tonumber(r, 16) end
        end
        p.classes = {}
        for i = 1, ns.MAXCLASSES do
            local c = assign:sub(i, i)
            p.classes[i] = (c == "" or c == "n") and 0 or tonumber(c) or 0
        end
        return
    end

    local anums, aura = msg:match("^ASELF ([0-9a-fn]*)@([0-9n]*)")
    if anums then
        local p = P(sender)
        wipe(p.auras)
        for i = 1, ns.NUM_AURAS do
            local r = anums:sub(i * 2 - 1, i * 2 - 1)
            if r ~= "" and r ~= "n" then p.auras[i] = tonumber(r, 16) end
        end
        p.aura = tonumber(aura) or 0
        return
    end

    local name, cid, b = msg:match("^ASSIGN (.+) (%d+) (%d+)$")
    if name then
        name = Clean(name)
        if not Allowed(sender, name) then return end
        P(name).classes[tonumber(cid)] = tonumber(b)
        ApplyMine(name)
        return
    end

    local pname, pa = msg:match("^PASSIGN (.+)@([0-9n]*)")
    if pname then
        pname = Clean(pname)
        if not Allowed(sender, pname) then return end
        local p = P(pname)
        for i = 1, ns.MAXCLASSES do
            local c = pa:sub(i, i)
            p.classes[i] = (c == "" or c == "n") and 0 or tonumber(c) or 0
        end
        ApplyMine(pname)
        return
    end

    local mname, mb = msg:match("^MASSIGN (.+) (%d+)$")
    if mname then
        mname = Clean(mname)
        if not Allowed(sender, mname) then return end
        local p = P(mname)
        for i = 1, ns.MAXCLASSES do p.classes[i] = tonumber(mb) end
        ApplyMine(mname)
        return
    end

    if msg:find("^NASSIGN ") then
        for pn, c, tn, sk in msg:sub(9):gmatch("([^@]*) ([^@]*) ([^@]*) ([^@]*)") do
            local who = Clean(Unwire(pn))
            if Allowed(sender, who) then
                local p = P(who)
                local cnum = tonumber(c)
                if cnum then
                    p.normal[cnum] = p.normal[cnum] or {}
                    local v = tonumber(sk) or 0
                    p.normal[cnum][Unwire(tn)] = v > 0 and v or nil
                end
                ApplyMine(who)
            end
        end
        return
    end

    local aname, aa = msg:match("^AASSIGN (.+) (%d+)$")
    if aname then
        aname = Clean(aname)
        if not Allowed(sender, aname) then return end
        P(aname).aura = tonumber(aa) or 0
        ApplyMine(aname)
        return
    end

    if msg:find("^CLEAR") then
        if ns.IsLeader(sender) then
            for _, p in pairs(ns.pallys) do
                for i = 1, ns.MAXCLASSES do p.classes[i] = 0 end
                wipe(p.normal)
                if not msg:find("SKIP") then p.aura = 0 end
            end
            wipe(ns.char.classes); wipe(ns.char.normal)
            if not msg:find("SKIP") then ns.char.aura = 0 end
            P(me).classes = ns.char.classes
        end
        return
    end

    local gv = msg:match("^GPVER (.+)")
    if gv then
        local p = P(sender); p.addon = "Gram Power"; p.version = gv; p.seen = GetTime()
        return
    end

    if msg:find("FREEASSIGN YES") then P(sender).freeAssign = true
    elseif msg:find("FREEASSIGN NO") then P(sender).freeAssign = false end
end

-------------------------------------------------------------------------------
function ns.OnRosterChanged()
    -- forget paladins who left
    for name in pairs(ns.pallys) do
        if name ~= ns.MyName() and not ns.groupPallys[name] then ns.pallys[name] = nil end
    end
    local inGroup = IsInGroup()
    if inGroup and not ns.wasInGroup then
        ns.Send("REQ")
    end
    ns.wasInGroup = inGroup
    if inGroup then ns.SendSelfSoon() end
    if ns.RefreshAssign then ns.RefreshAssign() end
end

function ns.StartComm()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    elseif RegisterAddonMessagePrefix then
        RegisterAddonMessagePrefix(PREFIX)
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent", function(_, _, prefix, msg, channel, source)
        if prefix ~= PREFIX or not msg or not source then return end
        if ns.issecret(msg) or ns.issecret(source) then return end
        if channel ~= "PARTY" and channel ~= "RAID" and channel ~= "INSTANCE_CHAT" and channel ~= "WHISPER" then return end
        local sender = Clean(Ambiguate and Ambiguate(source, "none") or source)
        local ok, err = pcall(Parse, sender, msg)
        if not ok and ns.debug then ns.Print(err) end
        if ns.RefreshAssign then ns.RefreshAssign() end
        if ns.UpdateBar then ns.UpdateBar(true) end
    end)
    local me = ns.MyName()
    P(me).addon = "Gram Power"
    ns.SendSelf()
    ns.wasInGroup = IsInGroup()
    if ns.wasInGroup then ns.Send("REQ") end
end

-- /gp who: which paladins run what
function ns.PrintWho()
    local any = false
    for name in pairs(ns.groupPallys) do
        any = true
        local p = ns.pallys[name]
        local what = (name == ns.MyName() and "Gram Power") or (p and p.addon) or "|cffff5555no PallyPower|r"
        ns.Print(("%s: %s"):format(name, what))
    end
    if not any then ns.Print("no paladins in your group.") end
end
