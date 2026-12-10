# Dossier Reloaded

**Unofficial, work in progress fork of the World of Warcraft addon Dossier for WoW Forever.**

Dossier Reloaded extends Dossier with a passive, local event journal: wallet changes, vendor, auction house, mail and trade receipts the player triggers themself, item variants, bag and bank observations, crafting and consumption. The long-term goal is a passive "flight recorder" of the player's own gameplay that can later be exported for offline analysis.

## Status

- Work in progress. Expect breaking changes, missing features and bugs.
- Development builds are published here before they are used in game. Each commit on `main` is the exact addon code of one build (see `## Version` in `Dossier/Dossier.toc`).
- Not affiliated with, endorsed by or supported by Blizzard Entertainment or the authors of the original Dossier addon.

## Origin and license

This is a modified fork of **Dossier** (formerly AIExport), version 2.2.18, published on CurseForge and in [cyork95/wow-forever-command-center](https://github.com/cyork95/wow-forever-command-center) (`addon/Dossier`). The original code is licensed under the MIT License, Copyright (c) 2026 AIExport. The unchanged license text is in [`Dossier/LICENSE`](Dossier/LICENSE) and applies to this fork as well.

Main differences from the original:

- New passive journal modules in `Dossier/Journal/` (economy, mail and trade receipts, inventory and item history).
- Optional companion adapters that read other addons' data, the third-party flight point cache, combat chat based kill counting and automatic screenshots are disabled in this fork for now. Previously recorded kill history stays readable.
- Bundled image files were replaced by a standard game icon.

## Principles

- Passive only: no automation of game actions, no input simulation, no buying, selling, bidding or mailing on the player's behalf.
- Data stays local in the game's SavedVariables. No network communication, no telemetry.
- Restricted or protected values reported by the client are not stored or reconstructed.
- Free, no ads, no donation requests in game.

## Installation

Copy the `Dossier` folder into `Interface/AddOns` of your WoW Forever installation. It replaces an existing Dossier installation and keeps its saved data (`DossierDB`, `DossierDBChar`). Use `/dossier` in game.
