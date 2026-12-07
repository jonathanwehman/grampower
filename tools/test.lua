-- texlua tools/test.lua  (from the repo root)
dofile("tools/mockwow.lua")
local ns = {}
local files = { "Core", "Data", "Tracker", "Comm", "Bar", "Assign", "Credit", "Options" }
for _, f in ipairs(files) do
    local fn = assert(loadfile("GramPower/" .. f .. ".lua"))
    fn("GramPower", ns)
end
local fails = 0
local function check(cond, what) if cond then print("PASS " .. what) else fails = fails + 1; print("FAIL " .. what) end end

Fire("ADDON_LOADED", "GramPower")
Fire("PLAYER_LOGIN")
RunTimers()
check(ns.isPally, "knows I'm a paladin")
check(ns.BLESSINGS[3].known == 1 and ns.BLESSINGS[5].known == 0, "reads known blessings")
check(#ns.roster == 4, "roster has 4 people")

-- what did we send at login?
local sentText = {}
for _, s in ipairs(SENT) do sentText[#sentText + 1] = s[2] end
print("  sent: " .. table.concat(sentText, " | "))

-- PallyPower's own parse patterns must read our SELF/ASELF
local selfMsg, aselfMsg
for _, m in ipairs(sentText) do
    if m:find("^SELF") then selfMsg = m end
    if m:find("^ASELF") then aselfMsg = m end
end
local _, _, numbers, assign = (selfMsg or ""):find("SELF ([0-9a-fn]*)@([0-9n]*)")
check(numbers and #numbers == 12 and assign and #assign == 9, "SELF reads in PallyPower: " .. tostring(selfMsg))
local _, _, an, aa = (aselfMsg or ""):find("ASELF ([0-9a-fn]*)@([0-9n]*)")
check(an and #an == 14 and aa, "ASELF reads in PallyPower: " .. tostring(aselfMsg))

-- another paladin running PallyPower says hello
local function Msg(from, m) Fire("CHAT_MSG_ADDON", "PLPWR", m, "PARTY", from) end
Msg("Holy Dude", "SELF 107010nn1010@n2nnnnnnn")
Msg("Holy Dude", "ASELF 1010nnnnnnnnnn@3")
Msg("Holy Dude", "FREEASSIGN NO | SYMCOUNT 0 | COOLDOWNS:n:n:n:n")
local hd = ns.pallys["Holy Dude"]
check(hd and hd.addon == "PallyPower", "spots PallyPower user")
check(hd and hd.classes[2] == 2, "reads their assignments (rogues = Might)")
check(hd and hd.blessings[3] == 1 and not hd.blessings[4], "reads their spells")
check(hd and hd.aura == 3, "reads their aura")

-- I'm the leader: assign them Kings on warriors
SENT = {}
ns.SetClassBlessing("Holy Dude", 1, 3)
RunTimers()
check(SENT[1] and SENT[1][2] == "ASSIGN Holy Dude 1 3", "sends ASSIGN for other paladin: " .. tostring(SENT[1] and SENT[1][2]))
-- PallyPower's ASSIGN pattern on that
local _, _, n1, c1, s1 = ("ASSIGN Holy Dude 1 3"):find("^ASSIGN (.*) (.*) (.*)")
check(n1 == "Holy Dude" and c1 == "1" and s1 == "3", "PallyPower reads the two-word name")

-- someone (not leader) tries to change mine: refused
ns.char.classes[6] = 2
Msg("Holy Dude", "ASSIGN Graham Aton 6 1")
check(ns.char.classes[6] == 2, "non-leader can't change my blessings")

-- my own assignments + bar
ns.SetClassBlessing("Graham Aton", 1, 2)   -- warriors: Might
ns.SetClassBlessing("Graham Aton", 7, 1)   -- mages: Wisdom
ns.SetAura("Graham Aton", 1)
RunTimers()
ns.ScanBuffs()
ns.UpdateBar(true)
local r1 = _G.GramPowerClass1
check(r1 and r1:IsShown() and r1._attrs.spell1 == "Blessing of Might" and r1._attrs.unit1 == "party1", "warrior row casts Might on Tank Guy")
check(r1.time._text and r1.time._text ~= "" , "warrior row shows time left: " .. tostring(r1.time._text))
local r7 = _G.GramPowerClass7
check(r7:IsShown() and r7.time._text == "need", "mage row says need when nobody has it")
check(_G.GramPowerAura:IsShown() and _G.GramPowerAura._attrs.spell1 == "Devotion Aura", "aura row casts Devotion")
check(not _G.GramPowerClass2:IsShown(), "no rogue row (no rogues)")

-- hover flyout
Enter(r1)
check(_G.GramPowerFlyout:IsShown() and _G.GramPowerPlayer1._attrs.unit1 == "party1", "player list opens with Tank Guy")
Update(_G.GramPowerFlyout, 1)
check(not _G.GramPowerFlyout:IsShown(), "player list closes when mouse leaves")

-- combat: nothing secure may change, text keeps updating
combat = true
Fire("PLAYER_REGEN_DISABLED")
AdvanceTime(60)
local ok, err = pcall(ns.UpdateBar, true)
check(ok, "bar update in combat is safe " .. tostring(err))
ok, err = pcall(ns.SetClassBlessing, "Graham Aton", 3, 3)
check(ok, "changing blessings in combat doesn't error " .. tostring(err))
combat = false
Fire("PLAYER_REGEN_ENABLED")
ns.UpdateBar()

-- right-click opens the assignment window; click cells
Click(r1, "RightButton", true)  -- down: ignored
Click(r1, "RightButton", false)
check(_G.GramPowerAssign and _G.GramPowerAssign:IsShown(), "right-click opens Blessings window")
ns.AutoAssign()
RunTimers()
print("  my classes after auto:", table.concat({ ns.char.classes[1], ns.char.classes[3], ns.char.classes[7] }, ","),
      " holy dude:", table.concat({ hd.classes[1], hd.classes[3], hd.classes[7] }, ","))
check(ns.char.classes[1] ~= hd.classes[1], "auto gives different blessings to each paladin")

-- settings window opens and a slider/toggle works
SlashCmdList.GRAMPOWER("")
check(_G.GramPowerPanel and _G.GramPowerPanel:IsShown(), "/gp opens settings")
-- the CowClassic line: click it, the link box opens
local cowBtn
for _, f in ipairs(FRAMES) do if type(rawget(f, "label")) == "table" and f.label._text and f.label._text:find("CowClassic") then cowBtn = f end end
check(cowBtn ~= nil, "settings show the CowClassic credit")
Click(cowBtn)
check(_G.GramCowLink and _G.GramCowLink:IsShown() and _G.GramCowLink.eb._text == "https://www.twitch.tv/cowclassic", "clicking it opens his Twitch link to copy")
ns.Set("growth", "UP"); ns.Set("opacity", 40); ns.Set("locked", true)
SlashCmdList.GRAMPOWER("who")
-- moving: drag the handle, a refresh mid-drag must not snap it back
local h = _G.GramPowerHandle
check(h and h:IsShown(), "drag handle shows")
local moved = false
_G.GramPowerBar.StartMoving = function() moved = true end
h._scripts.OnDragStart(h)
check(moved and _G.GramPowerBar.moving, "dragging the handle moves the bar (even while locked)")
local before = _G.GramPowerBar._point
ns.UpdateBar(true)
check(_G.GramPowerBar._point == before, "a refresh while dragging doesn't snap the bar back")
h._scripts.OnDragStop(h)
check(not _G.GramPowerBar.moving and ns.db.point, "drop saves the new spot")
ns.ApplySkin("Clear")
check(ns.db.opacity == 0 and ns.db.border == 0 and ns.db.skin == "Clear", "Clear skin: icons only")
ns.ApplySkin("Gram")
check(ns.db.opacity == 75 and ns.db.border == 1, "Gram skin back to dark grey")
check(#ns.TextureChoices() >= 1 and ns.Texture() == ns.FLAT, "texture list works without shared media")
ns.Set("growth", "RIGHT")
local p1 = { _G.GramPowerClass1:GetPoint() }
check(_G.GramPowerBar:GetWidth() > _G.GramPowerBar:GetHeight(), "side by side: bar is wide")
ns.Set("growth", "DOWN")

-- leader CLEAR from PallyPower
GROUP.party2.leader = true; GROUP.player.leader = false
Fire("GROUP_ROSTER_UPDATE")
RunTimers()
Msg("Holy Dude", "CLEAR")
check((ns.char.classes[1] or 0) == 0, "leader CLEAR wipes my blessings")
-- leader assigns me
Msg("Holy Dude", "ASSIGN Graham Aton 7 3")
check(ns.char.classes[7] == 3, "leader can set my blessings")
Msg("Holy Dude", "NASSIGN Graham_Aton 1 Tank_Guy 6")
check(ns.char.normal[1] and ns.char.normal[1]["Tank Guy"] == 6, "per-player assignment with two-word names")

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
