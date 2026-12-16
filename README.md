# Calendar Time Lite — Godot 4 Game Clock, Seasons & Crop Ageing

**Free Lite edition of [Calendar Time](https://christutorials.com/plugins/calendar-time/?utm_source=github&utm_medium=readme) (`v2.1.3`) for Godot 4.5–4.8 (verified on Godot 4.8, 2D & 3D) — 100% pure GDScript source.**

One shared in-game clock (`GameClock`) driving custom calendars, seasons, festival event days, crop/machine ageing, day/night cycles, and deterministic save/load — written in pure, readable GDScript source with zero external dependencies.

<p align="center">
  <img src="https://christutorials.com/storefront/calendar-time/calendar-time-2d-day-night.gif" alt="Calendar Time for Godot 4: 2D village day/night cycle advancing on GameClock" width="640">
</p>

<p align="center">
  <a href="https://christutorials.com/docs/calendar-time/?utm_source=github&utm_medium=readme"><strong>Public Guides &amp; API Docs</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://chris-tutorials.itch.io/calendar-time-godot#game_drop"><strong>Play Free Browser Demo</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://chris-tutorials.itch.io/calendar-time-godot"><strong>Full Edition on itch.io</strong></a> &nbsp;&middot;&nbsp;
  <a href="https://www.patreon.com/christutorials"><strong>Patreon Creator Pro</strong></a>
</p>

---

## What Calendar Time Does

- **Shared game clock (`GameClock` & `TimeHost`):** Pause, resume, scale time speed, skip hours/days (sleep transitions), and emit clean minute/hour/day/season signals.
- **Custom calendars & seasons:** Author your own month lengths, week lengths, seasons (Spring/Summer/Autumn/Winter or fantasy eras), and festival/event days as Godot `Resource` files.
- **Crop growth, machines & object ageing (`AgeComponent`):** Attach ageing components to crops, furnaces, crafting machines, or NPCs so they advance accurately across real-time play and multi-day time skips.
- **Deterministic save & load (`TimeSnapshotSerializer`):** Save and restore the exact clock instant, calendar date, speed state, and registered ageing components with built-in calendar compatibility checks.

---

## When to Use Calendar Time vs. Custom Godot Timers

Use built-in Godot `Timer` nodes or a simple `_process(delta)` float accumulator when you only need short-lived cooldowns, animation delays, or arcade countdowns that do not persist across days or sleep skips.

Use **Calendar Time** when your game relies on a shared world clock where multiple systems must stay synchronized:

| Requirement | Custom Godot `Timer` / `_process` | Calendar Time (`v2.1.3`) |
|---|---|---|
| Simple ability cooldowns or one-off delays | Best fit | Overkill |
| Custom months, weekdays, seasons & festival days | Manual date math & edge cases | Built-in `Resource`-based calendar definitions |
| Sleep transitions & multi-day fast-forward skips | Easy to desync crops/machines | Single clock skip updates all `AgeComponent` nodes accurately |
| Day/night lighting, NPC schedules & world events | Custom signal plumbing | Signal-driven minute/hour/day/season events via `GameClock` |
| Deterministic save/load across sessions | Hand-rolled serialization | Built-in `TimeSnapshotSerializer` with compatibility checks |

---

## Free Lite vs. Full Paid Edition

This repository is an automated one-way release mirror of the verified **Free Lite** build (`v2.1.3`, Godot 4.5–4.8, pure GDScript source) from the main plugin repository. Check [itch.io](https://chris-tutorials.itch.io/calendar-time-godot) for current pricing and seasonal sales.

| Feature | Free Lite (this repo) | Full Paid Edition |
|---|---|---|
| Core pure GDScript runtime (`addons/calendar_time/`) | Included | Included |
| `GameClock`, custom calendars, seasons, event days, `AgeComponent`, save/load | Included | Included |
| Public guides & full API reference ([christutorials.com/docs/calendar-time/](https://christutorials.com/docs/calendar-time/?utm_source=github&utm_medium=readme)) | Included | Included |
| Ready-to-instance `MonthTable` Calendar UI & `TimeDial` HUD templates | — | **Included** |
| Complete editable 2D village (dusk lanterns & berry crop growth) + 3D sun/sky day-night demo projects | — | **Included** |
| Royalty-free commercial game license | Included | Included |

---

## Quick Start

1. Download the latest zip from **[Releases](https://github.com/ChrisTutorials/calendar-time-lite/releases)** (or copy `addons/calendar_time/` from this repo) into your Godot 4.5–4.8 project's `addons/` folder.
2. Enable **Calendar Time** in **Project → Project Settings → Plugins**.
3. Follow the setup guides at **[christutorials.com/docs/calendar-time/](https://christutorials.com/docs/calendar-time/?utm_source=github&utm_medium=readme)**.

---

## FAQ

**Can I define custom calendars, seasons, and day/night cycles?**
Yes. Month lengths, week lengths, season boundaries, and recurring festival or event days are authored as Godot `Resource` files. `GameClock` exposes normalized day progress and time-of-day signals so you can drive 2D `CanvasModulate`/lanterns or 3D `DirectionalLight3D`/sky shaders cleanly.

**How do signal-driven scheduling and crop or machine ageing work during time skips?**
`GameClock` emits minute, hour, day, and season signals for schedules and world triggers. Entities with an `AgeComponent` (crops, furnaces, crafting stations, NPCs) calculate elapsed time from the shared clock, so sleeping through the night or skipping multiple days advances growth and processing deterministically without frame-rate drift.

**Does Calendar Time support save and load out of the box?**
Yes. `TimeSnapshotSerializer` serializes and restores the exact clock instant, calendar date, time-scale state, and registered `AgeComponent` states, including calendar compatibility checks so saved games fail safely if a calendar definition changes.

**Can I use Calendar Time Lite or the Full Edition in a commercial game?**
Yes. Both the Free Lite edition in this repository and the Full Paid edition on itch.io include a royalty-free commercial game license with 100% pure GDScript source.

---

## Complete Godot 4 Systems Suite (Free Lite Editions)

All three plugins are built in pure GDScript for Godot 4.5–4.8 (verified on Godot 4.8) and work independently or together:

| Plugin | Free Lite Repo (GitHub) | Plugin Page & Docs | Full Edition (itch.io) |
|---|---|---|---|
| **Calendar Time** (Game clock, seasons, crop ageing) | [calendar-time-lite](https://github.com/ChrisTutorials/calendar-time-lite) | [christutorials.com/plugins/calendar-time](https://christutorials.com/plugins/calendar-time/?utm_source=github&utm_medium=readme) | [itch.io Store Page](https://chris-tutorials.itch.io/calendar-time-godot) |
| **Grid Placement** (2D/3D grid building & placement) | [grid-placement-lite](https://github.com/ChrisTutorials/grid-placement-lite) | [christutorials.com/plugins/grid-placement](https://christutorials.com/plugins/grid-placement/?utm_source=github&utm_medium=readme) | [itch.io Store Page](https://chris-tutorials.itch.io/grid-placement-godot) |
| **Item Vault** (Inventories, containers & item data) | [item-vault-lite](https://github.com/ChrisTutorials/item-vault-lite) | [christutorials.com/plugins/item-vault](https://christutorials.com/plugins/item-vault/?utm_source=github&utm_medium=readme) | [itch.io Store Page](https://chris-tutorials.itch.io/item-vault-godot) |

---

## Get the Full Edition or Evergreen 3-Plugin Bundle

<p align="center">
  <a href="https://itch.io/s/229154/godot-4-systems-bundle-building-inventory-calendar">
    <img src="https://christutorials.com/storefront/bundle/godot-4-plugin-bundle-card.png" width="680" alt="Godot 4 Systems Bundle: Grid Placement, Calendar Time, and Item Vault">
  </a>
</p>

Check the store pages below for current pricing and seasonal sales:

- **Full Calendar Time (itch.io):** [chris-tutorials.itch.io/calendar-time-godot](https://chris-tutorials.itch.io/calendar-time-godot)
- **Evergreen 3-Plugin Bundle (itch.io):** [Godot 4 Systems Bundle — Building, Inventory & Calendar](https://itch.io/s/229154/godot-4-systems-bundle-building-inventory-calendar)
- **Patreon Creator Pro (all 3 plugins & supporter downloads):** [Patreon](https://www.patreon.com/christutorials) · [YouTube Membership](https://www.youtube.com/c/ChrisTutorialsYT/join) ([Community Posts](https://www.youtube.com/@ChrisTutorialsYT/posts)) · [Ko-fi](https://ko-fi.com/christutorials)
