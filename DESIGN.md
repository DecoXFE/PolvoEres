# POLVO ERES — Documento de diseño (la biblia del proyecto)

> *"Polvo eres, y en polvo te convertirás... pero en San Ceniza el polvo se levanta y desenfunda."*

Souls-like de vaqueros, indie, en 3D low-poly con cámara en tercera persona sobre el hombro (estilo souls / western AAA), Godot 4.8.
Todo es original: nombres, personajes, lugares y arte. Nada de marcas ni personajes de otros juegos.
Controles de **teclado y ratón** (prioridad máxima: tienen que sentirse precisos y responder al instante).

---

## 1. Premisa

Año 1889. **San Ceniza**, un pueblo minero del desierto, desenterró algo en la Mesa del Juicio: un sol negro.
Desde entonces nadie muere del todo: los muertos se levantan cubiertos de polvo y siguen haciendo lo que hacían.
Tú eres **El Ahorcado**: te colgaron por un robo que sí cometiste, y te despiertas en la horca con la soga
todavía al cuello. Cada vez que mueres, vuelves a la última hoguera. Los **dientes de oro** de los muertos son
la moneda (las "almas"): si mueres, se quedan en tu tumba y tienes una oportunidad de recuperarlos.

Para romper la maldición hay que romper los dos sellos (matar al **Sheriff Sin Cara** y a la **Viuda de Hierro**),
subir a la **Mesa del Juicio** y matar al **Predicador del Sol Negro**... que en su segunda fase se convierte en el
**Bisonte del Fin**, un bisonte esquelético del tamaño de una iglesia con un sol negro entre los cuernos.

Al morir aparece en pantalla, enorme y en rojo: **POLVO ERES**.

## 2. Bucle de juego (souls-like puro)

- Explorar → pelear (cada enemigo puede matarte) → ganar dientes → descansar en una **hoguera** → subir nivel.
- **Descansar** en una hoguera: cura, rellena whisky/balas/dinamita, guarda la partida y **reaparecen los enemigos**
  (se recarga el mundo con un fundido). Desde una hoguera se puede **viajar** a otras hogueras encendidas.
- **Morir**: pantalla "POLVO ERES", vuelves a la última hoguera, tus dientes quedan en una **tumba** (lápida con sombrero
  y brillo dorado) donde moriste. Tócala para recuperarlos. Si mueres antes, se pierden para siempre.
- **Jefes** tras un **muro de polvo** (niebla de jefe): al cruzarlo empieza el combate, barra de vida abajo con el nombre.
- **Estamina**: rodar, correr, golpear y desviar gastan estamina. Sin estamina no puedes rodar.
- **Postura**: los golpes vacían la postura de enemigos; a 0 quedan **aturdidos** y reciben **críticos** (x2.5).
- **Desvío (parry)**: C justo antes del golpe desviable de un enemigo (ventana corta) → aturdimiento largo.
- **Hora Muerta**: medidor dorado que se llena golpeando/matando. F = tiempo bala (x0.25): haz clic sobre enemigos
  para marcarlos (hasta las balas cargadas) y suelta F (o se acaba el medidor) → disparos automáticos a cada marca.
- **NG+**: tras el final se puede empezar NG+ (enemigos x1.5 vida/daño por ciclo, conservas nivel).

## 3. Controles (teclado y ratón)

| Acción | Tecla | Acción InputMap |
|---|---|---|
| Mover | WASD / flechas | move_forward/back/left/right |
| Correr | Shift (mantener) | sprint |
| Rodar (i-frames) | Espacio | dodge |
| Mirar / girar la cámara | Ratón (capturado al jugar) | — |
| Machete (combo 3 golpes) | Clic izquierdo (sin apuntar) | attack |
| Apuntar (zoom sobre el hombro) | Clic derecho mantenido | aim |
| Disparar revólver | Clic izquierdo mientras se apunta | attack (con aim pulsado) |
| Fijar / soltar objetivo | Tab / botón central | lock_on |
| Recargar | R | reload |
| Trago de whisky (curar) | Q | heal |
| Desviar | C / botón lateral ratón | parry |
| Hora Muerta | F | deadeye |
| Lanzar dinamita a la mirilla | G | dynamite |
| Interactuar | E | interact |
| Caballo (silbar / montar / bajar) | H | horse |
| Pausa | Esc / P | pause |
| Pantalla completa | F11 | toggle_fullscreen |

