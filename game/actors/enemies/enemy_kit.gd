extends EnemyBase
## Base común de los enemigos comunes: construcción del modelo, ojos malditos, esquiva de obstáculos,
## regreso a casa (leash), golpe cuerpo a cuerpo y utilidades de animación.
## Las subclases implementan _build_model(root) y _animate(delta) además de _ai(delta).
##
## Pensado para cámara en tercera persona:
## - Fichas de ataque: como mucho MAX_ATTACKERS enemigos atacando a la vez; el resto rodea al jugador.
## - Fuera de cámara: antes de atacar desde fuera del encuadre suenan (aviso) y esperan un instante.
## - Los que esperan se reparten alrededor del jugador y tienden al lado que ve la cámara.
## - Navegación con rayos + detección de atasco (rodeo) + separación entre enemigos.
## - Reacción al golpe con muelle (se tambalean hacia donde los empujan), cabeza que sigue al jugador,
##   harapos que se mecen, pasos con polvo y muerte con desplome (ragdoll falso).
## Estructura del nodo: Enemigo (CharacterBody3D) -> Rig (reacciones) -> Model (pose de la subclase).

const MAX_ATTACKERS := 2
const TOKEN_HOLD_MAX := 5.0              # seguridad: una ficha caduca aunque el estado se cuelgue
const OFFSCREEN_WARN_TIME := 0.6         # espera tras el aviso sonoro antes de atacar fuera de cámara
const RELEASE_STATES: Array[StringName] = [&"idle", &"stagger", &"dead", &"flee", &"reload", &"waking", &"hurt"]

## Fichas de ataque compartidas por todos los enemigos comunes: instance_id -> caducidad (s).
static var _tokens: Dictionary = {}
static var _eye_glow_mat: StandardMaterial3D = null

var _walk_t: float = 0.0
var _leashing: bool = false
var _melee: Hitbox = null
var _hurt_t: float = 0.0
var _cooldown: float = 1.0
var _parry_opened: bool = false

var rig: Node3D
var _home_set: bool = false
var _parry_left: float = 0.0             # ventana de desvío en tiempo de JUEGO (respeta la cámara lenta)
var _warn_ready_at: float = -1.0
var _warn_expire_at: float = -1.0
var _slot_offset: float = 0.0
var _orbit_dir: float = 1.0
var _wanted_speed: float = 0.0
var _stuck_t: float = 0.0
var _detour_t: float = 0.0
var _detour_sign: float = 1.0
var _react: Vector3 = Vector3.ZERO      # x = cabeceo, z = alabeo (radianes)
var _react_v: Vector3 = Vector3.ZERO
var _react_push: Vector3 = Vector3.ZERO # desplazamiento local del cuerpo por el golpe
var _last_hit_dir: Vector3 = Vector3.ZERO
var _look_head: Node3D = null           # cabeza que sigue al jugador (opcional)
var _look_limit: float = 1.0
var _cloth: Array[Node3D] = []          # harapos que se mecen
var _limbs: Array[Node3D] = []          # articulaciones que se descoyuntan al morir
var _flinch_states: Array[StringName] = []   # estados que un golpe interrumpe (enemigos ligeros)
var _step_phase: int = 0
var _quiet_stagger: bool = false


func _ready() -> void:
	_slot_offset = randf_range(-0.9, 0.9)
	_orbit_dir = 1.0 if randf() < 0.5 else -1.0
	# El modelo se crea antes de la base para que lo encuentre en model_path.
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	var root := Node3D.new()
	root.name = "Model"
	rig.add_child(root)
	model_path = ^"Rig/Model"
	_build_model(root)
	super()
	add_to_group(Registry.GROUP_RESPAWNABLE)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if not _home_set:
		# El spawner coloca al enemigo DESPUÉS de añadirlo: la casa se fija en el primer fotograma.
		_home_set = true
		home_position = global_position
	_hurt_t = maxf(0.0, _hurt_t - delta)
	_parry_left = maxf(0.0, _parry_left - delta)
	_detour_t = maxf(0.0, _detour_t - delta)
	_wanted_speed = 0.0
	super(delta)
	if dead:
		return
	_update_stuck(delta)
	if model != null:
		_animate(delta)
		_post_animate(delta)


