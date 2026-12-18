# POLVO ERES — instrucciones para Claude

Souls-like western en **Godot 4.8** (GDScript, 3D low-poly, cámara en tercera persona sobre el hombro). Diseño completo y contratos entre módulos:
@DESIGN.md

El usuario habla español (tono informal) y delega las decisiones técnicas. Respóndele en español, claro y sin jerga.

## Estructura
- `game/` — proyecto Godot (`res://`). `core/` (contratos y autoloads), `actors/`, `world/`, `systems/`, `ui/`,
  `audio/`, `fx/`, `tests/`, `addons/gut` (tests), `addons/dev_tools` (capturas, entrada simulada, validador).
- `engine/` — Godot 4.8 en modo autocontenido (ignorado por git; se reinstala con `.\dev.cmd setup`).
  `engine/docs/` = referencia exacta de la API 4.8 (XML + `extension_api_with_docs.json`).
- `tools/dev.ps1` — herramientas; se usan con `.\dev.cmd <comando>` (PowerShell) o `./dev.cmd <comando>` (Bash).
- `builds/` (exportaciones) y `shots/` (capturas) están ignorados.

## Comandos
| Comando | Qué hace |
|---|---|
| `.\dev.cmd check [rutas]` | Importa y carga cada script/escena; falla si hay errores. Con rutas (`actors/player`) valida solo eso. |
| `.\dev.cmd test [--select=archivo]` | Tests GUT en `game/tests/` (headless). |
| `.\dev.cmd smoke [escena] [--frames=600]` | Ejecuta sin ventana N fotogramas y falla con errores de ejecución. |
| `.\dev.cmd shot [escena] --frames=60,120 --name=x` | Abre ventana, juega N fotogramas y guarda PNG en `shots/` (míralas con Read). |
| `--hold=accion@A-B`, `--look=dx:dy@A-B` (giro de cámara), `--click=X:Y@F`, `--rclick=X:Y@F`, `--aim=X:Y@F`, `--call=metodo@F` | Entrada simulada en smoke/shot (coordenadas del viewport 1920x1080 lógico; `--call` llama a métodos de nodos del grupo `dev_hooks`). |
| `.\dev.cmd verify` | check + test + smoke. Obligatorio antes de dar algo por terminado. |
| `.\dev.cmd run` / `editor` | Lanza el juego / el editor para el usuario. |
| `.\dev.cmd export` | Exporta `builds/windows/PolvoEres.exe`. |
| `.\dev.cmd api Clase[.miembro]` | Firma exacta de la API de Godot 4.8. Úsalo ante cualquier duda. |

Todas las ejecuciones de Godot están serializadas con un mutex: varios agentes pueden lanzarlas a la vez sin romper `.godot/`.
En PowerShell pon entre comillas las listas con comas: `--frames="60,120"`.

## Reglas
- GDScript 4.8 con tipado estático, tabuladores, sin sintaxis de Godot 3 (ver DESIGN.md §8). Comprueba la API con `dev api`.
- Respeta las rutas de `core/registry.gd` y los contratos de DESIGN.md §7. No cambies firmas de autoloads ni `project.godot`
  sin actualizar DESIGN.md.
- Escenas `.tscn` a mano: formato `[gd_scene format=3]`, `ext_resource` con `path` (el uid es opcional), nodos con `parent=`.
  Preferimos construir geometría por código (MeshKit) y dejar las `.tscn` pequeñas.
- Tras cada cambio: `.\dev.cmd check`, tests si tocan lógica, y una captura (`shot`) si cambia algo visual. Mira la imagen.
- Commits locales pequeños cuando algo queda verificado (el usuario dio permiso general). Nunca `push` sin pedirlo.