**Cámara en tercera persona** (`CameraRig`): orbital tras el hombro (brazo 4.5 m, altura 1.6 m, desplazada 0.6 m a la
derecha), pitch -55°..+30°, colisión con el mundo, sensibilidad en Ajustes (`UiSettings.look_sens`). A caballo 6 m; con
jefe activo 6.5 m; al apuntar 2.6 m con FOV menor. El movimiento es relativo al yaw de la cámara y el personaje gira hacia
donde camina; al atacar, disparar o apuntar mira hacia donde mira la cámara (o hacia el objetivo fijado).
El ratón está **capturado** mientras se juega y se libera en cualquier menú (pausa, tienda, descanso, muerte, título).
La mirilla es fija en el centro de la pantalla. `Player.get_aim_point()` lanza un rayo desde el centro de la cámara
(mundo + hurtboxes enemigas, 40 m; si no choca, el punto a 40 m). El revólver dispara hacia ese punto y la dinamita
cae allí (máx. 14 m). **Fijar objetivo**: el enemigo vivo más cercano al centro de la pantalla a <25 m; se suelta a >30 m,
al morir o al pulsar otra vez. **Hora Muerta**: clic izquierdo marca al enemigo bajo la mirilla (cono pequeño).

## 4. Números de referencia (equilibrio)

- Jugador: vida 100 (+12/pt de VIGOR), estamina 100 (+8/pt de AGUANTE), regeneración estamina 35/s (pausa 0.6 s tras gastar).
- Velocidad: andar 5.0 m/s, correr 8.0 m/s (12 estamina/s), rodar 0.45 s cubriendo ~5 m, i-frames 0.08–0.38 s, coste 22.
- Machete: daño `GameState.melee_damage()` (22 base), combo 3 golpes (1.0x, 1.0x, 1.6x), coste 14 por golpe, alcance 2.2 m, arco 110°.
- Revólver: daño `GameState.gun_damage()` (26 base), 6 balas, cadencia 0.32 s, alcance 40 m, recarga 1.4 s (puedes moverte lento).
- Whisky: cura `GameState.heal_amount()` (45 base), animación de beber 0.9 s (movimiento al 35%), 3 tragos.
- Dinamita: mecha 1.6 s, radio 4 m, 90 de daño, hace daño a TODOS (también al jugador).
- Desvío: ventana 0.18 s, coste 15 estamina, si falla 0.35 s de recuperación.
- Hora Muerta: medidor 100; +8 por golpe acertado, +20 por muerte; dura hasta 4 s reales; time_scale 0.25.
- Enemigos comunes: 40–90 de vida, 10–25 de daño, 25–80 dientes. Jefes: 900–2200 de vida, 800–3000 dientes.
- Coste de nivel: `GameState.level_up_cost()`.

## 5. Mundo (coordenadas en metros; Y arriba; el suelo es y = 0; el norte es -Z)

```
                          z=-300  [ARENA FINAL: cima de la Mesa]  (0,0,-268) jefe Predicador
                                   muro de polvo en z=-245
                          z=-215  HOGUERA "mesa" (0,0,-212)
                                   camino de la cresta (requiere los 2 sellos: puerta en z=-165)
   z=-125 [PLAZA: jefe Sheriff] (0,0,-128), muro de polvo z=-112
   z=-60..-110 Calle mayor de SAN CENIZA (saloon, sheriff, iglesia, funeraria)     --> salida este (40,0,-85)
   HOGUERA "town" (7,0,-60), EL ENTERRADOR (tienda) en (12,0,-64)                     desierto con raíles
                                                                                      HOGUERA "canyon" (75,0,-88)
                                                                                      cañón y mina (90..135, -70..-110)
                                                                                      muro de polvo x=138
                                                                                      [PATIO FERROVIARIO] (160,0,-90) jefe Viuda
   z=0   CEMENTERIO DE LA HORCA: horca (0,0,8) donde despiertas, HOGUERA "gallows" (0,0,0)
   z=+30 límite sur
```
- Zonas (`Registry.ZONE_*`): gallows (z>-40), town (-40>z>-135, x<35), canyon (x>35), mesa (z<-135).
- Desierto abierto entre zonas: el caballo es útil ahí. Límites del mapa con acantilados/rocas altas.
- La **Puerta del Juicio** (z=-165) se abre si `GameState.is_boss_defeated("sheriff") and ...("widow")`; si no, cartel:
  "DOS SELLOS GUARDAN LA MESA".