# ---------------------------------------------------------------- a sobrescribir
func _build_model(_root: Node3D) -> void:
	pass

func _animate(_delta: float) -> void:
	pass

func _cancel_attack() -> void:
	if _melee != null:
		_melee.deactivate()

## Sonido que avisa de que va a atacar desde fuera de cámara.
func _warn_sound() -> StringName:
	return &"ghoul_growl"


# ---------------------------------------------------------------- estados y fichas de ataque
func set_state(s: StringName) -> void:
	super(s)
	if RELEASE_STATES.has(s):
		_release_token()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func _purge_tokens() -> void:
	var now := _now()
	for id in _tokens.keys():
		var o: Object = instance_from_id(int(id))
		var e := o as EnemyBase
		if e == null or not is_instance_valid(e) or e.dead or not e.is_inside_tree() or float(_tokens[id]) < now:
			_tokens.erase(id)


## Cuántos enemigos tienen ahora mismo una ficha de ataque.
static func active_attackers() -> int:
	_purge_tokens()
	return _tokens.size()


static func clear_tokens() -> void:
	_tokens.clear()


func has_attack_token() -> bool:
	return _tokens.has(get_instance_id())


## true si otros ya ocupan todas las fichas (este debe esperar rodeando).
func _attackers_full() -> bool:
	_purge_tokens()
	return not has_attack_token() and _tokens.size() >= MAX_ATTACKERS


func _take_token() -> bool:
	if has_attack_token():
		_tokens[get_instance_id()] = _now() + TOKEN_HOLD_MAX
		return true
	if _attackers_full():
		return false
	_tokens[get_instance_id()] = _now() + TOKEN_HOLD_MAX
	return true


func _release_token() -> void:
	_tokens.erase(get_instance_id())


## Puerta única para empezar CUALQUIER ataque: ficha libre y, si está fuera de cámara, aviso sonoro previo.
func _can_start_attack() -> bool:
	if _attackers_full():
		return false
	if not is_on_camera():
		var now := _now()
		if now > _warn_expire_at:
			_warn_ready_at = now + OFFSCREEN_WARN_TIME
			_warn_expire_at = now + 2.5
			Audio.play(_warn_sound(), global_position)
			return false
		if now < _warn_ready_at:
			return false
	return _take_token()


## ¿Lo ve la cámara activa? Sin cámara (tests sin ventana) se considera visible.
func is_on_camera() -> bool:
	if not is_inside_tree():
		return true
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return true
	var p := global_position + Vector3.UP * hurtbox_height * 0.6
	if cam.is_position_behind(p):
		return false
	var sp := cam.unproject_position(p)
	return vp.get_visible_rect().grow(-30.0).has_point(sp)


# ---------------------------------------------------------------- desvío en tiempo de juego
## La base cuenta la ventana en tiempo real; aquí en tiempo de juego para que la cámara lenta
## (Hora Muerta) y el hitstop no la cierren antes de que llegue el golpe.
func open_parry_window(duration: float = 0.3) -> void:
	super(duration)
	_parry_left = duration

func is_parryable() -> bool:
	return not dead and _parry_left > 0.0

func get_parried() -> void:
	_parry_left = 0.0
	super()


# ---------------------------------------------------------------- hooks
func _on_staggered() -> void:
	_cancel_attack()
	_parry_opened = false
	_parry_left = 0.0
	if _quiet_stagger:
		_quiet_stagger = false
		return
	# Reacción clara de aturdimiento: chispas sobre la cabeza, golpe seco y tambaleo fuerte.
	Fx.spawn(&"spark", global_position + Vector3.UP * (hurtbox_height + 0.1), Vector3.UP, 0.9)
	Audio.play(&"hit_metal", global_position)
	_react_v += Vector3(-6.0, 0.0, 3.0 * _orbit_dir)

