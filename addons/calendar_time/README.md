# Calendar Time Plugin for Godot 4

Calendar Time is a Godot 4 plugin for game calendars, day/night transitions, UI displays, save/load, and object aging.

## Community

- **Discord:** [Chris' Tutorials Discord](https://discord.gg/4d85Nd56Wf)

## Support and bug reports

Use this README for setup and access. For bug reports or questions, contact the
maintainers through Discord, direct email, or the itch.io comments section.

## The public surface

Most projects use one scene node and one shared clock resource:

```text
TimeHost node
└─ drives one or more GameClock resources
   ├─ GameCalendar defines the calendar shape
   ├─ TimeSignalBus emits calendar/time events
   ├─ AgeService is optional aging behavior for that clock
   └─ to_dict() / from_dict() save one clock
```

`TimeHost` is the engine-to-game bridge. `GameClock` is the runtime timeline. UI, gameplay scripts, lighting, and aging components bind the same `GameClock` resource directly.

## Demo code is adaptable, not addon API

The repository demo may include project-specific glue.

Examples: save buttons, crop scripts, demo bootstrap bindings, web-export fixes, or example scenes.

Treat those files as reference implementations you can copy when needed.

They are intentionally **not** part of the core plugin API.

Demo crop logic, save UX, and export wiring stay under `demo/`.

Stable plugin surfaces live under `addons/calendar_time/`.

Reusable starters live under `templates/calendar_time/`.

## Starter UI theme

`theme/calendar_lite_theme.tres` is a self-contained starter theme for clock
cards and HUD surfaces: deep navy panels, compact type, and button states. It
uses the project's default font and references no font resources. The Lite
demo uses it.

## Pixel art themes

The templates include two complete looks with the same type variations, so a
scene built for one works with the other:

- `templates/calendar_time/resources/theme/wood/wood_theme.tres`
- `templates/calendar_time/resources/theme/cool_blue/cool_blue_theme.tres`

Set either as the `theme` of your root `Control`, or as the project theme under
**Project Settings > GUI > Theme > Custom**. Buttons, panels, sliders, tabs and
labels follow it. `PlainButton`, `TitleBar`, `SignLabel`, `MutedLabel` and
`DayLabel` are extra variations you can pick under **Theme Type Variation**.

`templates/calendar_time/ui/almanac/almanac_calendar.tscn` is a full calendar
page that takes its colours from the theme. Assign its `clock`. Both themes are
drawn at one pixel per art pixel, so scale the control by whole numbers and use
the Nearest texture filter. Call `fit_board()` to do that for the calendar.

The season picture spreads your months evenly over spring, summer, autumn and
winter. Set `month_seasons` to choose the season of each month yourself.

Sources and licenses are in `templates/calendar_time/resources/theme/CREDITS.md`.

## Nodes you add to scenes

| Node | Use it for | Key setup |
|---|---|---|
| `TimeHost` | Drives every clock in `TimeHost.clocks`; owns the group save/load facade. | Add once in your host scene. Assign one or more `GameClock` resources to `clocks`. |
| `AgeComponent` | Tracks object age against a clock-owned age registry. | Add to the scene object being aged. Assign the same `GameClock` used by the rest of that timeline. |
| UI display nodes | Show date/time, time of day, month grids, logs, dials, or speed controls. | Instance scenes from `templates/calendar_time/ui/` and assign the clock they should display. |
| Lighting nodes | React to time-of-day changes for 2D lighting. | Assign the `GameClock` whose calendar contains the `TimeOfDay` resources. |

`ClockGroup` is not a scene or `.tres` you author. `TimeHost` builds it internally from `clocks`; use `host.get_clock_group()` only when you need to inspect or iterate all clocks.

## Resources you author

| Resource | Use it for | Notes |
|---|---|---|
| `GameClock` | The shared runtime timeline. | Assign it to `TimeHost.clocks` and to every consumer that should read/react to the same time. |
| `GameCalendar` | Calendar structure: years, months, days, hours, event days, and time-of-day phases. | Pure data. It does not emit signals or track current time. Exposes `configuration_descriptor()` / `configuration_hash()` for save compatibility. |
| `CalendarUnits` | Base calendar unit schema (seconds per minute/hour/day). | The unit-structure base of `TimeScale`; the current `GameCalendar.time_scale` export remains `TimeScale`-typed. |
| `ClockPacing` | Standalone runtime rate (`delta_multiplier`). | Returned by `TimeScale.to_clock_pacing()`; the current `TimeHost.time_scale` export remains `TimeScale`-typed. |
| `TimeScale` | Current combined scale resource. | Used by both `GameCalendar.time_scale` and `TimeHost.time_scale` in 2.1.0; it retains the serialized unit and pacing fields for compatibility. |
| `AgeService` | Optional aging behavior for a clock. | Starter clocks can carry one. It writes age state into that clock's `age_registry`. |
| `TimeOfDay` | Named day phases such as dawn/day/dusk/night. | Author on the calendar, not on the host or clock. |
| `TimeSnapshot` | Save DTO for one clock. | Usually accessed through `clock.to_dict()` / `clock.from_dict()` rather than created manually. |

## Fast setup

1. Copy `addons/calendar_time/` into your Godot project's `addons/` folder.
2. Enable it in `Project Settings > Plugins > Calendar Time`.
3. Copy `templates/calendar_time/` if you want the ready-made host scene, starter resources, and UI templates.
4. Instance `templates/calendar_time/default_time_host.tscn` once in your main scene. Its root is the `TimeHost`, already bound to the starter clock in `TimeHost.clocks`.
5. Assign your own `GameClock` resource in `TimeHost.clocks` when you replace the starter clock.
6. Assign that same `GameClock` to UI, lighting, aging components, and gameplay scripts that should share the timeline.

The bundled `default_time_host.tscn` scene already points at `templates/calendar_time/resources/four_seasons/four_seasons_clock.tres`. For your game, duplicate that clock/calendar resource pair or create your own `GameClock` with a `GameCalendar`.

### Multiple `default_time_host.tscn` instances (per-run isolation)

The starter scene reuses one cached clock and signal bus across instances.
For independent runs, follow the [run-local clock recipe](guides/start/getting-started.md#2-add-the-time-host-scene).
Keep sharing one clock with consumers that belong to the same timeline.

If you are unsure whether a feature should read Calendar Time, Godot `delta`, or
your own ECS/fixed-step loop, start with
`guides/start/what-drives-what.md`.

## Reacting to time

Subscribe through the clock's signal bus:

```gdscript
@export var clock : GameClock

func _ready() -> void:
    clock.signal_bus.date_changed.connect(_on_date_changed)
    clock.signal_bus.time_of_day_changed.connect(_on_time_of_day_changed)
    clock.signal_bus.event_day_started.connect(_on_event_day_started)
```

There is no host-level `get_clock()` or `get_signal_bus()` shortcut. Consumers bind a `GameClock` directly so scenes stay explicit and multi-clock-safe.

## Driving time

Automatic mode is the default:

```gdscript
# TimeHost.DriveMode.PROCESS is the default.
time_host.drive_mode = TimeHost.DriveMode.PROCESS
```

Manual mode is the deterministic/replay/netcode seam:

```gdscript
time_host.drive_mode = TimeHost.DriveMode.MANUAL
time_host.drive_microseconds(16_667) # one 60 Hz fixed step, exact integer µs
```

Use `TimeHost.time_scale` for host-wide rate changes. Use `GameClock.speed_multiplier` when only one timeline should speed up, slow down, or pause.

## Saving and loading

Per-clock:

```gdscript
var save_data: Dictionary = clock.to_dict()
clock.from_dict(save_data)
```

All clocks driven by a `TimeHost`:

```gdscript
var save_data: Dictionary = time_host.get_group_serializer().to_dict()
time_host.load_state(save_data)
```

The shipped demo uses the same group path in `demo/data/demo_save_service.gd`. That helper is demo UX code, not an addon save/load API; copy/adapt it if the pattern fits your project.

Each clock has a stable `clock_id` derived from `clock_id_override`, `resource_path`, or a runtime id. Multi-clock saves are reorder-safe: adding, removing, or reordering clocks does not cross-pollinate state when ids match. For save compatibility, compare `clock.calendar.configuration_hash()` before restoring a saved instant; `clock_id` identifies the target clock, while the calendar fingerprint identifies the authored calendar meaning. See the getting-started guide for the full identity rules.

## UI templates (Lite vs Full)

Ready-made scenes live in `templates/calendar_time/ui/`:

- `date_time_display.tscn`
- `date_time_display_minimal.tscn`
- `time_of_day_display.tscn`

Those are read-only readouts: they show the current date or phase and nothing
else. Month grids, the time dial, the event log and speed controls are
full-edition UI and are not in this package.

`templates/calendar_time/starter_clock_scene.tscn` is the assembled
starting point. A `TimeHost` is bound to the Four Seasons clock and
`default_time_scale.tres`. The date/time and time-of-day displays are
already instanced under a `CanvasLayer` and themed with
`calendar_lite_theme.tres`. Duplicate it or point its `TimeHost.clocks`
at your own `GameClock`.

Each display that shows calendar state binds a `GameClock` directly.

## Shipped addon guides

These files are included inside `addons/calendar_time/guides/`:

- `guides/_index.md` — beginner-first index of all shipped guides.
- `guides/start/getting-started.md` — first project setup, screenshots, save/load, and common beginner questions.
- `guides/start/what-drives-what.md` — beginner decision table for Calendar Time vs Godot delta vs ECS/fixed-step ticks.
- `guides/start/time-model.md` — precision, deterministic driving, and multiplayer guidance.
- `guides/examples.md` — current API examples for signals, time skips, and save/load.
- `guides/patterns/clock-driven-animation-pattern.md` — reusable clock-driven animation pattern.

The full repository also includes internal maintainer docs outside the addon guides folder:

- `internal/` — design contracts, release validation notes, audits, and maintainer workflow docs.
- `MIGRATION.md` — upgrade notes for 1.x projects.

## Contributor verification

Plugin users do not need to run repository gates. For repository contributors, local gates are authoritative. Run the blocking gate from the repository root before merging release changes:

```bash
bash "$HOME/gamedev/godot/godot-tools/scripts/gate/run-gate.sh" --project . --mode blocking
```

The release setup path is covered by the repository's local gate and e2e test suite.

## Included Lite demo

This package includes a runnable solar-system demo at `demo/lite/` and a
short setup tutorial: [QUICKSTART.md](../../demo/lite/QUICKSTART.md).
Open `demo/lite/space/solar_system.tscn` and run the current scene.