- Los mensajes de zona se muestran al entrar (Events.zone_entered + Events.message).
- Enemigos (pocos y peligrosos, estilo souls; ~20 en total): gallows (2 necrófagos, 1 buitre), camino (2 coyotes), town (2 necrófagos, 2 pistoleros
  en esquina/porche/balcón + 1 cactus en la plaza), canyon (2 pistoleros, 2 dinamiteros, 1 buitre), cresta de la mesa (necrófago, pistolero,
  dinamitero, buitre + cactus). Dos cactus sueltos en el desierto.
- Coleccionables (pickups): balas, dinamita, frasco extra de whisky (2 en el mundo: sube flasks_max), dientes.

## 6. Personajes

### El Ahorcado (jugador)
Sombrero negro ancho, poncho rojo oscuro, soga colgando del cuello, cara de calavera con ojos verdes malditos.
Revólver plateado y machete. Animación procedural (balanceo de brazos/piernas, inclinación al correr, rodar = giro).

### Enemigos (`actors/enemies/<id>/<id>.tscn`, extienden `EnemyBase`)
| id | Nombre | Comportamiento |
|---|---|---|
| ghoul | Peón Necrófago | Minero zombi con pico. Se acerca, golpe lento desviable (telegrafiado 0.6 s), a veces carga. |
| gunslinger | Pistolero Hueco | Mantiene 8–14 m, apunta con láser rojo 0.7 s y dispara (esquivable rodando). Recarga 2 s. |
| coyote | Coyote Espectral | Rápido, en manada (spawner de 3), rodea y muerde, poca vida, huye al recibir golpes. |
| dynamiter | Minero Dinamitero | Lanza dinamita con arco (usa `Registry.SCENE_DYNAMITE`), huye si te acercas. |
| cactus | Cactus Maldito | Parece un cactus normal; despierta si te acercas (<5 m): latigazo de brazos y ráfaga de espinas. Inmóvil. |
| vulture | Buitre Carroñero | Vuela en círculos (y≈4), se lanza en picado, vulnerable tras el picado. Ignora gravedad. |

### Jefes (`actors/bosses/<id>/<id>.tscn`, extienden `EnemyBase` con is_boss=true)
1. **El Sheriff Sin Cara** (plaza de San Ceniza, 1100 vida). Cara lisa de cera con una estrella de sheriff clavada en la frente.
   F1: duelos (se queda quieto, cuenta "uno... dos..." y dispara ráfagas de 3), patadas, carga con escopeta.
   F2 (50%): invoca 2 ayudantes necrófagos, abanico de 6 balas en cono, lanza su estrella como bumerán.
2. **La Viuda de Hierro** (patio ferroviario, 1500 vida). Una locomotora negra con ocho patas de raíl y un velo de vapor.
   Embiste en línea recta (telegrafiada con faro), escupe carbón ardiente (charcos de fuego), pisotones. F2: silbato que
   aturde, gira sobre sí misma con las patas, llueven brasas. Su punto débil: la caldera (golpes por detrás x1.5).
3. **El Predicador del Sol Negro** (cima de la Mesa, 1300 + 2200 vida). F1: predicador alto con Biblia en llamas,
   teletransportes en polvo, columnas de fuego negro, invoca buitres. F2 (al morir la F1): se funde con el sol negro y
   se alza el **Bisonte del Fin** (escala 6x, cuerno ardiente): estampidas de bisontes fantasma que cruzan la arena,
   rayo del sol negro que barre la arena, embestida que deja grietas de fuego. Al morir: explosión de luz,
   `Game.win()` tras 4 s. LA MAYOR BARBARIDAD DEL JUEGO.