func _on_hurt(info: DamageInfo) -> void:
	_hurt_t = 0.25
	_kick_reaction(info)
	if _flinch_states.has(state) and not is_staggered():
		_cancel_attack()
		_parry_opened = false
		_parry_left = 0.0
		set_state(&"hurt")

func _on_death(info: DamageInfo) -> void:
	_cancel_attack()
	_release_token()
	if info != null and info.knockback.length() > 0.01:
		_last_hit_dir = info.knockback.normalized()
	Fx.spawn(&"dust", global_position + Vector3.UP * 0.3, Vector3.UP, 0.9)


## Estado "hurt" (retroceso breve de los enemigos ligeros). Devuelve true si gestionó el turno.
func _run_hurt(delta: float) -> bool:
	if state != &"hurt":
		return false
	_stop(delta, 10.0)
	if state_time >= 0.35:
		_cooldown = maxf(_cooldown, 0.4)
		set_state(&"idle")
	return true


# ---------------------------------------------------------------- reacción al golpe
func _kick_reaction(info: DamageInfo) -> void:
	var kb := info.knockback
	kb.y = 0.0
	if kb.length() < 0.01 and info.source is Node3D and is_instance_valid(info.source):
		kb = global_position - (info.source as Node3D).global_position
		kb.y = 0.0
	if kb.length() < 0.01:
		kb = -forward()
	_last_hit_dir = kb.normalized()
	var local := global_transform.basis.inverse() * _last_hit_dir
	local.y = 0.0
	local = local.normalized()
	var strength := clampf(0.5 + info.amount / 30.0, 0.5, 1.6) * (1.0 - knockback_resistance * 0.7)
	if info.critical:
		strength *= 1.5
	# Se dobla hacia donde lo empujan: +z local = hacia delante (rotación x positiva).
	_react_v += Vector3(local.z * 7.0, 0.0, -local.x * 7.0) * strength
	_react_push += local * 0.18 * strength


func _update_reaction(delta: float) -> void:
	var k := 170.0
	var c := 13.0
	_react_v += (-_react * k - _react_v * c) * delta
	_react += _react_v * delta
	_react.x = clampf(_react.x, -0.9, 0.9)
	_react.z = clampf(_react.z, -0.9, 0.9)
	_react_push = _react_push.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))
	rig.rotation = Vector3(_react.x, 0.0, _react.z)
	rig.position = _react_push


# ---------------------------------------------------------------- post-animación común
func _post_animate(delta: float) -> void:
	_update_reaction(delta)
	_update_head(delta)
	_update_cloth(delta)
	_update_steps()


func _update_head(delta: float) -> void:
	if _look_head == null:
		return
	var yaw := 0.0
	if aggro and is_target_valid() and state != &"stagger":
		var to := target.global_position - global_position
		var local := global_transform.basis.inverse() * to
		yaw = clampf(atan2(local.x, local.z), -_look_limit, _look_limit)
	_look_head.rotation.y = _ease(_look_head.rotation.y, yaw, 8.0, delta)


func _update_cloth(delta: float) -> void:
	if _cloth.is_empty():
		return
	var t := _now()
	var spd := _planar_speed()
	var i := 0
	for c in _cloth:
		var ph := float(i) * 1.7
		var tgt := -spd * 0.09 + sin(t * 3.1 + ph) * 0.12 - _react.x * 0.8
		c.rotation.x = _ease(c.rotation.x, clampf(tgt, -1.1, 0.6), 10.0, delta)
		c.rotation.z = sin(t * 2.3 + ph) * 0.08 - _react.z * 0.6
		i += 1


## Polvo y pisadas cuando el ciclo de paso cruza el suelo (solo cerca del jugador, para no saturar).
func _update_steps() -> void:
	var ph := int(floor(_walk_t / PI))
	if ph == _step_phase:
		return
	_step_phase = ph
	if _planar_speed() < 1.6 or not is_on_floor():
		return
	if is_target_valid() and distance_to_target() < 14.0:
		Fx.spawn(&"step_dust", global_position, Vector3.UP, 0.6 + _planar_speed() * 0.06)
		if randf() < 0.5:
			Audio.play(&"footstep", global_position)


