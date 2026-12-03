class_name DateChangeRandomToggler
extends DateChangeRandomizer
## Whenever date changes select one option from the list of triggerable nodes

## Odds of each node being triggered when the date changes compared to other node weights in the dictionary
@export var option_weights : Dictionary[Node, float]

## Property to toggle off or on depending on random selection
@export var toggle_property : StringName

## When the property is considered on, it should be set to this value
@export var on_value : bool = true

## Turns on the toggle_property for the selection and off for all other option nodes
func toggle_selection(p_selection : Node, p_options : Array[Node]) -> void:
	for option in p_options:
		if option == null:
			continue
		
		if p_selection == option:
			option.set(toggle_property, on_value)
		else:
			option.set(toggle_property, not on_value)

## Makes a weighted randomized selection on the node to set the toggle_property on off for.
## Sets the select on and others off. A null key in `option_weights` is a valid
## "clear" outcome and turns every option off; only an empty map is skipped.
func act(p_new_date : GameDate) -> void:
	var selection = get_random_selection(option_weights)
	if selection == null and not option_weights.has(null):
		CalendarTimeLogger.warn("DateChangeRandomToggler", "No valid selection (invalid option_weights). Skipping toggle.")
		return
	toggle_selection(selection, option_weights.keys())
