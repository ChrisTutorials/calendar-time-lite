## ProjectionRange: safe derived calendar projection bounds
# See issue #317.
##
## Canonical clock state is an exact signed-integer microsecond count.
## Dates and times are derived via float seconds.
## Seam: microseconds → float seconds → DateTime.
## Supported magnitude caps at 2^53 seconds so day math stays exact.
## Values outside that range are rejected with a diagnostic.
## Integer day/month span APIs use a separate, wider domain.
extends RefCounted

## Largest float-second magnitude with exact projection (2^53).
const MAX_SAFE_SECONDS := 9_007_199_254_740_992

## Float form of the microsecond ceiling (2^53 * 1e6).
## Every int64 microsecond value sits below this ceiling.
## Unsafe float inputs are NaN, INF, or beyond MAX_SAFE_SECONDS.
const MAX_SAFE_MICROSECONDS_F := MAX_SAFE_SECONDS * float(CalendarTimeUtils.MICROSECONDS_PER_SECOND)

## Largest int64 microsecond magnitude (documents int64 ⊆ float-safe).
const INT64_LIMIT := 9_223_372_036_854_775_807

## Result of a projection-safety check. Carries success/value/diagnostic so
## callers can reject unsafe input without a normal-looking date leaking out.
class ProjectionResult:
	## True only when the value is within the supported range AND all
	## scale/value preconditions held.
	var ok : bool = false
	## The projected seconds to feed into the calculator when `ok` is true.
	var seconds : float = 0.0
	## Human-readable reason when `ok` is false; identifies the clock/value/scale.
	var reason : String = ""

	func _init(p_ok : bool, p_seconds : float = 0.0, p_reason : String = "") -> void:
		ok = p_ok
		seconds = p_seconds
		reason = p_reason

	static func success(p_seconds : float) -> ProjectionResult:
		return ProjectionResult.new(true, p_seconds, "")

	static func failure(p_reason : String) -> ProjectionResult:
		return ProjectionResult.new(false, 0.0, p_reason)

## True when `p_microseconds` is within the supported projection range.
## `current_microseconds` is int64 (≤ INT64_LIMIT ≈ 9.22e18 µs = 9.22e12 s),
## which is entirely below the float ceiling `MAX_SAFE_MICROSECONDS_F`
## (2^53 s). So every representable int64 microsecond count projects exactly;
## this guard exists for completeness and to bound any future wider store.
static func is_microseconds_supported(p_microseconds : int) -> bool:
	return absf(float(p_microseconds)) <= MAX_SAFE_MICROSECONDS_F

## True when a public float-second projection value is finite and within the
## supported range. NaN and infinity are always rejected here.
static func is_seconds_supported(p_seconds : float) -> bool:
	if not is_finite(p_seconds):
		return false
	return p_seconds <= MAX_SAFE_SECONDS and p_seconds >= -MAX_SAFE_SECONDS

## Validates the time-scale primitives the projection depends on. Returns
## true when `seconds_per_day` is finite and positive (the only primitive the
## microsecond projection consumes directly).
static func is_scale_valid(p_seconds_per_day : float) -> bool:
	return is_finite(p_seconds_per_day) and p_seconds_per_day > 0.0

## Checks an int-microsecond projection from a clock. Diagnoses the
## clock/value/scale involved and returns a `ProjectionResult`. Used by
## `GameClock.date_time()` as the authoritative seam.
static func check_microseconds(p_microseconds : int, p_seconds_per_day : float, p_clock_id : String) -> ProjectionResult:
	if not is_scale_valid(p_seconds_per_day):
		return ProjectionResult.failure("ProjectionRange: time scale seconds_per_day=%s is invalid for clock '%s'; cannot project microseconds=%d safely." % [str(p_seconds_per_day), p_clock_id, p_microseconds])
	if not is_microseconds_supported(p_microseconds):
		return ProjectionResult.failure(
			"ProjectionRange: microseconds=%d is outside the supported projection magnitude " % [p_microseconds]
			+ "(|seconds| <= 2^53) for clock '%s'. Rejecting to avoid a " % [p_clock_id]
			+ "plausible-but-incorrect date. Use integer day/month span APIs for wider spans."
		)
	return ProjectionResult.success(CalendarTimeUtils.microseconds_to_seconds(p_microseconds))

## Checks a public float-second projection value. NaNs and infinities are
## rejected; so are out-of-range magnitudes. Used by the float entrypoints
## in `TimeDateCalculator`.
static func check_seconds(p_seconds : float, p_seconds_per_day : float, p_source : String) -> ProjectionResult:
	if not is_scale_valid(p_seconds_per_day):
		return ProjectionResult.failure(
			"ProjectionRange: time scale seconds_per_day=%s is invalid for %s; " % [str(p_seconds_per_day), p_source]
			+ "cannot project seconds=%s safely." % [str(p_seconds)]
		)
	if not is_finite(p_seconds):
		return ProjectionResult.failure(
			"ProjectionRange: seconds=%s (NaN/inf) is not a valid projection input for %s; " % [str(p_seconds), p_source]
			+ "rejected."
		)
	if not is_seconds_supported(p_seconds):
		return ProjectionResult.failure(
			"ProjectionRange: seconds=%s is outside the supported projection magnitude " % [str(p_seconds)]
			+ "(|seconds| <= %d) for %s. Rejecting to avoid a plausible-but-incorrect date." % [MAX_SAFE_SECONDS, p_source]
		)
	return ProjectionResult.success(p_seconds)