# ---------------------------------------------------------------- modelo
func _add_eyes(parent: Node3D, pos: Vector3, spacing: float, size: float = 0.07) -> void:
	var mat := MeshKit.material(Palette.CURSE, 0.5, Palette.CURSE, 6.0)
	if _eye_glow_mat == null:
		_eye_glow_mat = StandardMaterial3D.new()
		_eye_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_eye_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_eye_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_eye_glow_mat.albedo_color = Color(Palette.CURSE, 0.35)
	for s in [-1.0, 1.0]:
		var p: Vector3 = pos + Vector3(spacing * 0.5 * s, 0.0, 0.0)
		var e := MeshKit.box(Vector3(size, size * 0.7, size * 0.6), Palette.CURSE, p, Vector3.ZERO, parent)
		e.material_override = mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Halo aditivo: brilla en la penumbra y se lee a distancia en tercera persona.
		var halo := MeshKit.sphere(size * 1.7, Palette.CURSE, p + Vector3(0, 0, size * 0.2), parent, 8)
		halo.material_override = _eye_glow_mat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Tiras de tela raída colgando de "parent" (pivotan arriba y se mecen al moverse).
func _add_rags(parent: Node3D, center: Vector3, width: float, depth: float, count: int, color: Color, length: float, back_only: bool = false) -> void:
	for i in count:
		var u := (float(i) + 0.5) / float(count)
		var x := lerpf(-width * 0.5, width * 0.5, u)
		var z := -depth * 0.5 if back_only or i % 2 == 0 else depth * 0.5
		var j := MeshKit.joint("Rag", center + Vector3(x, 0.0, z), parent)
		var l := length * (0.65 + 0.35 * absf(sin(float(i) * 2.7 + 1.3)))
		var col := color.darkened(0.12 * float(i % 3))
		MeshKit.box(Vector3(width / float(count) * 1.05, l, 0.025), col, Vector3(0, -l * 0.5, 0), Vector3(0, 0, sin(float(i) * 3.1) * 6.0), j)
		# punta deshilachada
		MeshKit.prism(Vector3(width / float(count) * 0.9, 0.12, 0.025), col, Vector3(0, -l - 0.05, 0), Vector3(180, 0, 0), j)
		_cloth.append(j)


## Costillas a la vista (huesos sobre un hueco oscuro) en la cara +z del torso.
func _add_ribs(parent: Node3D, center: Vector3, width: float, count: int, side_x: float = 0.0) -> void:
	MeshKit.box(Vector3(width * 0.9, 0.09 * count + 0.04, 0.04), Palette.BLACK, center + Vector3(side_x, 0, -0.01), Vector3.ZERO, parent)
	for i in count:
		var y := center.y + (float(i) - (count - 1) * 0.5) * 0.09
		MeshKit.box(Vector3(width, 0.035, 0.05), Palette.BONE.darkened(0.08), Vector3(center.x + side_x, y, center.z + 0.02), Vector3(0, 0, (float(i) - count * 0.5) * 2.0), parent)
	MeshKit.box(Vector3(0.04, 0.09 * count, 0.05), Palette.BONE.darkened(0.15), center + Vector3(side_x, 0, 0.03), Vector3.ZERO, parent)


## Mandíbula colgante (devuelve el pivote para animarla).
func _add_jaw(head: Node3D, pos: Vector3, width: float, color: Color) -> Node3D:
	var j := MeshKit.joint("Jaw", pos, head)
	MeshKit.box(Vector3(width, 0.06, 0.16), color, Vector3(0, -0.03, 0.06), Vector3.ZERO, j)
	for i in 4:
		MeshKit.box(Vector3(0.025, 0.04, 0.02), Palette.BONE, Vector3(-width * 0.35 + i * width * 0.23, 0.02, 0.13), Vector3.ZERO, j)
	return j


