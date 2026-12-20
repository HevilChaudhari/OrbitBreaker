class_name OrbitalController
extends Node
## Player-facing control of the ring: smooth rotation from dial drags, plus the
## Overcharge EMP meter. Knows nothing about the HUD; the arena wires signals.

signal emp_charge_changed(value: float, max_value: float)
signal emp_ready
signal emp_triggered

@export var ring: OrbitalRing
## Higher = snappier. Rotation closes the gap to the target exponentially.
@export var rotation_smoothing: float = 16.0
@export var emp_max_charge: float = 100.0

## Ring degrees turned per degree of finger travel (raised by the Faster Ring Rotation passive).
var rotation_multiplier: float = 1.0

var enabled: bool = true
var emp_charge: float = 0.0
var target_angle: float = 0.0


func _ready() -> void:
	if ring != null:
		target_angle = ring.rotation
	emp_charge_changed.emit(emp_charge, emp_max_charge)


func _process(delta: float) -> void:
	if ring == null:
		return
	ring.rotation = lerpf(ring.rotation, target_angle, 1.0 - exp(-rotation_smoothing * delta))


## Wires a dial to this controller. Dial drags rotate the ring; a double tap fires the EMP.
func bind_dial(dial: ThumbDial) -> void:
	dial.rotated.connect(rotate_by)
	dial.double_tapped.connect(trigger_emp)


## The ring follows the finger 1:1 around the dial; smoothing is applied in _process.
func rotate_by(delta_radians: float) -> void:
	if enabled:
		target_angle += delta_radians * rotation_multiplier


func add_charge(amount: float) -> void:
	if not enabled or amount <= 0.0 or emp_charge >= emp_max_charge:
		return
	emp_charge = minf(emp_max_charge, emp_charge + amount)
	emp_charge_changed.emit(emp_charge, emp_max_charge)
	if emp_charge >= emp_max_charge:
		emp_ready.emit()


func is_emp_ready() -> bool:
	return emp_charge >= emp_max_charge


## Does nothing unless the meter is full. Returns whether the EMP fired.
func trigger_emp() -> bool:
	if not enabled or not is_emp_ready():
		return false
	emp_charge = 0.0
	emp_charge_changed.emit(emp_charge, emp_max_charge)
	emp_triggered.emit()
	return true
