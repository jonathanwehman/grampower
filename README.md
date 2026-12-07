# Gram Power

**Version 1.2.1** · WoW Forever (Interface 16001)

A paladin blessings bar in the Gram look (dark grey, thin black borders, Expressway, pink accent), the same family as Gram Frames, Gram Combat and Gram Trinkets.

It **speaks PallyPower's language**, so you can run Gram Power while the rest of your raid runs PallyPower: assignments go both ways, and the raid leader can set your blessings from either addon.

## What it does
- **Slim bar:** one row per class you bless. Class icon, blessing icon, time left (green / yellow when it's time to rebuff), and a red number for how many still need it.
- **Left-click a row:** blesses whoever in that class needs it most (missing first, then the lowest timer, skipping anyone out of range or dead).
- **Hover a row:** a list of everyone in that class pops out with their own timer. Click a name to bless just them.
- **Aura row:** your assigned aura, click to cast it.
- **Right-click anything:** opens the Blessings window.
- **Blessings window:** every paladin in your group down the side, classes across the top. Click a square for the next blessing, Shift-click to go back, right-click to clear. **Auto Assign** hands out different blessings to each paladin. Each paladin is tagged **Gram Power**, **PallyPower** or **No PallyPower**, so you can see who can't sync.
- **Settings (/gp):** row size, spacing, scale, which way rows grow, background color and opacity, border, font, rebuff time, hide in combat, show when solo.

## Commands
- `/gp` settings
- `/gp assign` blessings window
- Drag the little pink handle on the bar to move it (or `/gp unlock`, then `/gp lock`)
- `/gp who` who in your group runs PallyPower / Gram Power
- `/gp reset` settings back to default

## Install
Download `GramPower.zip`, unzip it into `World of Warcraft\_forever_\Interface\AddOns`, then `/reload`.

You don't need PallyPower installed. If you keep both turned on you'll just have two bars; turn PallyPower off.

## Notes
- Forever has no Greater Blessings yet, so every blessing is a single 60-minute cast. That's why left-click goes player by player.
- In combat, Forever hides buff details from addons. Gram Power keeps counting down from the last time it could read them, and picks new targets again once combat ends.
- Expressway is picked up from EllesmereUI / ElvUI if you have it. It's a paid font, so it isn't included.

Inspired by **CowClassic** and his clean, minimal UI and addons (Cow's Toolkit, Cow's Summons). He's a huge inspiration for every Gram addon. Catch him on Twitch: [twitch.tv/cowclassic](https://www.twitch.tv/cowclassic)

Thanks to the PallyPower team (Aznamir, Dyaxler, Es, gallantron; Forever port by Pallyblaze and Laxativum) for the sync format this talks to.
