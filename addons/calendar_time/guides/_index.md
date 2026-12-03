# Calendar Time Lite Guides

Start here if you are adding Calendar Time Lite to a Godot project. Lite keeps
the game clock, custom calendars, event days, time-of-day phases, ageing and
exact save/load. Month-grid, time-dial, event-log and speed-control UI, plus
day-night lighting settings, are in the full edition.

## Beginner guides

1. [Getting Started](start/getting-started.md) — install the addon, instance
   `templates/calendar_time/starter_clock_scene.tscn`, and save/load clock state.
2. [What Should Drive What?](start/what-drives-what.md) — decide whether a
   system should use Calendar Time, Godot `delta`, or a game-owned fixed-step loop.
3. [Time, precision & multiplayer](start/time-model.md) — understand exact
   microseconds, manual driving, replay, and lockstep-friendly integration.

## Common integration guides

- [Examples](examples.md)
- [Ageing with two time models](ageing-two-time-models.md)
- [TimeScale & DriveMode](timescale-and-drive-modes.md)
- [Multi-clock Save Identity](multi-clock-save-identity.md)

## Advanced patterns

- [Game-Owned Schedules and World Rules](advanced-game-owned-schedules.md) — put
  shops, NPC routines, crops, and other world policy on top of one Calendar Time
  authority.
- [Host integration](advanced-host-integration.md)
- [Clock-Driven Animation Pattern](patterns/clock-driven-animation-pattern.md)
