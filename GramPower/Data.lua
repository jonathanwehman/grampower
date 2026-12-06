-- Gram Power: classes, blessings and auras. Numbers match PallyPower's, so the two
-- addons understand each other's assignments.
local _, ns = ...

-- PallyPower's Forever class order (no pet column on Forever)
ns.CLASSES = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
ns.CLASS_ID = {}
for i, c in ipairs(ns.CLASSES) do ns.CLASS_ID[c] = i end
ns.CLASS_ICON = {
    "Interface\\Icons\\ClassIcon_Warrior", "Interface\\Icons\\ClassIcon_Rogue", "Interface\\Icons\\ClassIcon_Priest",
    "Interface\\Icons\\ClassIcon_Druid", "Interface\\Icons\\ClassIcon_Paladin", "Interface\\Icons\\ClassIcon_Hunter",
    "Interface\\Icons\\ClassIcon_Mage", "Interface\\Icons\\ClassIcon_Warlock", "Interface\\Icons\\ClassIcon_Shaman",
}
ns.MAXCLASSES = 9

-- blessings: PallyPower ids 1-6. Ranks are listed high to low (level, spell id).
-- Salvation (4) is left out of the sync on Forever, same as PallyPower Forever.
ns.BLESSINGS = {
    [1] = { short = "Wisdom",    icon = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
            ranks = { 27142, 25290, 19854, 19853, 19852, 19850, 19742 } },
    [2] = { short = "Might",     icon = "Interface\\Icons\\Spell_Holy_FistOfJustice",
            ranks = { 27140, 25291, 19838, 19837, 19836, 19835, 19834, 19740 } },
    [3] = { short = "Kings",     icon = "Interface\\Icons\\Spell_Magic_MageArmor",
            ranks = { 20217 } },
    [4] = { short = "Salvation", icon = "Interface\\Icons\\Spell_Holy_SealOfSalvation",
            ranks = { 1038 }, noSync = true },
    [5] = { short = "Light",     icon = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02",
            ranks = { 27144, 19979, 19978, 19977 } },
    [6] = { short = "Sanctuary", icon = "Interface\\Icons\\Spell_Nature_LightningShield",
            ranks = { 27168, 20914, 20913, 20912, 20911 } },
}
ns.NUM_BLESSINGS = 6

-- auras: PallyPower ids 1-7 (Vanilla set)
ns.AURAS = {
    [1] = { short = "Devotion",      icon = "Interface\\Icons\\Spell_Holy_DevotionAura",  ranks = { 10293, 10292, 1032, 10291, 643, 10290, 465 } },
    [2] = { short = "Retribution",   icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",   ranks = { 10301, 10300, 10299, 10298, 7294 } },
    [3] = { short = "Concentration", icon = "Interface\\Icons\\Spell_Holy_MindSooth",     ranks = { 19746 } },
    [4] = { short = "Shadow Res",    icon = "Interface\\Icons\\Spell_Shadow_SealOfKings", ranks = { 19896, 19895, 19876 } },
    [5] = { short = "Frost Res",     icon = "Interface\\Icons\\Spell_Frost_WizardMark",   ranks = { 19898, 19897, 19888 } },
    [6] = { short = "Fire Res",      icon = "Interface\\Icons\\Spell_Fire_SealOfFire",    ranks = { 19900, 19899, 19891 } },
    [7] = { short = "Sanctity",      icon = "Interface\\Icons\\Spell_Holy_MindVision",    ranks = { 20218 } },
}
ns.NUM_AURAS = 7

-------------------------------------------------------------------------------
-- spell helpers (modern C_ API first, old globals as a fallback, never erroring)
-------------------------------------------------------------------------------
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" then return info.name, info.iconID end
    elseif GetSpellInfo then
        local ok, name, _, icon = pcall(GetSpellInfo, id)
        if ok then return name, icon end
    end
end
ns.SpellName = SpellName

local function Known(id)
    local f = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown or IsPlayerSpell
    if not f then return false end
    local ok, v = pcall(f, id)
    if ok and v and not ns.issecret(v) then return true end
    if IsPlayerSpell and f ~= IsPlayerSpell then
        ok, v = pcall(IsPlayerSpell, id)
        if ok and v and not ns.issecret(v) then return true end
    end
    return false
end
ns.Known = Known

-- how many ranks of a spell list the player knows (0 = not known). Sent to PallyPower as "rank".
local function KnownRanks(list)
    local n = 0
    for _, id in ipairs(list) do if Known(id) then n = n + 1 end end
    return n
end

-- names (rank-free) are what we cast and what we look for on buffs
function ns.LoadSpells()
    ns.isPally = select(2, UnitClass("player")) == "PALADIN"
    ns.blessingByName = {}
    for i = 1, ns.NUM_BLESSINGS do
        local b = ns.BLESSINGS[i]
        for _, id in ipairs(b.ranks) do
            local name, icon = SpellName(id)
            if name then
                b.name = b.name or name
                ns.blessingByName[name] = i
            end
        end
        b.known = KnownRanks(b.ranks)
        if b.noSync then b.syncRank = 0 else b.syncRank = b.known end
    end
    for i = 1, ns.NUM_AURAS do
        local a = ns.AURAS[i]
        for _, id in ipairs(a.ranks) do
            local name = SpellName(id)
            if name then a.name = a.name or name end
        end
        a.known = KnownRanks(a.ranks)
    end
end

function ns.BlessingKnown(i) local b = ns.BLESSINGS[i]; return b and (b.known or 0) > 0 end
function ns.AuraKnown(i) local a = ns.AURAS[i]; return a and (a.known or 0) > 0 end
