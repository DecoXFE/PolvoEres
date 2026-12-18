class_name Registry
extends RefCounted
## Contrato central del proyecto: rutas de escenas, capas de física, grupos e IDs.
## TODOS los módulos usan estas constantes; si un módulo crea una escena, debe estar EXACTAMENTE en su ruta.

# --- Escenas principales -------------------------------------------------------------
const SCENE_BOOT := "res://main/boot.tscn"
const SCENE_TITLE := "res://ui/title/title_screen.tscn"
const SCENE_SPLASH := "res://ui/splash/splash.tscn"   # intro de logos
const SCENE_WORLD := "res://world/world.tscn"
const SCENE_ENDING := "res://ui/ending/ending.tscn"

# --- Actores -------------------------------------------------------------------------
const SCENE_PLAYER := "res://actors/player/player.tscn"
const SCENE_HORSE := "res://actors/horse/horse.tscn"

const ENEMY_GHOUL := "res://actors/enemies/ghoul/ghoul.tscn"            # Peón Necrófago (cuerpo a cuerpo, pico)
const ENEMY_GUNSLINGER := "res://actors/enemies/gunslinger/gunslinger.tscn"  # Pistolero Hueco (dispara a distancia)
const ENEMY_COYOTE := "res://actors/enemies/coyote/coyote.tscn"          # Coyote Espectral (rápido, en manada)
const ENEMY_DYNAMITER := "res://actors/enemies/dynamiter/dynamiter.tscn"  # Minero Dinamitero (lanza dinamita)
const ENEMY_CACTUS := "res://actors/enemies/cactus/cactus.tscn"          # Cactus Maldito (emboscada, pinchos)
const ENEMY_VULTURE := "res://actors/enemies/vulture/vulture.tscn"       # Buitre Carroñero (volador, en picado)
const ENEMY_SCENES: Dictionary = {
	"ghoul": ENEMY_GHOUL,
	"gunslinger": ENEMY_GUNSLINGER,
	"coyote": ENEMY_COYOTE,
	"dynamiter": ENEMY_DYNAMITER,
	"cactus": ENEMY_CACTUS,
	"vulture": ENEMY_VULTURE,
}

const BOSS_SHERIFF := "res://actors/bosses/sheriff/sheriff.tscn"        # El Sheriff Sin Cara (pueblo)
const BOSS_WIDOW := "res://actors/bosses/widow/widow.tscn"              # La Viuda de Hierro (cañón/ferrocarril)
const BOSS_PREACHER := "res://actors/bosses/preacher/preacher.tscn"     # El Predicador del Sol Negro -> Bisonte del Fin
const BOSS_SCENES: Dictionary = {
	"sheriff": BOSS_SHERIFF,
	"widow": BOSS_WIDOW,
	"preacher": BOSS_PREACHER,
}
const BOSS_NAMES: Dictionary = {
	"sheriff": "EL SHERIFF SIN CARA",
	"widow": "LA VIUDA DE HIERRO",
	"preacher": "EL PREDICADOR DEL SOL NEGRO",
}

# --- Sistemas / objetos del mundo ----------------------------------------------------
const SCENE_CAMPFIRE := "res://systems/campfire/campfire.tscn"
const SCENE_GRAVE := "res://systems/grave/grave.tscn"            # tumba con los dientes perdidos al morir
const SCENE_DUST_WALL := "res://systems/dust_wall/dust_wall.tscn"  # muro de polvo (niebla de jefe)
const SCENE_PICKUP := "res://systems/pickup/pickup.tscn"
const SCENE_UNDERTAKER := "res://systems/undertaker/undertaker.tscn"  # tendero: El Enterrador
const SCENE_DYNAMITE := "res://systems/dynamite/dynamite.tscn"    # dinamita lanzada (jugador o enemigos)
const SCENE_ENEMY_SPAWNER := "res://systems/spawner/enemy_spawner.tscn"
const SCENE_MESSAGE_SIGN := "res://systems/sign/message_sign.tscn"   # cartel/lápida con texto

# --- Interfaz ------------------------------------------------------------------------
const SCENE_HUD := "res://ui/hud/hud.tscn"
const SCENE_PAUSE := "res://ui/pause/pause_menu.tscn"
const SCENE_DEATH := "res://ui/death/death_screen.tscn"
const SCENE_REST_MENU := "res://ui/rest/rest_menu.tscn"   # hoguera: descansar, subir nivel, viajar
const SCENE_SHOP := "res://ui/shop/shop_menu.tscn"

# --- Capas de física 3D (número de capa, 1..32) ----------------------------------------
const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 3
const LAYER_PLAYER_HURTBOX := 4
const LAYER_ENEMY_HURTBOX := 5
const LAYER_INTERACT := 6
const LAYER_PICKUP := 7
const LAYER_BARRIER := 8

# Máscaras (bits) listas para usar
const MASK_WORLD := 1 << (LAYER_WORLD - 1)
const MASK_PLAYER := 1 << (LAYER_PLAYER - 1)
const MASK_ENEMY := 1 << (LAYER_ENEMY - 1)
const MASK_PLAYER_HURTBOX := 1 << (LAYER_PLAYER_HURTBOX - 1)
const MASK_ENEMY_HURTBOX := 1 << (LAYER_ENEMY_HURTBOX - 1)
const MASK_INTERACT := 1 << (LAYER_INTERACT - 1)
const MASK_PICKUP := 1 << (LAYER_PICKUP - 1)
const MASK_BARRIER := 1 << (LAYER_BARRIER - 1)

# --- Grupos --------------------------------------------------------------------------
const GROUP_PLAYER := &"player"
const GROUP_ENEMY := &"enemy"
const GROUP_BOSS := &"boss"
const GROUP_CAMPFIRE := &"campfire"
const GROUP_INTERACTABLE := &"interactable"
const GROUP_RESPAWNABLE := &"respawnable"   # enemigos que reaparecen al descansar

# --- Zonas del mapa ------------------------------------------------------------------
const ZONE_GALLOWS := "gallows"      # Cementerio de la Horca (inicio)
const ZONE_TOWN := "town"            # Pueblo de San Ceniza
const ZONE_CANYON := "canyon"        # Cañón del Ferrocarril Muerto
const ZONE_MESA := "mesa"            # Mesa del Juicio (final)
const ZONE_NAMES: Dictionary = {
	"gallows": "CEMENTERIO DE LA HORCA",
	"town": "SAN CENIZA",
	"canyon": "CAÑÓN DEL FERROCARRIL MUERTO",
	"mesa": "LA MESA DEL JUICIO",
}
