extends RefCounted

## Emitted whenever an age state is registered.
signal state_registered(id : String, state : AgeState)

## Emitted whenever an age state is removed.
signal state_removed(id : String)

## Emitted whenever the whole values of the current age changes.
signal age_reached(state : AgeState, current : float)

## Emitted whenever current age changes (continuous, may be fractional).
## Renamed from the 1.x `age_changed` so the `_reached` vs `_progressed` pair
## is symmetric: `_reached` = threshold boundary, `_progressed` = continuous.
signal age_progressed(state : AgeState, new : float, difference : float)

## Emitted whenever whole-number total age changes.
signal total_age_reached(state : AgeState, total : float)

## Emitted whenever total age changes (continuous, may be fractional).
signal total_age_progressed(state : AgeState, total : float)

## Emitted whenever created age changes (continuous, may be fractional).
signal created_age_progressed(state : AgeState, created : float)