## Pierna con rodilla: devuelve [cadera, rodilla]. La cadera cuelga hacia -y.
func _make_leg(hip_pos: Vector3, parent: Node3D, thigh: float, shin: float, w: float, col_thigh: Color, col_shin: Color, boot: Color) -> Array[Node3D]:
	var hip := MeshKit.joint("Hip", hip_pos, parent)
	MeshKit.box(Vector3(w, thigh, w * 1.08), col_thigh, Vector3(0, -thigh * 0.5, 0), Vector3.ZERO, hip)
	var knee := MeshKit.joint("Knee", Vector3(0, -thigh, 0), hip)
	MeshKit.box(Vector3(w * 0.9, shin, w * 0.95), col_shin, Vector3(0, -shin * 0.5, 0), Vector3.ZERO, knee)
	MeshKit.box(Vector3(w * 1.15, 0.12, w * 1.55), boot, Vector3(0, -shin + 0.02, 0.05), Vector3.ZERO, knee)
	_limbs.append(hip)
	_limbs.append(knee)
	return [hip, knee]


## Brazo con codo: devuelve [hombro, codo]. Cuelga hacia -y.
func _make_arm(sh_pos: Vector3, parent: Node3D, upper: float, fore: float, w: float, col_up: Color, col_fore: Color) -> Array[Node3D]:
	var sh := MeshKit.joint("Shoulder", sh_pos, parent)
	MeshKit.box(Vector3(w, upper, w), col_up, Vector3(0, -upper * 0.5, 0), Vector3.ZERO, sh)
	var el := MeshKit.joint("Elbow", Vector3(0, -upper, 0), sh)
	MeshKit.box(Vector3(w * 0.88, fore, w * 0.88), col_fore, Vector3(0, -fore * 0.5, 0), Vector3.ZERO, el)
	_limbs.append(sh)
	_limbs.append(el)
	return [sh, el]


## Ciclo de piernas con rodillas: la que avanza se dobla (paso con peso). limp > 0 = cojera.
func _gait(legs_l: Array[Node3D], legs_r: Array[Node3D], amp: float, stride: float, delta: float, limp: float = 0.0) -> void:
	var s := sin(_walk_t)
	var c := cos(_walk_t)
	legs_r[0].rotation.x = _ease(legs_r[0].rotation.x, s * stride * amp, 20.0, delta)
	legs_l[0].rotation.x = _ease(legs_l[0].rotation.x, -s * stride * amp * (1.0 - limp), 20.0, delta)
	legs_r[1].rotation.x = _ease(legs_r[1].rotation.x, maxf(0.0, -c) * 1.0 * amp + 0.05, 20.0, delta)
	legs_l[1].rotation.x = _ease(legs_l[1].rotation.x, maxf(0.0, c) * 1.0 * amp * (1.0 - limp * 0.7) + 0.05, 20.0, delta)


## Hitbox enemiga esférica delante del cuerpo (coordenadas locales).
func _make_melee(pos: Vector3, radius: float, dmg: float, force: float = 6.0, poise_dmg: float = 25.0) -> Hitbox:
	var hb := Hitbox.new()
	hb.team = "enemy"
	hb.damage = dmg
	hb.knockback_force = force
	hb.poise_damage = poise_dmg
	hb.source = self
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	hb.add_child(cs)
	hb.position = pos
	add_child(hb)
	return hb


# ---------------------------------------------------------------- movimiento
## Rodea obstáculos del mundo probando varias direcciones con dos rayos (a la altura de los hombros).
func _steer(dir: Vector3) -> Vector3:
	if dir == Vector3.ZERO or not is_inside_tree():
		return dir
	if _detour_t > 0.0:
		dir = dir.rotated(Vector3.UP, 1.25 * _detour_sign)
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3.UP * 0.7
	var side_w := hurtbox_radius * 0.8
	for ang in [0.0, 0.45 * _detour_sign, -0.45 * _detour_sign, 0.9 * _detour_sign, -0.9 * _detour_sign, 1.4 * _detour_sign, -1.4 * _detour_sign, 1.9 * _detour_sign, -1.9 * _detour_sign]:
		var d := dir.rotated(Vector3.UP, ang)
		var side := d.cross(Vector3.UP).normalized() * side_w
		var clear := true
		for off in [side, -side]:
			var q := PhysicsRayQueryParameters3D.create(origin + off, origin + off + d * 1.8, Registry.MASK_WORLD)
			q.exclude = [get_rid()]
			if not space.intersect_ray(q).is_empty():
				clear = false
				break
		if clear:
			return d
	return dir