### Otros
- **El Enterrador** (tienda, junto a la hoguera del pueblo): enterrador altísimo y educado. Vende balas, dinamita,
  mejora de whisky (`flask_level`), balas de plata (`silver_bullets`), cinturón (más reserva de balas).
- **Ceniza** (caballo): caballo espectral negro con crin de llamas verdes. H lo invoca (aparece galopando), H/E monta.

## 7. Arquitectura técnica

### Autoloads (API estable — no cambiar firmas)
- `Events` (core/events.gd): bus de señales. ÚNICA vía de comunicación entre módulos (más estas APIs).
- `GameState` (core/game_state.gd): progresión, consumibles, mundo, guardado. Fuente de verdad de dientes/balas/whisky/dinamita.
- `Game` (core/game.gd): InputMap, escenas con fundido, menús (`open_menu`/`close_menu`), muerte/reaparición,
  `rest_at_campfire`, `travel_to_campfire`, `hitstop`, `set_slow_motion`/`reset_time_scale`, `shake`, `get_player()`, `win()`.
- `Audio` (audio/audio_manager.gd): `play(name, pos)`, `play_ui(name)`, `play_music(track)`, `stop_music()`.
- `Fx` (fx/fx.gd): `spawn(kind, pos, normal, scale)`, `bullet_trail(from, to)`, `damage_number(pos, amount, crit)`.
- `DevTools`: solo desarrollo (capturas/entrada simulada).

### Clases comunes (core/)
- `Registry`: rutas de escenas, capas, máscaras, grupos, zonas. **Si creas una escena del contrato, usa su ruta exacta.**
- `DamageInfo`, `Health`, `Hurtbox` (recibe), `Hitbox` (golpea), `Combat.hitscan()`, `Combat.explode()`.
- `EnemyBase`: base de enemigos y jefes (vida, postura, aturdir, desvío, crítico, muerte, dientes, eventos de jefe).
- `MeshKit` + `Palette`: modelos low-poly con primitivas y paleta común.

### Contratos entre módulos
- **Jugador** (`actors/player/player.tscn`, raíz CharacterBody3D, grupo "player", clase `Player`):
  propiedades `dead: bool`, `health: Health`; métodos `take_damage(info) -> bool`, `get_aim_point() -> Vector3`,
  `set_mounted(horse: Node3D)` / `set_mounted(null)`, `teleport_to(transform: Transform3D)`, `is_rolling() -> bool`.
  Al aparecer emite `Events.player_spawned(self)`; al morir `Events.player_died(global_position)`.
  Incluye su propia cámara (`CameraRig`, top_level) que escucha `Events.camera_shake`.
  Interactuar (E): busca Areas en el grupo "interactable" que solapen su sensor y llama a `interact(player)`;
  el texto sale de `get_interact_text() -> String` → `Events.interact_prompt`.
- **Interactuables** (hoguera, tienda, tumba, carteles, puerta): Area3D (o nodo con Area3D) en capa `interact`,
  en el grupo "interactable", con `get_interact_text() -> String` e `interact(player: Node3D) -> void`.
- **Hoguera** (`systems/campfire/campfire.tscn`): `@export var campfire_id: String`, `@export var display_name`.
  Al interactuar: si no estaba encendida → `GameState.light_campfire(id)`, `Events.message("HOGUERA ENCENDIDA")`;
  después abre `Game.open_menu(Registry.SCENE_REST_MENU)` y le pasa el id con `menu.setup(campfire_id)`.
  Método `get_spawn_transform() -> Transform3D` (punto delante del fuego mirando al fuego).
- **Mundo** (`world/world.tscn`): construye todo por código; instancia jugador en la hoguera `GameState.last_campfire`
  (o en la horca si es partida nueva: despertar en (0,0,8)); instancia la tumba si `GameState.grave` no está vacío
  (y la zona coincide); instancia jefes solo si no están derrotados. Expone `get_campfire(id)`.
