class_name Crosshair
extends Control
## Mirilla fija en el centro de la pantalla (cámara en tercera persona).
## Pequeña al caminar; se abre y se ilumina al apuntar; se tiñe de rojo si el rayo toca a un enemigo.

var _open := 0.0
var _red := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var p := Game.get_player() as Player
	var aiming := false
	var on_enemy := false
	if p != null and is_instance_valid(p) and not p.dead:
		aiming = p.is_aiming()
		on_enemy = p.aim_on_enemy
	var d := minf(delta / maxf(Engine.time_scale, 0.02), 0.05)
	_open = lerpf(_open, 1.0 if aiming else 0.0, 1.0 - exp(-14.0 * d))
	_red = lerpf(_red, 1.0 if on_enemy else 0.0, 1.0 - exp(-18.0 * d))
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var base := Color(0.93, 0.85, 0.62)
	var col := base.lerp(Color(1.0, 0.25, 0.15), _red)
	col.a = lerpf(0.55, 0.95, _open)
	var shadow := Color(0.05, 0.02, 0.0, 0.6)
	var gap := lerpf(9.0, 5.0, _open)
	var len := lerpf(7.0, 11.0, _open)
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var a := c + dir * gap
		var b := c + dir * (gap + len)
		draw_line(a + Vector2(1, 1), b + Vector2(1, 1), shadow, 4.0)
		draw_line(a, b, col, 2.0)
	draw_circle(c + Vector2(1, 1), 2.4, shadow)
	draw_circle(c, 1.8, col)
