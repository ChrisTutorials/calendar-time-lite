# Calendar Time Lite — Godot 4 Game Clock, Seasons & Crop Ageing

**Free Lite edition of [Calendar Time](https://christutorials.com/plugins/calendar-time/) (`v2.1.3`) for Godot 4.4–4.8 (2D & 3D).**

One shared in-game clock (`GameClock`) driving custom calendars, seasons, festival event days, crop/machine ageing, day/night cycles, and deterministic save/load — in 100% readable GDScript.

## Links, Demos & Full Edition

- **Plugin Overview & Playable Web Demos:** [Calendar Time on ChrisTutorials.com](https://christutorials.com/plugins/calendar-time/)
- **Setup Guides & GDScript API Reference:** [Calendar Time Docs](https://christutorials.com/docs/calendar-time/)
- **Lite vs. Full Feature Comparison:** [Calendar Time Lite vs. Full](https://christutorials.com/articles/calendar-time-lite-vs-full/)
- **Full Edition & Bundle Info:** [Get Calendar Time Full on ChrisTutorials.com](https://christutorials.com/plugins/calendar-time/) · [All-Plugins Bundle](https://christutorials.com/plugins/bundle/)

<p align="center">
  <img src="https://christutorials.com/storefront/calendar-time/calendar-time-2d-day-night.gif" alt="Calendar Time for Godot 4: 2D village day/night cycle advancing on GameClock" width="640">
</p>

<p align="center">
  <a href="https://christutorials.com/docs/calendar-time/"><strong>Public Guides &amp; API Docs</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://chris-tutorials.itch.io/calendar-time-godot#game_drop"><strong>Play Free Browser Demo</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://chris-tutorials.itch.io/calendar-time-godot"><strong>Full Edition</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://patreon.com/christutorials"><strong>Patreon Supporters</strong></a>
</p>

---

## What Calendar Time Does

- **Shared game clock (`GameClock` & `TimeHost`):** Pause, resume, scale time speed, skip hours/days (sleep transitions), and emit clean minute/hour/day/season signals.
- **Custom calendars & seasons:** Author your own month lengths, week lengths, seasons (Spring/Summer/Autumn/Winter or fantasy eras), and festival/event days as Godot `Resource` files.
- **Crop growth, machines & object ageing (`AgeComponent`):** Attach ageing components to crops, furnaces, crafting machines, or NPCs so they advance accurately across real-time play and multi-day time skips.
- **Deterministic save & load (`TimeSnapshotSerializer`):** Save and restore the exact clock instant, calendar date, speed state, and registered ageing components with built-in calendar compatibility checks.

---

## Free Lite vs. Full Edition

This repository is an automated one-way release mirror of the verified **Free Lite** build from the main plugin repository.

| Feature | Free Lite (this repo) | Full Edition |
|---|---|---|
| Core GDScript runtime (`addons/calendar_time/`) | Included | Included |
| `GameClock`, custom calendars, seasons, event days, `AgeComponent`, save/load | Included | Included |
| Public guides & full API reference ([christutorials.com/docs/calendar-time/](https://christutorials.com/docs/calendar-time/)) | Included | Included |
| Ready-to-instance `MonthTable` Calendar UI & `TimeDial` HUD templates | — | **Included** |
| Complete editable 2D village (dusk lanterns & berry crop growth) + 3D sun/sky day-night demo projects | — | **Included** |
| Royalty-free commercial game license | Included | Included |

---

### Upgrade to Full

You can upgrade Calendar Time to Full in the same Godot project. Back up your project and close Godot. Replace `addons/calendar_time/` with the Full edition’s folder of the same name, then reopen Godot and let it reimport. Keep only one edition installed. See the [official Lite vs. Full guide](https://christutorials.com/articles/calendar-time-lite-vs-full/) for details.

## Quick Start

1. Download the latest zip from **[Releases](https://github.com/ChrisTutorials/calendar-time-lite/releases)** (or copy `addons/calendar_time/` from this repo) into your Godot 4.4–4.8 project's `addons/` folder.
2. Enable **Calendar Time** in **Project → Project Settings → Plugins**.
3. Follow the setup guides at **[christutorials.com/docs/calendar-time/](https://christutorials.com/docs/calendar-time/)**.

---

## When to Use vs. DIY

- **Grid Placement vs editor-only `TileMapLayer`:** Use [Grid Placement](https://github.com/ChrisTutorials/grid-placement-lite) when players place, rotate, move, or demolish objects on a 2D `TileMapLayer` or 3D `GridMap` grid at runtime, with ghost previews, placement validation, and save/load. Use Godot's built-in `TileMapLayer` and editor-authored tilemaps when levels are painted in the editor and you only need static tilemaps/auto-tiles, not runtime placement rules.
- **Calendar Time vs DIY timers:** Use [Calendar Time](https://github.com/ChrisTutorials/calendar-time-lite) when one shared game clock must drive custom calendars, seasons, event days, day/night cycles, crop/machine ageing across time skips, and save/load. A simple Godot `Timer` or hand-rolled countdown is enough when you only need a single cooldown, spawn delay, or time limit, with no calendar, season, ageing, or save-state requirements.
- **Item Vault vs DIY arrays:** Use [Item Vault](https://github.com/ChrisTutorials/item-vault-lite) when items must share one `ItemDefinition` model across inventories, stacks, pickups, weighted drop tables, versioned JSON saves, and the full edition's crafting and shop systems. A plain `Array` or `Dictionary` is enough when you only need a few fixed item counts in a prototype and do not need stacking rules, loot, shops, or save migration.

---

## Get the Full Edition or All 3 Godot 4 Plugins

<p align="center">
  <a href="https://itch.io/s/229154/godot-4-systems-bundle-building-inventory-calendar">
    <img src="https://christutorials.com/storefront/bundle/godot-4-plugin-bundle-card.png" width="680" alt="Godot 4 Plugin Bundle: All 3 plugins (Grid Placement, Calendar Time, Item Vault)">
  </a>
</p>

- **Full Calendar Time:** [chris-tutorials.itch.io/calendar-time-godot](https://chris-tutorials.itch.io/calendar-time-godot)
- **All 3 Godot 4 Plugins Bundle:** [Grid Placement + Calendar Time + Item Vault](https://itch.io/s/229154/godot-4-systems-bundle-building-inventory-calendar)
- **Related Lite repos:** [Grid Placement Lite](https://github.com/ChrisTutorials/grid-placement-lite) · [Item Vault Lite](https://github.com/ChrisTutorials/item-vault-lite)
- **Supporters (paid supporter tiers include download links on Patreon & YouTube Community Posts):** [Patreon](https://patreon.com/christutorials) · [YouTube Membership](https://www.youtube.com/c/ChrisTutorialsYT/join) ([Community Posts](https://www.youtube.com/@ChrisTutorialsYT/posts)) · [Ko-fi](https://ko-fi.com/christutorials)