- **Muro de polvo** (`systems/dust_wall/dust_wall.tscn`): `@export var boss_id`, `@export var boss_path: NodePath`.
  Bloquea con capa `barrier` mientras el jefe está vivo y el combate activo; el jugador lo cruza con E
  (o al tocarlo) → empieza el combate: `boss.start_fight()` y el muro se cierra detrás. Al morir el jefe desaparece.
- **Jefes**: método `start_fight()` → emiten `Events.boss_started(self, boss_id, nombre)`; usan
  `Events.boss_health_changed` (lo hace EnemyBase) y `Events.boss_phase_changed`. `EnemyBase` emite `boss_defeated`.
  Tras derrotar: `Events.message("VENCIDO", 4.0)` lo hace la UI al recibir boss_defeated (texto "ENEMIGO ABATIDO" estilo western).
  Si el jugador muere, el mundo se recarga y el jefe vuelve con vida completa.
- **Dinamita** (`systems/dynamite/dynamite.tscn`, RigidBody3D o Node3D con física propia):
  `func throw(from: Vector3, target: Vector3, thrower: Node, fuse: float = 1.6) -> void` — arco parabólico,
  rebota, mecha con chispas, explota con `Combat.explode(self, pos, 4.0, 90.0, thrower, true)`.
- **Pickup** (`systems/pickup/pickup.tscn`): `@export_enum("ammo","dynamite","flask","teeth","whisky_upgrade") var kind`,
  `@export var amount`, `@export var pickup_id` (si no vacío, se recoge una sola vez: `GameState.set_flag("pickup_"+id)`).
- **Spawner** (`systems/spawner/enemy_spawner.tscn`): `@export var enemy_id` (clave de `Registry.ENEMY_SCENES`),
  `@export var count`, `@export var radius`. Instancia al entrar en el árbol.
- **Caballo** (`actors/horse/horse.tscn`): `func summon(near: Vector3)`, montado lleva al jugador
  (llama `player.set_mounted(self)`), galope 14 m/s con Shift, el jugador puede disparar montado (no machete).
  Bajar con H o E, o si recibe daño fuerte. Solo existe uno (grupo "horse").
- **Menús** (`ui/...`): raíz `Control` a pantalla completa; se abren con `Game.open_menu(ruta)` (pausan) y se cierran
  con `Game.close_menu(self)`. Rest menu: `setup(campfire_id)`. Shop: `setup()`. Death screen: sin input.
  Funcionan con ratón (botones) y teclado (Esc cierra).
- **HUD** (`ui/hud/hud.tscn`, CanvasLayer): lo instancia `Game` al aparecer el jugador. Vida (rojo), estamina (verde
  apagado), Hora Muerta (oro), tambor del revólver con 6 balas + reserva, whisky, dinamita, dientes (abajo dcha.),
  barra de jefe abajo-centro, mensajes grandes centrados, subtítulos, prompt de interactuar, nombre de zona,
  viñeta roja al recibir daño, efecto sepia/viñeta durante Hora Muerta (Engine.time_scale < 0.5), mirilla.

### Física
Capas 3D: 1 world, 2 player, 3 enemy, 4 player_hurtbox, 5 enemy_hurtbox, 6 interact, 7 pickup, 8 barrier
(usa `Registry.MASK_*`). Los cuerpos colisionan con world (+barrier el jugador y enemigos).
Las balas son hitscan (`Combat.hitscan`), con trazador visual (`Fx.bullet_trail`).

### Audio (nombres que el módulo de audio DEBE proporcionar; todos los módulos pueden usarlos)
Efectos: gunshot, gunshot_enemy, reload, empty_click, ricochet, slash, slash_heavy, hit_flesh, hit_metal, player_hurt,
player_death, dodge, footstep, parry, critical, drink, explosion, fuse, dynamite_throw, teeth_pickup, pickup,
campfire_light, campfire_rest, ui_move, ui_select, ui_back, level_up, deadeye_on, deadeye_mark, deadeye_off,
horse_whistle, horse_gallop, horse_neigh, ghoul_growl, coyote_howl, vulture_screech, cactus_rustle, boss_roar,
sheriff_count, train_whistle, train_steam, bell, thunder, dust_wall, door_open, grave_whisper, preacher_chant,
bison_roar, stampede, sun_beam, victory, bell_toll.
Música (pistas): title, gallows, town, canyon, mesa, boss_sheriff, boss_widow, boss_final, rest, ending.
(Si un nombre no existe, `Audio.play` no hace nada: nunca debe dar error.)