## Empuje suave para no apelotonarse con otros enemigos.
func _separation() -> Vector3:
	var push := Vector3.ZERO
	for n in get_tree().get_nodes_in_group(Registry.GROUP_ENEMY):
		if n == self:
			continue
		var o := n as Node3D
		if o == null:
			continue
		var d := global_position - o.global_position
		d.y = 0.0
		var l := d.length()
		if l > 0.001 and l < 1.5:
			push += d / l * (1.5 - l)
	return push


func _move(dir: Vector3, speed: float, delta: float, accel: float = 14.0) -> void:
	var d := _steer(dir) if dir != Vector3.ZERO else dir
	if d != Vector3.ZERO and is_inside_tree():
		d = (d + _separation() * 0.8)
		d.y = 0.0
		if d.length() > 1.0:
			d = d.normalized()
	_wanted_speed = maxf(_wanted_speed, speed * d.length())
	var v := Vector2(velocity.x, velocity.z).move_toward(Vector2(d.x, d.z) * speed, accel * delta)
	velocity.x = v.x
	velocity.z = v.y

func _stop(delta: float, decel: float = 18.0) -> void:
	var v := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, decel * delta)
	velocity.x = v.x
	velocity.z = v.y


## Si quiere avanzar y apenas se mueve, se considera atascado y prueba un rodeo lateral un rato.
func _update_stuck(delta: float) -> void:
	if _wanted_speed < 1.0 or _ignores_gravity():
		_stuck_t = maxf(0.0, _stuck_t - delta * 2.0)
		return
	var real := get_real_velocity()
	if Vector2(real.x, real.z).length() < _wanted_speed * 0.25:
		_stuck_t += delta
	else:
		_stuck_t = maxf(0.0, _stuck_t - delta * 2.0)
	if _stuck_t > 0.45:
		_stuck_t = 0.0
		_detour_sign = -_detour_sign if _detour_t > 0.0 else (1.0 if randf() < 0.5 else -1.0)
		_detour_t = 1.2


func _planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Espera su turno rodeando al jugador a "radius", tirando hacia el lado que ve la cámara.
func _circle_target(delta: float, radius: float, speed: float) -> void:
	if not is_target_valid():
		_stop(delta)
		return
	var to_me := global_position - target.global_position
	to_me.y = 0.0
	var cur := atan2(to_me.x, to_me.z)
	var want := cur + 0.5 * _orbit_dir
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() > 0.1:
			# Lado visible: delante del jugador según la cámara (repartidos con _slot_offset).
			var vis := atan2(fwd.x, fwd.z) + _slot_offset
			want = cur + clampf(wrapf(vis - cur, -PI, PI), -0.6, 0.6)
	var goal := target.global_position + Vector3(sin(want), 0.0, cos(want)) * radius
	var d := goal - global_position
	d.y = 0.0
	if d.length() > 0.35:
		_move(d.normalized(), speed, delta)
	else:
		_stop(delta)
	face_direction(direction_to_target(), delta)


## Devuelve true si ya gestionó el turno (reposo o vuelta a casa) y la IA no debe seguir.
func _idle_or_leash(delta: float) -> bool:
	if is_far_from_home():
		_leashing = true
		_release_token()
	if _leashing:
		var to_home := home_position - global_position
		to_home.y = 0.0
		if to_home.length() < 2.0:
			_leashing = false
			aggro = false
			health.heal(health.max_health)
			set_state(&"idle")
			_stop(delta)
			return true
		var dir := to_home.normalized()
		face_direction(dir, delta)
		_move(dir, move_speed, delta)
		return true
	if not aggro or not is_target_valid():
		_release_token()
		_stop(delta)
		return true
	return false

