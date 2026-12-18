extends Node
## Bus de eventos global (autoload "Events"). Los módulos se comunican SOLO con estas señales
## y con las APIs de GameState / Game / Audio / Fx. No añadas señales sin documentarlas aquí.

# Jugador
signal player_spawned(player: Node3D)
signal player_health_changed(current: float, maximum: float)
signal player_stamina_changed(current: float, maximum: float)
signal player_deadeye_changed(current: float, maximum: float)   # medidor de "Hora Muerta"
signal player_ammo_changed(loaded: int, capacity: int, reserve: int)
signal player_flasks_changed(current: int, maximum: int)       # tragos de whisky
signal player_dynamite_changed(current: int)
signal player_damaged(amount: float, source: Node)
signal player_died(position: Vector3)
signal player_low_health(active: bool)
signal player_parried(attacker: Node)
signal player_mounted_changed(mounted: bool)

# Economía / progresión
signal teeth_changed(total: int)          # dientes de oro (moneda/almas)
signal teeth_dropped(position: Vector3, amount: int)
signal teeth_recovered(amount: int)
signal level_changed(level: int)

# Enemigos y jefes
signal enemy_killed(enemy: Node, teeth: int)
signal boss_started(boss: Node, boss_id: String, display_name: String)
signal boss_health_changed(boss_id: String, current: float, maximum: float)
signal boss_phase_changed(boss_id: String, phase: int)
signal boss_defeated(boss_id: String)

# Mundo
signal campfire_lit(campfire_id: String)
signal campfire_rested(campfire_id: String)     # al descansar: curar, rellenar, reaparecer enemigos
signal zone_entered(zone_id: String)
signal interact_prompt(text: String)            # texto vacío = ocultar
signal message(text: String, duration: float)   # mensaje centrado grande (ej. "HOGUERA ENCENDIDA")
signal subtitle(speaker: String, text: String, duration: float)  # diálogo abajo
signal camera_shake(strength: float, duration: float)
signal game_won()

# UI
signal menu_opened(menu_name: String)
signal menu_closed(menu_name: String)
