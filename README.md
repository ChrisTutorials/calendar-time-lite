# Calendar Time Lite — Godot 4 Game Clock, Seasons & Crop Ageing

**Free Lite edition of [Calendar Time](https://christutorials.com/plugins/calendar-time/) (`v2.1.2`) for Godot 4.5+ (2D & 3D).**

One shared in-game clock (`GameClock`) driving custom calendars, seasons, festival event days, crop/machine ageing, day/night cycles, and deterministic save/load — in 100% readable GDScript.

<p align="center">
  <img src="https://christutorials.com/storefront/calendar-time/calendar-time-2d-day-night.gif" alt="Calendar Time for Godot 4: 2D village day/night cycle advancing on GameClock" width="640">
</p>

<p align="center">
  <a href="https://christutorials.com/docs/calendar-time/"><strong>Public Guides &amp; API Docs</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://chris-tutorials.itch.io/calendar-time-godot#game_drop"><strong>Play Free Browser Demo</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://chris-tutorials.itch.io/calendar-time-godot"><strong>Full Edition ($15 on itch.io)</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://patreon.com/christutorials"><strong>Patreon Supporters</strong></a>
</p>

---

## What Calendar Time Does

- **Shared game clock (`GameClock` & `TimeHost`):** Pause, resume, scale time speed, skip hours/days (sleep transitions), and emit clean minute/hour/day/season signals.
- **Custom calendars & seasons:** Author your own month lengths, week lengths, seasons (Spring/Summer/Autumn/Winter or fantasy eras), and festival/event days as Godot `Resource` files.
- **Crop growth, machines & object ageing (`AgeComponent`):** Attach ageing components to crops, furnaces, crafting machines, or NPCs so they advance accurately across real-time play and multi-day time skips.
- **Deterministic save & load (`TimeSnapshotSerializer`):** Save and restore the exact clock instant, calendar date, speed state, and registered ageing components with built-in calendar compatibility checks.

---

## Free Lite vs. Full Paid Edition ($15)

This repository is an automated one-way release mirror of the verified **Free Lite** build from the main plugin repository.

| Feature | Free Lite (this repo) | Full Paid Edition ($15) |
|---|---|---|
| Core GDScript runtime (`addons/calendar_time/`) | Included | Included |
| `GameClock`, custom calendars, seasons, event days, `AgeComponent`, save/load | Included | Included |
| Public guides & full API reference ([christutorials.com/docs/calendar-time/](https://christutorials.com/docs/calendar-time/)) | Included | Included |
| Ready-to-instance `MonthTable` Calendar UI & `TimeDial` HUD templates | — | **Included** |
| Complete editable 2D village (dusk lanterns & berry crop growth) + 3D sun/sky day-night demo projects | — | **Included** |
| Royalty-free commercial game license | Included | Included |

---

## Quick Start

1. Download the latest zip from **[Releases](https://github.com/ChrisTutorials/calendar-time-lite/releases)** (or copy `addons/calendar_time/` from this repo) into your Godot 4.5+ project's `addons/` folder.
2. Enable **Calendar Time** in **Project → Project Settings → Plugins**.
3. Follow the setup guides at **[christutorials.com/docs/calendar-time/](https://christutorials.com/docs/calendar-time/)**.

---

## Get the Full Edition or All 3 Godot 4 Plugins ($40 Bundle)

<p align="center">
  <a href="https://itch.io/s/229154/godot-4-plugin-bundle-all-3-plugins">
    <img src="https://christutorials.com/storefront/bundle/godot-4-plugin-bundle-card.png" width="680" alt="Godot 4 Plugin Bundle: All 3 plugins (Grid Placement, Calendar Time, Item Vault) for $40 — save $15 (27% off)">
  </a>
</p>

- **Full Calendar Time ($15 on itch.io):** [chris-tutorials.itch.io/calendar-time-godot](https://chris-tutorials.itch.io/calendar-time-godot)
- **All 3 Godot 4 Plugins Bundle ($40 — save $15):** [Grid Placement + Calendar Time + Item Vault](https://itch.io/s/229154/godot-4-plugin-bundle-all-3-plugins)
- **Supporters (paid supporter tiers include download links on Patreon & YouTube Community Posts):** [Patreon](https://patreon.com/christutorials) · [YouTube Membership](https://www.youtube.com/c/ChrisTutorialsYT/join) ([Community Posts](https://www.youtube.com/@ChrisTutorialsYT/posts)) · [Ko-fi](https://ko-fi.com/christutorials)
