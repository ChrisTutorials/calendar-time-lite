extends Node3D
## Outer-space Lite demo. One TimeHost drives a GameClock per planet; each
## planet's surface shader and authored clock card read their own clock.
##
## Every node here is authored in solar_system.tscn. This script only lays
## out the four cards, wires the pause button, and offers a camera focus the
## proof capture uses. Styling lives in the addon theme.

const NORMAL_SPEED := 1000.0
const CARD_MARGIN := 20.0
const CARD_GAP := 14.0
const CARD_HEIGHT := 150.0

@onready var _camera : Camera3D = $Camera3D
@onready var _host : TimeHost = $TimeHost
@onready var _cards_root : Control = $ClockCards/Cards
@onready var _pause_button : Button = $HUD/DemoHud/PauseButton

var _cards : Array[PlanetClockCard] = []
var _wide_position : Vector3
var _wide_look : Vector3
var _paused := false


func _ready() -> void:
	_wide_position = _camera.position
	_wide_look = Vector3.ZERO
	for child in _cards_root.get_children():
		_cards.append(child as PlanetClockCard)
	_pause_button.pressed.connect(_toggle_pause)
	_layout_cards()


func _process(_delta : float) -> void:
	_layout_cards()


## Screen-space placement: planets move, the cards stay anchored to the frame.
func _layout_cards() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var right_x := viewport_size.x - 260.0 - CARD_MARGIN
	var left_x := CARD_MARGIN
	var bottom_y := viewport_size.y - CARD_HEIGHT - CARD_MARGIN
	for index in _cards.size():
		var card := _cards[index]
		if card.body == null:
			continue
		match index:
			0:
				card.position = Vector2(right_x, CARD_MARGIN)
			1:
				card.position = Vector2(right_x, CARD_MARGIN + CARD_HEIGHT + CARD_GAP)
			2:
				card.position = Vector2(left_x, bottom_y - CARD_HEIGHT - CARD_GAP)
			_:
				card.position = Vector2(left_x, bottom_y)


## Point the authored camera at one planet; the proof uses this for the
## close-up frame. `reset_camera` returns to the authored wide shot.
func focus_planet(p_name : String) -> void:
	var planet := get_node_or_null("Planets/%s" % p_name) as SolarPlanetBody
	if planet == null:
		return
	# Stand beside the planet, not behind it, so the terminator reads.
	var outward := Vector3(planet.position.x, 0.0, planet.position.z).normalized()
	if outward == Vector3.ZERO:
		outward = Vector3.FORWARD
	var sideways := Vector3(-outward.z, 0.0, outward.x)
	_camera.position = planet.position + sideways * planet.radius * 3.2 \
		+ Vector3(0.0, planet.radius * 0.9, 0.0)
	_camera.look_at(planet.position, Vector3.UP)


func reset_camera() -> void:
	_camera.position = _wide_position
	_camera.look_at(_wide_look, Vector3.UP)


func _toggle_pause() -> void:
	_paused = not _paused
	_host.time_scale.delta_multiplier = 0.0 if _paused else NORMAL_SPEED
	_pause_button.text = "Play" if _paused else "Pause"