func _has_line_to_target(from: Vector3) -> bool:
	if not is_target_valid():
		return false
	var q := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3.UP * 1.1, Registry.MASK_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- animación
func _ease(cur: float, tgt: float, rate: float, delta: float) -> float:
	return lerpf(cur, tgt, 1.0 - exp(-rate * delta))

## Inclinación del modelo por aturdimiento (el golpe en sí lo hace el muelle del Rig).
func _hurt_lean() -> float:
	var l := -0.12 * (_hurt_t / 0.25)
	if state == &"stagger":
		l = -0.3 + sin(state_time * 22.0) * 0.05
	elif state == &"hurt":
		l = -0.25 * (1.0 - clampf(state_time / 0.35, 0.0, 1.0))
	return l

func _swing_amount() -> float:
	return clampf(_planar_speed() / maxf(move_speed, 0.1), 0.0, 1.0)


# ---------------------------------------------------------------- avisos y muerte
## Aviso de ataque: destello blanco + chispa en un punto local + sonido. Siempre justo antes de golpear.
func _telegraph(local_pos: Vector3, snd: StringName = &"empty_click", fx_scale: float = 1.0) -> void:
	Fx.spawn(&"spark", global_transform * local_pos, Vector3.UP, fx_scale)
	Audio.play(snd, global_position)
	_flash()


## Desplome: cae hacia donde lo empujó el último golpe, las extremidades se descoyuntan,
## baja al suelo si murió en el aire y se deshace en polvo.
func _default_death_anim() -> void:
	if model == null:
		queue_free()
		return
	_death_flop(false)


func _death_flop(sideways: bool) -> void:
	var dir := _last_hit_dir
	if dir.length() < 0.01:
		dir = -forward()
	var local := global_transform.basis.inverse() * dir
	local.y = 0.0
	local = local.normalized() if local.length() > 0.01 else Vector3(0, 0, -1)
	var fall := Vector3(local.z, 0.0, -local.x) * 1.5
	if sideways:
		fall = Vector3(0.0, 0.0, 1.55 if local.x <= 0.0 else -1.55)
	elif absf(fall.x) < 0.6 and absf(fall.z) < 0.6:
		fall.x = -1.5
	var tw := create_tween()
	tw.set_parallel(true)
	# Primero se dobla un poco (rodillas) y luego se desploma con aceleración.
	tw.tween_property(rig, "rotation", fall, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.08)
	tw.tween_property(rig, "position", local * 0.45 + Vector3.DOWN * 0.05, 0.55).set_delay(0.08)
	var ground := _ground_height()
	if global_position.y - ground > 0.3:
		tw.tween_property(self, "global_position:y", ground, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for j in _limbs:
		if is_instance_valid(j):
			var r := j.rotation + Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-0.9, 0.9))
			tw.tween_property(j, "rotation", r, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	tw.set_parallel(false)
	tw.tween_callback(_impact_puff)
	# Pequeño rebote al chocar contra el suelo
	tw.tween_property(rig, "rotation", fall * 0.92, 0.1)
	tw.tween_property(rig, "rotation", fall, 0.12)
	_append_dissolve(tw)


func _impact_puff() -> void:
	Fx.spawn(&"dust", global_position + Vector3.UP * 0.2, Vector3.UP, 1.0)
	Audio.play(&"footstep", global_position)


func _ground_height() -> float:
	if not is_inside_tree():
		return global_position.y
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 30.0, Registry.MASK_WORLD)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return float((r["position"] as Vector3).y) if not r.is_empty() else global_position.y


func _append_dissolve(tw: Tween) -> void:
	tw.tween_interval(1.1)
	tw.tween_callback(_dust_puff)
	tw.tween_property(model, "scale", Vector3.ONE * 0.05, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(model, "position:y", model.position.y - 0.4, 0.8)
	tw.tween_callback(_dust_puff)
	tw.tween_callback(queue_free)

func _dust_puff() -> void:
	Fx.spawn(&"dust", global_position + Vector3.UP * 0.3, Vector3.UP, 1.1)
