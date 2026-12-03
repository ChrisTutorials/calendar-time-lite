# Calendar Time Lite quickstart

## 1. What you get

Calendar Time Lite gives you a game clock with custom calendars, time-of-day
phases, and exact save/load. It ships two assembled starting points:

- `templates/calendar_time/starter_clock_scene.tscn` — a working clock
  scene (host + Four Seasons clock/scale + both display readouts + the
  starter theme) you instance in your game and run.
- `demo/lite/space/solar_system.tscn` — a runnable solar-system demo that
  puts four clocks on screen at once.

No month-grid UI, time dial, event-log UI, speed controls, or day-night
lighting presets are in Lite; those are full-edition only.

## 2. Install and enable

1. Copy `addons/`, `templates/` and `demo/` from the Lite zip into your project.
2. Open **Project > Project Settings > Plugins** and enable **Calendar Time**.
3. Confirm `addons/calendar_time/plugin.cfg` exists in the FileSystem dock.

## 2b. Fastest path: instance the starter scene

1. Instance `templates/calendar_time/starter_clock_scene.tscn` into your
   main scene tree (Add Child Node → instance `starter_clock_scene.tscn`).
2. Press Play. The date/time panel and the phase chip tick on their own —
   host, clock, scale, and theme are already wired.

```text
StarterClockScene (Node)
├─ TimeHost (clocks = four_seasons_clock.tres, time_scale = default_time_scale.tres)
└─ Hud (CanvasLayer) → HudRoot (calendar_lite_theme.tres)
   ├─ DateTimeDisplay (date_time_display.tscn)
   └─ TimeOfDayDisplay (time_of_day_display.tscn)
```

To use your own clock later, duplicate `four_seasons_clock.tres` (and its
calendar if needed) and assign the same copy to `TimeHost.clocks` and both
displays — they must share one `GameClock` resource to stay in sync.

## 3. The demo's authored node tree

Open `demo/lite/space/solar_system.tscn`. Every persistent node is authored in
that scene; the scripts only wire clocks, cards and the camera.

```text
SolarSystem (Node3D, solar_system.gd)
├─ WorldEnvironment, SunLight, Star, Corona
├─ Orbits (one torus per planet)
├─ Planets
│  ├─ Mercury (planet_body.tscn, mercury_clock.tres)
│  ├─ Earth   (planet_body.tscn, earth_clock.tres)
│  ├─ Saturn  (planet_body.tscn, saturn_clock.tres)
│  └─ Jupiter (planet_body.tscn, jupiter_clock.tres)
├─ Camera3D
├─ TimeHost (clocks = the four clock .tres files)
├─ HUD (CanvasLayer)
│  └─ DemoHud (Control, theme = addon calendar_lite_theme.tres)
│     ├─ TitleChip
│     └─ PauseButton
└─ ClockCards (CanvasLayer)
   └─ Cards
      ├─ Card_Mercury, Card_Earth, Card_Saturn, Card_Jupiter
```

The clock cards are `planet_clock_card.tscn` instances; each card's
`body_path` points at its planet. Styling lives in
`addons/calendar_time/theme/calendar_lite_theme.tres`, not in the scripts.

Each planet's settings file is data:

```text
demo/lite/space/
├─ clocks/{mercury,earth,jupiter,saturn}_clock.tres
├─ calendars/{mercury,earth,jupiter,saturn}_calendar.tres
├─ settings/demo_year.tres, months/, event_days/
└─ assets/blood_moon_event.tres, art/henrysoftware/food.png
```

## 4. The Lite APIs it uses

`TimeHost` advances every clock in `clocks` each frame:

```gdscript
var clock: GameClock = host.clocks[0]
var dt: DateTime = clock.date_time()
print(dt.date.day, dt.time.hours)          # local date and time
clock.signal_bus.time_of_day_changed.connect(_on_phase_changed)
```

A calendar defines the day length and phases; the planet script derives the
surface response from that clock:

```gdscript
func _on_phase_changed(phase: TimeOfDay, _previous: TimeOfDay) -> void:
    var tint: Color = phase.tint_color
```

Save/load is one call on the host facade:

```gdscript
var snapshot: Dictionary = host.get_group_serializer().to_dict()
host.load_state(snapshot)
```

## 5. Run the included demo

Open `demo/lite/space/solar_system.tscn` and press F6. Look at:

- the four clock cards: local time, phase, and day progress per planet;
- the planet surfaces, which light and darken with their own local day;
- the **Pause** button, which stops the host.

Mercury's calendar is deliberately slow, so its card changes least. Earth,
Jupiter and Saturn cycle quickly.

## 6. Upgrade path

The clock, calendar, phase, save/load and card code is the same core in both
editions. The upgrade buys controls and presets — nothing below changes your
`GameClock` or your saved snapshots.

| What | Lite | Full | Why upgrade |
|------|------|------|-------------|
| Clock, calendar, time-of-day phases, save/load | Included | Included | Same core; no migration. |
| UI readouts | Date/time + phase readouts | + Month grid, time dial, event log, speed controls | Interactive browsing instead of read-only chips. |
| Lighting | Your own shader responds to `time_of_day_changed` | Day-night lighting presets | Save tuning time on per-phase lighting. |
| Templates | Starter clock scene, host scene, Four Seasons clock/calendar | Full template set | More prewired starting points. |
| Demo | Solar-system demo (four clocks at once) | Full-edition demo project | Larger reference implementation. |

Upgrading is an install over the top of `addons/calendar_time/`: no path or
script changes, and clocks and saves keep working.