## AgeStateSerializer: stateless service that serializes ageing state.
## A save facade composes this; call to_dict()/from_dict() to read and write the
## ageing half of a save.
extends RefCounted

const AGE_STATES := "age_states"
const AGE_SERVICE_STATE := "age_service_state"

## The ageing service to serialize and deserialize.
## Registry comes from `age_service.clock.age_registry`.
## When null, to_dict/from_dict warn and return empty, never a silent drop.
var age_service : AgeService

func to_dict() -> Dictionary:
	if age_service == null or age_service.clock == null:
		CalendarTimeLogger.warn("AgeStateSerializer", "AgeStateSerializer.to_dict: age_service is not configured on this host. " +
			"The age half of the save will be empty. Set `clock.age_service` (an AgeService.tres) " +
			"or stop calling this serializer if you don't use age.")
		return {}
	var registry := age_service.clock.age_registry
	var data: Dictionary = { AGE_STATES: registry.to_dict() }
	if age_service:
		data[AGE_SERVICE_STATE] = age_service.to_dict()
	return data

## Restores the ageing half of a save.
## Returns true when the section is absent/empty or fully accepted; false when a
## present age section is malformed or would orphan the active service.
##
## An absent or empty `age_states` returns true without applying
## `age_service_state`. There is no state graph for it to point at, and the
## service re-registers its state on demand.
func from_dict(data: Dictionary) -> bool:
	if age_service == null or age_service.clock == null:
		CalendarTimeLogger.warn("AgeStateSerializer", "AgeStateSerializer.from_dict: age_service is not configured on this host. " +
			"Age data in the save will be ignored.")
		return false

	# A missing age section is a legitimate time-only/legacy save.
	if not data.has(AGE_STATES):
		return true
	var age_states : Variant = data[AGE_STATES]
	if not age_states is Dictionary:
		CalendarTimeLogger.error("AgeStateSerializer", "AgeStateSerializer.from_dict: age_states must be a Dictionary (got %s); age data ignored. Existing age state preserved." % type_string(typeof(age_states)))
		return false
	var age_states_dict : Dictionary = age_states
	if age_states_dict.is_empty():
		return true

	var registry := age_service.clock.age_registry
	var current_service_id := age_service.age_state_id
	var incoming_ids : Dictionary = {}
	for state_key in age_states_dict.keys():
		var raw : Variant = age_states_dict[state_key]
		if raw is Dictionary:
			# Auto-migrate the legacy "id" key the same way AgeState.from_dict
			# does, so pre-2.0 saves still satisfy the identity validation
			# (see MIGRATION.md §5).
			var migrated := CalendarTimeUtils.migrate_legacy_id(raw, AgeState.Keys.STATE_ID, AgeState.Keys.LEGACY_ID)
			if migrated.has(AgeState.Keys.STATE_ID):
				incoming_ids[str(migrated[AgeState.Keys.STATE_ID])] = true

	if not data.has(AGE_SERVICE_STATE) and not incoming_ids.has(current_service_id):
		CalendarTimeLogger.error("AgeStateSerializer", "AgeStateSerializer.from_dict: age_states would remove the active service state '%s' and no age_service_state was provided; payload rejected. Existing age state preserved." % current_service_id)
		return false

	# Validate service identity before replacing the registry. This keeps a bad
	# age_service_state from committing a new graph and only then discovering
	# that the service points at a missing state.
	var service_state : Variant = null
	if data.has(AGE_SERVICE_STATE):
		service_state = data[AGE_SERVICE_STATE]
		if not service_state is Dictionary:
			CalendarTimeLogger.error("AgeStateSerializer", "AgeStateSerializer.from_dict: age_service_state must be a Dictionary; payload rejected. Existing age state preserved.")
			return false
		var saved_age_state_id : String = ""
		if service_state.has(AgeService.Keys.AGE_STATE_ID):
			saved_age_state_id = str(service_state[AgeService.Keys.AGE_STATE_ID])
		if saved_age_state_id == "" or not incoming_ids.has(saved_age_state_id):
			CalendarTimeLogger.error("AgeStateSerializer", "AgeStateSerializer.from_dict: age_service_state references unknown age_state_id '%s'; payload rejected. Existing age state preserved." % saved_age_state_id)
			return false

	if not registry.from_dict(age_states_dict):
		CalendarTimeLogger.error("AgeStateSerializer", "AgeStateSerializer.from_dict: age_states payload was rejected; age_service_state NOT applied. Existing age state preserved.")
		return false

	if service_state != null:
		age_service.from_dict(service_state as Dictionary)
		registry.main_age_id = age_service.age_state_id
	else:
		registry.main_age_id = current_service_id
	return true
