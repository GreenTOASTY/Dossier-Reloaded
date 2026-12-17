<p align="center"><img src="OmniView/Media/OmniView.svg" alt="OmniView logo" width="560"></p>

# OmniView

**Your adventure deserves better than a chat log.** OmniView remembers what you do in WoW Forever and turns it into displays you design yourself: in a free workspace and right on your screen.

*Unofficial World of Warcraft addon for WoW Forever. Beta (version 0.x).*

## What you get

| You like to … | OmniView shows you |
|---|---|
| farm | gold per hour, loot value, herbs and ore by place, loot heat maps |
| trade | income and expenses by cause, auction house and vendor sales |
| level and fight | experience per hour, kills, deaths, quests, time in combat |
| travel | your own trail on the map, visited zones, distance and speed |
| collect | achievements, collections, where things were found |
| fight other players | battleground results, honor, duels, encounters, their look as a 3D figure |

- **Ask later.** OmniView records first. Any display you build next month can look back at today.
- **Build it your way.** More than 70 ready-made displays, free shapes and colours, formulas and filters, maps with layers, notes, checklists and stopwatches.
- **A HUD that thinks along.** Displays can appear only in a city, on a battleground, in combat or for some seconds after an event such as valuable loot. Your group stands side by side as 3D figures.
- **Share it.** Send displays and whole pages to friends in the game. Only the layout travels, never your data.
- **Work with AI.** Copy a text export into a chat or ask it to build a display using the OmniView specification. Start with **Chat** for exports and try **Chat, short** if a service rejects a longer message. The Windows Companion can write larger files.
- **Easy start.** Setup by player type, a guided tour and more than 30 short lessons, in English and German.

## Installation

1. Install OmniView from [CurseForge](https://www.curseforge.com/wow/addons/omniview), or download this project as a [ZIP file](https://github.com/GreenTOASTY/OmniView/archive/refs/heads/main.zip).
2. With the ZIP file, unpack it and copy only the folder `OmniView` into `Interface/AddOns` of your WoW Forever installation.
3. Open it with `/omniview`, `/ov` or the minimap button. A short setup asks how you play. `/ov help` opens the help.

Optional: with Auctionator or TradeSkillMaster installed, OmniView uses their prices. Otherwise it uses vendor prices.

## Companion (optional, Windows)

The game limits how much an addon can store. The OmniView Companion runs outside the game and

- moves older data out of the game file and keeps it viewable in the game,
- adds damage, healing and deaths from the game's combat log (`/combatlog`),
- writes large exports and keeps backups.

It works after WoW is closed. An optional switch (off by default) refreshes the combat results every two minutes while you play; they show up after `/reload`. Bug reports and suggestions are sent only when you send them yourself.

- Download: [OmniViewCompanion-windows.zip](https://github.com/GreenTOASTY/OmniView/releases/latest/download/OmniViewCompanion-windows.zip) (all versions: [Releases](https://github.com/GreenTOASTY/OmniView/releases))
- Unzip and start `OmniViewCompanion/OmniViewCompanion.exe`. The program is not signed, so Windows shows "Windows protected your PC" on first start: choose "More info", then "Run anyway".
- Third-party licences are included in the zip under `licenses/`.
- Source code: [`companion`](companion) and [`tools`](tools). You can read it, start it with Python or build the program yourself.

## Principles

- **Passive.** No automation of game actions, no input simulation, no buying, selling, bidding or mailing on your behalf.
- **Local.** Your data stays in the game's SavedVariables and on your computer. No telemetry. The addon sends something only when you share a layout, through the game's own addon messages.
- **Honest.** Protected values are neither stored nor reconstructed. Where the game withholds something, for example inside dungeons and on battlegrounds, the numbers stay empty instead of being guessed.
- **Free.** No ads, no donation requests in the game.

## Feedback

Found a bug or missing something? Use "Report" in the addon window or the [issue tracker](https://github.com/GreenTOASTY/OmniView/issues).

Not affiliated with, endorsed by or supported by Blizzard Entertainment.

## License

Copyright (c) 2026 GreenTOASTY. Addon and Companion are free software under the GNU General Public License, version 3 (GPL-3.0), see [`LICENSE`](LICENSE): you may use, change and share them, as long as you pass on your version with its source code under the same license. Versions up to 0.2.61 were published under the MIT License.