### Dirección de arte
- Low-poly con primitivas (`MeshKit`), colores de `Palette`, sin texturas externas. Siluetas legibles desde atrás y desde lejos.
- Atardecer eterno: cielo naranja/morado, sol bajo, sombras largas, niebla de polvo cálida, partículas de polvo.
  La Mesa del Juicio: cielo oscuro con un **sol negro** con corona verde.
- Los malditos tienen ojos verdes emisivos (`Palette.CURSE`). Sangre oscura. Polvo en cada paso y golpe.
- Feedback de golpe: hitstop, destello blanco, sangre, número de daño, sacudida de cámara en golpes fuertes.

## 8. Reglas de código
- GDScript con **tipado estático** siempre (`var x: int`, `:=`, tipos de retorno). Indentación con TABULADORES.
- API de Godot **4.8**: si dudas de un método, consulta `.\dev.cmd api Clase.miembro` (o `engine/docs/`).
  Nada de Godot 3: `await` (no yield), `@export`/`@onready`, `signal.connect(callable)`, `instantiate()`,
  `CharacterBody3D.velocity` + `move_and_slide()` sin argumentos, `create_tween()`, `FileAccess`.
- Comentarios en español. Nombres de código en inglés.
- No toques archivos de otro módulo ni `project.godot`, `core/` o `addons/`. Si necesitas algo de core, pídelo en tu informe.
- Todo lo que se construya por código debe funcionar sin el editor (el mundo se genera al cargar).
- Nada de `print` ruidoso en bucles. Errores con `push_error`/`push_warning` solo si son reales.
- Rendimiento: objetivo 60+ fps. Pocas luces con sombra (1 sol + hogueras sin sombra), partículas GPU moderadas.

## 9. Contratos añadidos (integración)
- **Caballo "Ceniza"** (`actors/horse/horse.gd`, clase `Horse`, grupo `horse`): `summon(near)`, `mount(player)`, `dismount()`,
  `drive(dir, max_speed)`, `is_ridden()`, `get_saddle_position()`. Jugador: `Player.is_mounted()`; H silba/monta/desmonta, E también.
  Montado: 9 m/s (14 con Shift), sin machete ni rodar; un golpe >=20% de la vida máxima lo derriba. Test: `--call=dev_horse@N`.
  No se invoca durante combates de jefe. Al recargar el mundo el caballo desaparece (hay que silbar de nuevo).
- **Cactus Maldito** (`actors/enemies/cactus/`, `Registry.ENEMY_CACTUS`): inmóvil; despierta a <5 m con línea de visión o al recibir daño;
  latigazo desviable y ráfaga de 7 espinas hitscan NO desviable (esquivar rodando).
- Variantes de ataque: agarrón del necrófago (no desviable), abanico del pistolero, doble picado del buitre, fardo de dinamita (<40% vida).
- `Events.player_low_health(active: bool)`: emitida por el jugador por debajo del 30% de vida.
- Jefes (`BossBase`): tarjeta de intro, fase 2 "SE ENFURECE" con brasas en la arena, muerte en cámara lenta.
- `GameState.SAVE_PATH` es var (los tests la redirigen a `user://test_partida.json`). Morir con 0 dientes ya no borra la tumba previa.
- UI: `SettingsPanel`, `StatsView`, `UiSettings` (`user://ui_ajustes.cfg`), flag `tutorial_seen`. Mundo: `world_decor.gd`, `shortcut_gate.gd`.
- Audio: `campfire_loop` y `wind_*` son streams en bucle solo para la capa de ambiente (no usar `Audio.play`).
