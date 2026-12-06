# Gram Power: notes for Claude

Jonathan is not technical: keep reports short and plain. Same family as Gram Frames, Gram Combat and Gram Trinkets: same look (dark grey, thin black borders, Expressway, pink ff4fa3). The settings window kit in `GramPower/Options.lua` is copied from Gram Trinkets: keep them in step.

Gram Power talks PallyPower's "PLPWR" addon messages (SELF, ASELF, ASSIGN, PASSIGN, MASSIGN, NASSIGN, AASSIGN, CLEAR, REQ, PPLEADER, FREEASSIGN). Forever names have a space ("First Last"); NASSIGN sends it as "_". Reference: github.com/AznamirWoW/PallyPower (has the Forever port).

## Test before every push
`texlua tools/test.lua` from the repo root (fake WoW client in `tools/mockwow.lua`). It must say ALL PASSED.

## Every build / release
1. Bump `## Version:` in `GramPower/GramPower.toc`, `ns.version` in `GramPower/Core.lua`, the `Version` line in `README.md`. Add a `CHANGELOG.md` entry.
2. Rebuild the zip from the repo root: `rm -f GramPower.zip && zip -qr GramPower.zip GramPower -x '*.ttf' '*.otf' '*Expressway*'` and check `unzip -l` has no font files.
3. Commit as `Jon <jonathan.wehman@gmail.com>`, push to main, check the live zip, then upload the zip as a new file on CurseForge (project 1856445, created Dec 2026, Class > Paladin; no upload workflow yet).
4. Remind Jonathan: replace the folder in `_forever_\Interface\AddOns`, then /reload.
