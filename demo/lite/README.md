# Calendar Time Lite demo: solar system

One `TimeHost` drives four `GameClock` resources, one per planet. Each planet keeps its own local day length.
Its surface shader responds to its own day/night phase. An authored clock
card shows that planet's time and phase.
The scene is a wide shot of Mercury, Earth, Jupiter and Saturn.

Start with [QUICKSTART.md](QUICKSTART.md) for the node tree and the Lite APIs.

## Run it

Open `demo/lite/space/solar_system.tscn` in Godot and press F6 (run current
scene). Nothing else is required. The scene owns its camera, environment, HUD
and input. It does not depend on project settings, autoloads or a custom
InputMap.

## What to look at

- The four planets orbit the star; each surface runs its own local time.
- The four clock cards show each world's local `HH:MM`, its phase, and its day
  progress. Cards are screen-space, so they stay readable while planets move.
- The **Pause** button stops the host. There are no other controls.

Mercury's day is the slowest: its calendar gives one local hour 211,140 game
seconds, so its clock moves slowly at the demo's 1000x rate. Earth, Jupiter and
Saturn cycle much faster.

## Lite features used

- One `TimeHost` driving four `GameClock` resources.
- One `GameCalendar` per planet, each with its own `CalendarUnits` and the
  bundled Dawn/Daytime/Dusk/Night `TimeOfDay` resources.
- Event days from the calendar chain (First Day of the Year, Spring Festival,
  Blood Moon).
- `DayNightCycleServiceLogic` to derive each planet's phase and day progress.
- `ClockGroupSerializer` save/load through `TimeHost.get_group_serializer()`
  and `TimeHost.load_state()`.
- The starter UI theme at
  `addons/calendar_time/theme/calendar_lite_theme.tres`.

The demo uses only files inside the Lite package. Shaders and planet materials
are procedural; the only bitmap is the CC0 Spring Festival icon in
`space/art/henrysoftware/` (see its `license.md`). The demo itself is covered
by the plugin licence in `addons/calendar_time/license.md`.

## What the full edition adds

The paid edition adds the calendar month-grid UI, the time dial, and the
event-log UI. It also adds playback speed controls, day-night lighting
settings, the full-edition demo project, and the complete template set. The clock, calendar, phase, save/load
and card code you see here is the same core in both editions.