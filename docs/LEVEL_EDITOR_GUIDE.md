# Construir niveles de SOMBRA en el editor

Todos los objetos jugables están en `scenes/library/`. Son escenas independientes: arrástralas
desde el panel *FileSystem* a un nivel, muévelas, rótalas, duplícalas (Ctrl+D) y configúralas en
el *Inspector*. El juego las detecta por su script: no hay que registrar nada en código.

Escena de prueba: `scenes/test/library_test_room.tscn` (pulsa F6 con ella abierta).

## Biblioteca

| Carpeta | Escena | Script | Qué se configura en el Inspector |
| --- | --- | --- | --- |
| `Static_Lanterns/` | `static_lantern.tscn` | `SombraLantern` | `facing` (BACK/RIGHT/LEFT), `lit`, `interaction` (NONE = solo palancas, TOGGLE = E enciende/apaga, ROTATE = E gira), `light_size` (lado del cuadro de luz, 6 m) |
| `Movable_Lanterns/` | `movable_lantern.tscn` | `SombraLantern` | Igual, con `pushable = true`, `interaction = ROTATE`, `light_size = 10` |
| `Decorative_Boxes/` | `decorative_crate.tscn` | — | Solo colisión: bloquea al cuerpo, no se empuja y no proyecta sombra |
| `Movable_Boxes/` | `movable_crate.tscn`, `movable_crate_tall.tscn` | `SombraMovableBox` | `casts_wall_shadow`. El tamaño sale de la colisión, así que escalar o rotar la caja en el editor también cambia su plataforma de sombra |
| `Gates/` | `iron_grate.tscn`, `sealed_door.tscn` | `SombraGate` | `open_offset` (cuánto se desplaza al abrir), `open_duration`, `start_open` |
| `Levers/` | `shadow_lever.tscn` | `SombraLever` | `targets` (lista de nodos que activa), `one_shot`, `reach_along_wall`, `reach_vertical`, `activation_message` |
| `Environment/` | `stone_floor.tscn`, `stone_floor_connector.tscn`, `receiver_wall.tscn` | — | Suelo de 20×20 con superficie en y = 0, conector de 4 m y pared receptora de 20×10 |
| `Props/` | (vacía) | — | Reservada para decoración ambiental |

Todos los pivotes están en la base del objeto: con `y = 0` el objeto queda apoyado en el suelo.
Las palancas son la excepción: su origen es el punto que la sombra tiene que alcanzar.

## Montar una sala

1. Crea un `Node3D`, asígnale `scripts/library/sombra_room.gd` (clase `SombraRoom`) y ponlo en
   `x = 0`, sin rotar. En el editor se dibuja el contorno: las paredes receptoras en ámbar y el
   punto de aparición en cian.
   - `spawn_offset`: dónde aparece el cuerpo, relativo al centro de la sala.
   - `center_offset_z`: solo hace falta si la geometría no está centrada en el nodo (los dos
     niveles del capítulo la usan).
   - `enter_message`, `is_final_room`, `exit_message`.
2. Añade dentro un `stone_floor` y tres `receiver_wall`:
   - BACK en `(0, 0, -10.25)`;
   - LEFT en `(-10.25, 0, 0)` y RIGHT en `(10.25, 0, 0)`, ambas rotadas 90° en Y.
   - El lado +Z queda abierto para la cámara.
3. Coloca linternas, cajas, rejas y palancas. Monta cada palanca a unos 0,65 m de su pared
   (por ejemplo, `z = -9.35` en la pared BACK) y a la altura que deba alcanzar la sombra.
   Arrastra la reja, puerta o linterna que quieras activar a la lista `targets` de la palanca.
4. La escena raíz del juego necesita `scripts/main.gd`. `scenes/main.tscn` contiene las salas
   del capítulo dentro de `Rooms`. Para añadir una sala, instánciala ahí y colócala a lo largo
   de Z (las salas existentes tienen su centro en `z = 0` y `z = -24`).

## Reglas del sistema de sombras (sin cambios)

- Cada sala mide 20×20. Sus paredes receptoras están en x = −10, x = +10 y z = centro − 10.
  Por eso la sala debe estar centrada en x = 0.
- Una linterna encendida proyecta un cuadro de `light_size` × `light_size` sobre su pared,
  desde el suelo hacia arriba.
- La sombra solo puede soltarse y moverse dentro de un cuadro iluminado.
- Las cajas funcionales que caen dentro de un cuadro se convierten en plataformas. Son 1:1 con
  la anchura de la caja vista desde esa pared y con su altura.
- El cuerpo empuja cajas y linternas `pushable` por la cara que toca. Nunca salen de su sala.
- R reinicia la sala activa: todos sus objetos vuelven al estado guardado en la escena.

## Comprobaciones automáticas

```powershell
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/smoke_check.gd
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/library_check.gd
```

## Atrezo (`scenes/library/Props/`) y metadatos útiles

- **Atrezo con colisión** (modelos CC0 a escala ×1,8 de "mundo gigante", pivote en el suelo):
  - `rusted_bed_frame`, `old_wheelchair`, `vintage_suitcases`, `spinning_wheel`;
  - `worn_bookshelf`, `grandfather_clock`, `cardboard_box`, `rocking_chair`, `old_shelf`.
- **Sin colisión:** `dirty_rug`, `empty_picture_frame` (pivote en la pared), `hanging_dead_bulb`
  (pivote en el techo, no emite luz) y `dust_motes`.
- **Metadatos que se pueden poner en la raíz de cualquier instancia** (Inspector › Metadata):
  - `receiver_wall = "LEFT" | "BACK" | "RIGHT" | "AUTO"`: el objeto, apoyado en esa pared, se
    oculta con ella cuando la cámara gira hacia ese lado.
  - `room1_divider = true`: marca el muro del fondo compartido con la sala siguiente. Nunca se
    oculta, y la cámara orbital no lo cruza.
  - `hide_on_side_view = true`: se oculta en las vistas laterales. Lo usa la reja, que vista de
    canto taparía la cámara.
  - `keep_in_shadow_view = true`: sigue visible en modo sombra (piezas que forman parte de un
    muro, como una puerta sellada).
- **No pongas atrezo** delante del cuadro de luz de una linterna ni de una palanca, ni en el
  camino necesario para resolver el puzzle.

## Palancas de sombra, mecanismos y final (salas 3 y 4)

- **`Levers/pillar_lever.tscn`** (`SombraLever` con `projected = true`):
  - Es una palanca física 3D. Colócala encima de una columna, un poste o cualquier estructura.
  - El cuerpo no puede usarla. Cuando una linterna la ilumina, su silueta (carcasa y mango) cae
    en la pared 1:1, igual que la de una caja, y la sombra tira de esa silueta con E. La palanca
    real gira a la vez.
  - `needs_footing = true` obliga a la sombra a estar apoyada; impide accionarla en mitad de un salto.
  - Las tres salas la usan: en las salas 1 y 2 va sobre `iron_post_stand(_tall).tscn`, a la misma
    altura que tenía la palanca de pared. `shadow_lever.tscn` (palanca de pared) sigue disponible.
- **Proyectores fijos** (`SombraMovableBox` con `pushable = false`): no se empujan, pero su silueta
  cae en la pared iluminada.
  - `solid_shadow = false` hace que la sombra se dibuje sin bloquear a la figura. Es el caso de los
    postes finos.
  - Ejemplos: `Decorative_Boxes/crate_stack_ledge.tscn` (pila de 9 cajas, cornisa de 4,2 m) y los
    postes.
- **`Environment/lift_column.tscn`** (`SombraLiftColumn`): columna que baja `active_offset` cuando
  un mecanismo la activa y sube al soltarlo. Lo que pongas como hijo (una palanca) viaja con ella,
  y su sombra también.
- **`Levers/pressure_plate.tscn`** (`SombraPressurePlate`): se mantiene pulsada mientras el cuerpo,
  una caja o una linterna estén encima. Llama a `set_mechanism_active` en sus `targets`.
- **Guías para linternas:**
  - `Environment/lantern_track.tscn`: vía con tope al fondo; la linterna solo avanza por ella.
  - `Environment/iron_railing.tscn` y `Gates/railing_gate.tscn`: barandilla, y su puerta que se
    hunde en el suelo.
  - `Environment/iron_bollard.tscn`: tope de recorrido.
- **Dos paredes:** cuando los cuadrados de luz de dos linternas se tocan (por ejemplo, en la
  esquina entre LEFT y BACK), la sombra pasa de uno a otro como si fueran uno solo. Cada cuadrado
  lógico se recorta a su propia pared, igual que la luz real.
- **`Props/star_fragment.tscn`** (`SombraStarFragment`): el fragmento final. Flota, gira y tiene
  luz propia. Al tocarlo el cuerpo, termina la demo. La malla está en
  `assets/models/star_fragment_mesh.tres` y se puede regenerar con `SombraStarFragment.build_mesh()`.
- **Solución de la sala 3:**
  1. Desliza la linterna del fondo a la izquierda hasta su tope.
  2. Empuja la linterna izquierda por su vía hasta el fondo.
  3. Lleva la caja alta contra la barandilla y la pequeña contra la alta.
  4. Súbete a la placa: la columna baja.
  5. Desde ahí, Q: la sombra sube por las cajas, cruza la esquina por la pila de cajas, salta a la
     columna y tira de la palanca.
- **Test:** `tests/chapter_playthrough.gd` juega el capítulo completo con teclas simuladas.

---

# Juego completo: secuencias, piezas nuevas y herramientas

## Flujo del juego

`scenes/sequences/title.tscn` (escena principal) → `s1_shadow_tutorial` → `s2_body_tutorial` → `s2c_discovery_cave` →
`s3_underground_hub` ⇄ `s4_installation_1` / `s5_installation_2` → (con los 2 fragmentos)
`s6_extraction_core` → `ending`. El autoload `GameState` (`scripts/game/game_state.gd`) guarda los
fragmentos, el punto de regreso al hub y las pistas aprendidas, y hace los fundidos.

| Secuencia | Controlador | Cómo se monta |
| --- | --- | --- |
| Tutorial de sombra (**2D**) | `scripts/runner2d/shadow_runner_2d.gd` | Pared plana en 2D: fondo, zonas de luz y siluetas de tinta. Piezas en `scenes/library/Runner2D/`. Ver *Tutorial de sombra en 2D* más abajo. La versión 3D anterior sigue en `s1_shadow_tutorial_3d.tscn` (no se usa en el juego) |
| Tutorial del cuerpo, instalaciones, jefe | `scripts/main.gd` | Salas `SombraRoom` de 20×20 en Z, como la demo |
| Mundo subterráneo | `scripts/hub/hub_world.gd` | Mundo abierto; puertas, escondites, monstruo y puntos de aparición |

La primera instalación instancia directamente `scenes/rooms/level_01..04.tscn` (la demo original).

## Tutorial de sombra en 2D (`scenes/sequences/s1_shadow_tutorial.tscn`)

Una pared plana, como en el primer capítulo de *Shady Part of Me*: la sombra solo existe en la luz
y las sombras de los objetos son plataformas. La jugabilidad (medidas, velocidad, salto, gravedad,
palancas, pinchos, persecución y agujero final) es idéntica a la versión 3D.

- **Unidades**: los nodos se colocan en píxeles; los tamaños (`size`, `reach`, `width`) van en
  metros, con 1 m = 80 px (`SombraWall2D.PPM`). El suelo está en y = 0; hacia arriba, y negativa.
- **Fondo**: `Background/Paper` es el color crema provisional. Pon tu dibujo dentro de
  `Background/PaintedArt` (un `Sprite2D`, o un `Parallax2D` para profundidad) y oculta `Paper`.
  La luz y la oscuridad se aplican encima de lo que pongas (shader `wall_light_2d.gdshader`).
- **Aspecto de la luz**: en el nodo raíz, grupo *Look*: `dark_color` (fuera de la luz),
  `light_tint` (dentro), `paper_grain` y `camera_zoom`.
- **Siluetas propias**: cualquier `SombraRunnerCaster2D` o `SombraRunnerHazard2D` acepta una
  `texture`; su canal alfa es la forma de la sombra. La colisión sigue siendo el rectángulo `size`.
- **Terreno**: nodos `Ground/Ground_A…F` (`SombraRunnerGround2D`, un `Polygon2D`). Selecciona uno
  y edita sus puntos en el visor (arrastrar; clic en una arista para añadir punto). El **borde
  superior** es el suelo pisable (línea verde en el editor): pendientes y escalones de hasta
  0,35 m se suben andando; lo más alto es una pared. Solo se pisa donde hay luz: no bajes el borde
  por debajo de la parte inferior de la zona de luz (y = 0) o será oscuridad. Los huecos entre
  polígonos son fosos. `walkable = false` = forma solo decorativa (rocas, escombros).
  Para añadir terreno, duplica uno o instancia `Runner2D/runner_ground_2d.tscn`.
- **Personaje**: `scenes/characters/protagonist_visual_2d.tscn` (`SombraCharacterVisual2D`) usa
  los mismos dibujos que el 3D (`protagonist_frames.tres`).

| Pieza (`scenes/library/Runner2D/`) | Script | Qué se configura |
| --- | --- | --- |
| `runner_ground_2d.tscn` | `SombraRunnerGround2D` | Forma del polígono (su borde superior es el suelo), `walkable` |
| `runner_light_2d.tscn` | `SombraRunnerLight2D` | `size`, `visual_bottom`, parpadeo. `has_floor` solo cuenta si la escena no tiene ningún nodo de terreno. El nodo marca el centro del borde inferior |
| `runner_crate_2d`, `runner_crate_tall_2d`, `runner_girder_2d`, `runner_shutter_2d`, `runner_stand_2d` | `SombraRunnerCaster2D` | `size`, `look` (CRATE/GIRDER/SHUTTER/STAND/PLAIN), `texture`, `solid`, `mechanism_offset`, `swing` |
| `runner_lever_2d.tscn` | `SombraRunnerLever2D` | `targets`, `reach`, `rest_angle` |
| `wall_spikes_2d.tscn` | `SombraRunnerHazard2D` | `size`, ciclo `active_time` / `inactive_time`, `texture` |
| `runner_marker_2d.tscn` | `SombraRunnerMarker2D` | `kind`: CHECKPOINT / CHASE_START / MESSAGE / EXIT |
| `extractor_silhouette_2d.tscn` | `SombraRunnerChaser2D` | Velocidades; `draw_builtin_shape = false` para usar tus propios nodos hijos como dibujo |
| `hint_note_2d.tscn` | `SombraHintTrigger2D` | Igual que las notas 3D (`radius` en metros) |

En el editor, las zonas de luz se ven con contorno naranja (rojo = foso), las siluetas sólidas
en azul, los pinchos en rojo y las notas como círculos amarillos.

## Pruebas rápidas (solo en builds de depuración)

- **F1**: menú de desarrollo. Permite empezar cualquier secuencia, con o sin fragmentos.
- **F5**: reinicia la secuencia actual.
- **R**: reinicia la sala (o vuelve al último punto de control).
- Línea de comandos: `Godot --path . -- --seq=hub` (cualquier id de `GameState.SEQUENCES`).

## Piezas nuevas de la biblioteca

| Escena | Script | Qué se configura |
| --- | --- | --- |
| `Enemy/extractor.tscn` | `SombraMonster` | `patrol_points` (Marker3D), `start_dormant` + `dormant_point`, visión (`vision_range`, `vision_angle`, `notice_time`), oído y alerta, velocidades, `bounds`, `sweep_degrees` (vigía quieto), `ranged_catch` (mata al ver), `always_hunt`, `ignore_hiding`, `grace_time` |
| `Enemy/extractor_silhouette.tscn` | `SombraRunnerChaser` | Perseguidor del tutorial de sombra: `speed`, `catch_up_speed`, `start_gap` |
| `Hiding/locker.tscn`, `boiler_hideout.tscn` | `SombraHideSpot` | `interaction_radius`, `exit_offset`, un hijo `Door` que se abre |
| `Hazards/steam_vent.tscn`, `wall_spikes.tscn`, `wall_crusher.tscn`, `wall_saw.tscn` | `SombraHazard` | `size` (caja roja en el editor), `affects_body` / `affects_shadow`, ciclo `active_time` / `inactive_time` / `cycle_offset`. Hijo `ActiveVisual` visible solo cuando está activo. Una placa o palanca lo desactiva |
| `Movable_Lanterns/blinking_lantern.tscn` y cualquier linterna | `SombraLantern` | **Luz intermitente**: `blink_on_time`, `blink_off_time`, `blink_offset`, `warning_time`. `mechanism_mode`: `LIGHT` / `STEADY` (una placa fija el ciclo) / `BLINK` |
| `Gates/*` | `SombraGate` | `required_inputs`: cuántas palancas o placas a la vez abren la puerta |
| `Runner/runner_lamp.tscn` | `SombraRunnerLight` | `size` (zona iluminada), `has_floor` (false = foso), parpadeo. El foco se apunta solo |
| `Runner/runner_crate*.tscn`, `runner_girder.tscn`, `runner_shutter.tscn` | `SombraRunnerCaster` | `size` de la silueta (rectángulo azul), `solid`, `mechanism_offset` (persiana), `swing` (oscilar) |
| `Runner/runner_lever.tscn` | `SombraRunnerLever` | `targets`, `reach` |
| `Runner/runner_marker.tscn` | `SombraRunnerMarker` | `kind`: CHECKPOINT / CHASE_START / MESSAGE / EXIT (agujero final) |
| `World/installation_entrance.tscn`, `core_gate.tscn` | `SombraSequenceDoor` | `target_sequence`, `return_spawn_id`, `required_fragments`, `guarded_fragment`, `auto_enter` |
| `World/spawn_point.tscn` | `SombraSpawnPoint` | `spawn_id`, `arrival_message`. El eje -Z indica hacia dónde mira el cuerpo |
| `World/star_socket.tscn`, `light_portal.tscn` | `SombraStarSocket` | Cerradura final. `requires_open` (puerta que debe abrirse antes) |
| `Props/star_fragment.tscn` | `SombraStarFragment` | `fragment_id` y `next_sequence` (o los fija la raíz con `main.gd`: `fragment_id`) |
| `Vehicles/*`, `Industrial/*` | — | Atrezo con colisión: camión, vagoneta, chabola habitada, chimenea, depósito, farola, roca, engranaje |
| `Industrial/wall_pipe_bank.tscn` | — | Tuberías que cubren la franja baja de una pared. Explica visualmente por qué ahí no se puede soltar la sombra |

## Reglas nuevas de las salas (`SombraRoom`, grupo *Shadow rules*)

- `shadow_allowed = false`: sala inundada de luz, Q no suelta la sombra (`no_shadow_message`).
- `release_on_left / back / right`: paredes donde se puede **soltar** la sombra. Si desactivas una,
  se puede seguir llegando a ella caminando desde otra pared por la esquina. Así se obliga una ruta
  (sala 3 de la demo: izquierda → fondo). Acompáñalo siempre de escenografía que lo explique.
- `next_sequence`: con `is_final_room`, al cruzar la pared del fondo se carga esa secuencia.
- La sombra **nunca** se suelta encima de la silueta de una caja: ese hueco cuenta como ocupado.
- Un monstruo pertenece a la sala que lo contiene en el árbol y solo actúa mientras esa sala está activa.

## Pistas dibujadas a mano

`Tutorial/hint_note.tscn` (`SombraHintTrigger`): colócala donde se presenta una mecánica.
- **Qué muestra:** `drawing` (textura), `caption` (texto), `radius`, `screen_position` y `tilt_degrees`.
- **Cuándo desaparece:** cuando el jugador ejecuta `learned_action`, que puede ser una acción del
  InputMap o los eventos `push`, `hide` y `lever`. Si está vacío, desaparece por tiempo. `hint_id`
  evita que reaparezca una vez aprendida.
- **Durante una persecución:** las pistas se ocultan.
- **Para usar tus dibujos:** los dibujos están en `art/hints/` (estilo final, sin papel); sustituye
  un PNG conservando el nombre, o arrastra otra textura a `drawing`. El diseño de la tarjeta está en
  `scenes/ui/hint_card.tscn`.

## Herramientas de autoría (no se ejecutan en el juego)

- `tools/build_library.gd` y `tools/build_levels.gd` generaron la primera versión de las piezas y
  secuencias. **No sobrescriben** escenas existentes, salvo con `-- --force`. Edita las escenas
  directamente en Godot.
- `tools/generate_hint_placeholders.gd` crea los bocetos placeholder de las pistas.
- `tools/generate_sombra_audio_extra.gd` crea los sonidos nuevos (monstruo, vapor, viento,
  persecución, portal...) sin tocar los originales. Cualquier WAV se reemplaza por otro con el mismo nombre.
- `tools/capture_screenshots.gd` guarda capturas de todas las secuencias en `artifacts/screenshots/`.

## Comprobaciones

```powershell
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/sequences_check.gd
```
Recorre las 6 secuencias: un bot juega el tutorial de sombra completo; el resto se comprueba sala a
sala (palancas alcanzables, luces intermitentes, ruido, escondites, capturas, fragmentos, jefe y portal).

---

# Refinamiento: cámara, sombras, humo, luces rojas y personajes 2.5D

**Orden del juego:** título → tutorial de sombra → tutorial del cuerpo (humo) → tutorial cuerpo + sombra
(`s2b_interaction_tutorial.tscn`) → mundo subterráneo → instalaciones → núcleo → final.

## Cámara (`SombraRoom` › Camera)

- **`camera_mode = FRONT`** (por defecto en las secuencias nuevas):
  - Cámara elevada y frontal a la pared del fondo. Sigue al cuerpo en horizontal y no rota.
  - Ajustes: `front_camera_height`, `front_camera_distance` y `front_camera_follow`.
  - Diseña los puzzles a lo largo de la pared del fondo. Las paredes laterales siguen funcionando.
- **`ORBIT`:** la cámara antigua, que gira 90° con las flechas. Solo la usa la demo de `scenes/main.tscn`.
- **Modo sombra:** la cámara siempre queda frontal a la pared activa.

## Sombras

- Todas usan `shaders/shadow_silhouette.gdshader`: la figura, las cajas, las palancas y el tutorial de sombra.
- Comparten el mismo color y solo aparecen donde hay luz, con borde suave. Nunca hay manchas negras en la oscuridad.
- **Viajar con la caja:** si la sombra está sobre la silueta de una caja y el cuerpo empuja esa caja, la sombra viaja con ella.
- **Tutorial de sombra:** la cámara no dibuja el mundo físico. Las plataformas, el suelo y los peligros son siluetas.
  `SombraRunnerLight.visual_bottom` decide hasta dónde se ve la masa de suelo bajo la línea del suelo.
- **Persecución:** al morir, se reinicia entera desde donde apareció el monstruo.

## Humo (`SombraHazard`; escenas `Hazards/smoke_vent.tscn` y `smoke_pipe.tscn`)

- **Ciclo:** `active_time`, `inactive_time`, `cycle_offset` y `warning_time`. Con `inactive_time = 0` el humo no para nunca.
- **Lectura:**
  - El testigo `StateLamp` se pone verde (seguro), ámbar (va a soplar) o rojo (sopla).
  - Una marca rayada en el suelo muestra la zona letal.
  - `WarningVisual` muestra bocanadas antes de que sople.
- **Control por mecanismos (`mechanism_mode`):**
  - `DISABLE`: una palanca o placa lo apaga.
  - `PAUSE`: cada tirón lo detiene `pause_time` segundos; el testigo parpadea antes de volver.
  - `ENABLE`: solo sopla cuando un mecanismo lo enciende.
- **`blockable_by_crates`:** una caja empujada encima lo tapona.

## Luces rojas de detección (`SombraRedLight`; `Hazards/red_searchlight.tscn`, `red_window_lights.tscn`)

- **Patrones (`pattern`):**
  - `SWEEP`: el círculo rojo barre de `sweep_from` a `sweep_to`.
  - `WINDOWS`: la luz salta entre los hijos `Window*`. Cada uno ilumina a lo largo de su eje -Z, así que basta con girarlo en el editor. La siguiente ventana parpadea antes de encenderse.
  - `FIXED`: foco fijo.
- **Detección:** `radius` y `exposure_time`. Dentro del círculo y con línea de visión, el medidor sube; al salir, baja.
- **Qué pasa al llenarse (`on_detect`):** `ALERT_MONSTER` (el monstruo viene a perseguirte) o `CATCH` (golpe inmediato).
- **Mecanismos:** como el humo (`DISABLE`, `PAUSE`, `ENABLE`).
- **Medidor:** la exposición alimenta el mismo ojo de sigilo de la pantalla.

## Monstruo

- El ojo es un sensor rojo y su foco tiene el ángulo y el alcance reales de su visión.
- Un abanico rojo en el suelo marca exactamente su zona de detección y se intensifica al llenarse el medidor.
- Barre con la cabeza (`scan_degrees`, `scan_period`).
- La detección es progresiva (`notice_time`) y hay un periodo de gracia al entrar en su sala (`grace_time`).
- `show_vision = false` lo deja como presencia decorativa.

## Personajes 2.5D (`scenes/characters/protagonist_visual.tscn`, `SombraCharacterVisual`)

- Ahora usa el GLB como placeholder.
- **Para los sprites:** asigna un `SpriteFrames` con animaciones `idle_down`, `walk_left`, `push_right`, etc. (estados idle/walk/push y direcciones down/up/left/right).
- El cuerpo, la sombra y el tutorial de sombra lo usan automáticamente; la sombra se dibuja como silueta. No hay que tocar la lógica.

## Pistas en el escenario

- `SombraHintTrigger.show_in_world = true` dibuja la nota en la escena, como un cartel en la pared, en lugar de una tarjeta en pantalla.
- Su posición y tamaño se ajustan con `world_offset` y `world_size`.

## Mundo subterráneo

- Las instalaciones se abren con agujeros de descenso (`World/descent_hole.tscn`), no con puertas.

---

# Iteración de niveles y dirección artística

- **Kit industrial de Blender:** `tools/blender/build_industrial_kit.py` genera `assets/models/industrial/*.glb`. Incluye base de palanca, tira de pinchos, prensa, armario eléctrico, estante de tuberías, pasarela, ventana de observación, caldera y cercha.
  - Envoltorios editables: `scenes/library/Industrial/kit_*.tscn`.
  - `SombraModelSkin` aplica los materiales PBR según el nombre del material de Blender (`rust`, `concrete`, `dark_metal`, `glass`, `glow_red`).
  - Para regenerar: `blender --background --python tools/blender/build_industrial_kit.py`.
- **Composición de salas** (constructor de niveles):
  - `dress_room()` añade las capas comunes: barandilla en primer plano con la entrada libre, postes, cerchas, lámparas colgantes con charco de luz, tuberías altas, suciedad y juntas.
  - `vignette()` coloca rincones con historia: taller, máquinas, caldera y almacén.
  - Todo son nodos normales: muévelos o bórralos en el editor.
- **Cámara FRONT cercana** (`front_camera_close`, por defecto): sigue al cuerpo y encuadra solo un trozo de sala, con la pared del fondo siempre detrás.
- **Tutorial de sombra:**
  - Cada zona iluminada es un proyector rectangular con la proporción exacta de su área (`SombraRunnerLight._rect_projector`). Los focos redondos eran la causa de los círculos.
  - Solo se encienden los proyectores cercanos a la cámara, porque el atlas de sombras admite pocos a la vez.
  - Toda la ruta está iluminada; los saltos son agujeros (zonas con `has_floor = false`).
  - Las palancas están sobre una máquina frente a la pared y su silueta se dibuja en el mundo de sombra.
- **Palancas bajas en las salas:** se apoyan en `Levers/machine_stand.tscn`, cuya silueta no es sólida.
- **Ventanas rojas:** son ventanas de observación de hormigón con barrotes. El ojo de la máquina brilla dentro cuando mira por esa ventana.
- **Jefe, fase 3** (`BossDirector`):
  - La galería está en calma hasta que el cuerpo cruza `p3_trigger_offset`; entonces la máquina irrumpe.
  - Si el cuerpo se esconde, el monstruo busca. Después se aleja durante `p3_resume_delay` antes de volver a cazar.
  - La salida es una cortina de humo que la sombra pausa con una palanca.
- **Monstruo del hub:** patrulla a 3 m/s, barre más amplio y más rápido al detenerse u oír algo, y oye los pasos del cuerpo cuando está cerca (`FOOTSTEP_NOISE` en `hub_world.gd`).

## Projection rules, levers and chase routes (iteration 5)

- **Light → body → wall.** The body releases its shadow only from inside a lantern's beam, between
  the lantern and the receiver wall. While the body is controlled, its shadow is already drawn on the
  wall (a preview, dimmed if the spot is taken). When placing a release spot, stand it in front of the
  lantern, toward the wall: the beam is narrow near the lantern and widens toward the wall.
- **Progressive reveal.** Lanterns ease their light in and out (`SombraLantern.LIGHT_FADE_TIME`).
  Crate and lever silhouettes fade in and out with the light; nothing pops.
- **Levers stand free.** Pillar levers stand at least 3 m from every receiver wall
  (`tests/sequences_check.gd` checks this). Short levers sit on `Levers/machine_stand.tscn`; tall ones
  sit on `Levers/lever_tower.tscn` (Blender model `lever_tower`, deck at 3 m, lever at y = 3.9).
  The lever must lie inside its lantern's beam. Known exception: the demo room-3 lever on its lift
  column.
- **Monster chase routes.** `SombraMonster.chase_route` takes Marker3D nodes in order. The monster
  runs straight at the body only through a clear corridor; otherwise it follows the route, so it never
  grinds against (or passes through) walls and machine rows. Boss phase 3 uses `ChaseRoute_0..8`.
- **Lighting recipe** (`dress_room`): cool blue ambient (`interior_environment.tres`), a cold
  ceiling-crack shaft (`shaft`) and a high side-window key (`window`). Both cast floor shadows and stay
  off the receiver walls. Warm hanging-lamp pools give the warm/cold contrast. Pass
  `{"shaft": Vector3.ZERO}` or `{"window": Vector3.ZERO}` to drop one, or give a position to move it.

---

# Iteración 6: tutoriales más cortos, la cueva de la estrella y el mundo en la niebla

## Flujo

`s1_shadow_tutorial` (sin cambios) → `s2_body_tutorial` → **`s2c_discovery_cave`** → `s3_underground_hub`.
El tutorial combinado (`s2b_interaction_tutorial.tscn`) sigue en el proyecto como referencia, pero
ninguna escena lleva a él: solo se abre desde el menú F1 («(Referencia) …»).

## Tutorial del cuerpo (`s2_body_tutorial.tscn`)

> Reconstruido en la iteración 9 (`tools/iteration9/build_tutorial_cuerpo.gd`, a partir de
> `references/Level Design/Level Design 2.pdf`). Se lee de izquierda a derecha. Ver
> `docs/LEVEL_DESIGN_REFERENCIAS.md`.

- **Raíz `BodyTutorial`:** `start_lying` (el muñeco empieza tirado) y `lying_time` (segundos en el
  suelo antes de levantarse).
- **`01_LaCaida`:**
  - El suelo es `Suelo`, un `CSGPolygon3D`: mueve sus puntos en el inspector para cambiar la forma
    de la franja. `Bordes/Rim_*` son los bordes invisibles del precipicio y `EdgeRock_*`, sus rocas.
  - Cada humo es `Humos/HumoX/HumoX_0`: la tubería de la biblioteca estirada a lo largo de su chorro
    (`scale.x`). Los cíclicos usan `active_time`, `inactive_time` y `cycle_offset`.
- **`02_ElLaberinto`:**
  - `Muros/Muro_NN`: cada muro es una `Collision` invisible, un núcleo y rocas encima. Muévelo o
    escálalo entero.
  - `Puzzle`: cajas `CajaA/C/E/G` (escala 0,6), placas `PlacaB/D/F` y humos `HumoH/I/J/K`.
- **`03_ElAlmacen`:**
  - `Ojos/Ojo_1..3` son `red_searchlight` con aspecto de cámara.
  - El hijo `Aim` (la cabeza) gira solo hacia el círculo rojo. `Mount` es la barra que la cuelga
    del techo.
  - Ajustes de cada ojo:
    - recorrido: `sweep_from` / `sweep_to`;
    - velocidad: `sweep_period`;
    - pausa: `sweep_hold`;
    - desfase: `sweep_offset` (nuevo).
  - Las taquillas siguen sirviendo para esconderse.

## La cueva (`s2c_discovery_cave.tscn`, la genera `tools/iteration6/build_discovery_cave.gd`)

- **Sala 1 «La sombra».** `FlickerLantern` parpadea (`blink_on_time`, `blink_off_time`,
  `warning_time`). Al cruzar su haz, la sombra del cuerpo aparece en la roca y le sigue. `ShadowLever`
  (solo la sombra la alcanza) abre `ExitDoor`.
- **Sala 2 «La Puerta de la Estrella».**
  - `StarGate` (`scenes/library/Cave/star_gate.tscn`, modelo en `tools/blender/build_cave_kit.py`):
    monumental y sellada. Tres rayos encendidos y dos huecos (los fragmentos).
  - `Plush_Hilo` y `Plush_Retal` (`scenes/library/Cave/plush_*.tscn`) a sus lados: solo presencia, sin
    animación ni diálogo. Las imágenes salen de la marioneta del protagonista
    (`tools/sprite2d/render_plush_siblings.ps1`, paletas `VARIANTS` en `protagonist_puppet.html`).
  - La salida es la grieta de la derecha, con la luz fría de fuera (`OutsideLight`).
- **Cámara.** Nuevo en `SombraRoom › Camera`: `front_camera_look_height` (a qué altura mira la cámara
  FRONT; la sala 2 lo usa para encuadrar la puerta).
- **Piezas.** Rocas en `scenes/library/Cave/` (`cave_rock_wall`, `cave_stalagmite`, `cave_boulders`).
  Material de roca: `materials/pbr/cave_stone.tres`.

## Mundo abierto (`s3_underground_hub.tscn`)

- **Niebla:** `materials/environment/crater_environment.tres` (`fog_density`, `fog_height_density`,
  `volumetric_fog_density`, `volumetric_fog_ambient_inject`) y los `FogVolume` de `GroundMist`.
- **Caminos:** los `Ground/Path_*` y los rieles rectos `Props/Rail_*` están ocultos, no borrados.
- **Pistas:** `RailwayRemains/ToFirstCrater` y `ToSecondCrater` son restos de la vía
  (`scenes/library/Wasteland/`: tramo, tramo roto, traviesas sueltas, tope y vagón volcado), con
  huecos entre ellos. Muévelos libremente; el tope marca el borde de cada cráter.
- **Rocas:** son las rocas facetadas de la cueva (`tools/iteration6/rockify.gd` cambió las cajas
  por ellas, con la misma colisión).
- **El monstruo (`Extractor`):**
  - Escala 3.4.
  - Pisadas: `step_sound = giant_stomp`, `servo_sound = giant_servo`; sonidos generados por
    `tools/iteration6/generate_giant_audio.gd`.
  - `stomp_shake` y `stomp_reach`: temblor de cámara según la distancia, solo al pisar.
  - Al acercarse, la cámara baja y mira un poco hacia arriba para que su silueta entre en el
    encuadre (`PRESENCE_FAR` / `PRESENCE_NEAR` en `hub_world.gd`).
  - Su paso, su zancada y lo que esquiva crecen con su escala (`SombraMonster`).
  - Su ruta (`PatrolRoute`) va por terreno abierto.

---

# Iteración 7: la cueva en el mundo, el Extractor como oscuridad y el clímax

## Flujo

`s2c_discovery_cave` → mundo abierto (apareces en la **boca de la cueva**, `Spawn_Cave`) → cráteres
→ con la estrella completa, de vuelta a la cueva → secuencia de la Puerta → `s6_extraction_core`
→ persecución final → portal → `ending`.

## Mundo abierto (`s3_underground_hub.tscn`)

- **Boca de la cueva:** `CaveMouth` (`scenes/library/Cave/cave_mouth.tscn`, bajo la torre del
  núcleo).
  - Su hijo `Entrance` (`SombraSequenceDoor`, entrada automática) lleva a `discovery` con
    `entry_point = from_hub`.
  - La antigua puerta gigante (`CoreGate`) ya no existe; la base de la torre es ahora roca.
- **Rieles:** `RailwayRemains/ToFirstCrater`, `ToSecondCrater` y `ToTheShacks` salen de la cueva
  y se separan hacia cada cráter.
- **Ruta del monstruo:** `PatrolRoute` tiene 18 puntos sinuosos (`Waypoint_00…17`).
- **Avisos de cercanía:** la sombra en los bordes de la pantalla (`DREAD_MAX` en `hub_world.gd`) y
  la niebla `DreadAura` del monstruo.

## Puntos de entrada

- **En el mundo abierto:** `SombraSequenceDoor.entry_point` coloca el cuerpo en el `Marker3D`
  `Entry_<id>` de la secuencia de destino.
- **En la cueva:** `Entry_from_hub` está junto a la grieta.

## Secuencia de la Puerta (`02_LaPuertaDeLaEstrella/StarGateSequence`, `SombraStarGateSequence`)

- **Cuándo se activa:** solo si llegas desde el mundo abierto con los dos fragmentos.
- **Qué se edita:**
  - Tiempos: `tremble_time`, `devour_time`, `open_time`, `run_time`.
  - Oscuridad: `darkness_peak` y `darkness_run`.
  - Sonidos.
  - Nodos de la escena:
    - `StandPoint`, donde se detiene.
    - `ExtractorLight` y `ExtractorWash`, la luz roja que llega por detrás.
    - `ExtractorShadow`, la sombra del monstruo; solo proyecta sombra.
    - `BeyondLight` y `BeyondGlow`, lo que hay tras la puerta.
- **La oscuridad:** es `shaders/devouring_darkness.gdshader`.
- **Si la oscuridad te alcanza:** vuelves a `StandPoint` y la puerta sigue abierta.
- **Recursos que usa `main.gd`:** `input_locked`, `autopilot_target` y `cinematic_shake`.

## El Extractor

- **`Shroud`** (`scenes/library/Enemy/soul_shroud.tscn`, dentro de `extractor.tscn`): es la misma
  entidad en todas partes.
  - Masas `Mass*` (`shaders/shroud_mass.gdshader`), el cuerpo oscuro.
  - Humo `DarkSmoke`, `Tendrils` y `GroundMist`.
  - `Souls`, luces de almas.
  - `DreadFog` y `DreadAura`, niebla volumétrica; el aura se espesa al acercarte.
  - Voces 3D de almas (`voices`).
  - El metal se oscurece (`shroud_skeleton.tres`) y el ojo rojo se refuerza (`eye_scale`,
    `eye_glow`).
- **`SombraMonster.scripted`:** marca a los monstruos que dirige un director o una cinemática; las
  salas no los activan ni los muestran.
- **Ya no oye empujar cajas:** se quitó la detección por ruido de objetos en `main.gd`.

## Tutorial 2D

- **El monstruo:** es `ExtractorSilhouette2D/Devourer`, una masa negra que devora la pared
  (`shaders/wall_devourer_2d.gdshader`: `edge_wobble`, `tendril_reach`, `ripple`). Al aparecer, la
  luz parpadea y la pantalla tiembla.
- **Límites de cámara:**
  - Izquierda: el encuadre inicial.
  - Derecha: el final del suelo dibujado, o `level_right_edge` si lo fijas.
  - La sombra se detiene en el borde de la pantalla y el temblor tampoco deja ver fuera.

## Nivel del jefe (`s6_extraction_core.tscn`)

Las salas 1 a 3 (`01_LaAntesala`, `02_LaSalaDeBombas`, `03_LaGaleria`) las genera
`tools/iteration9/build_jefe.gd`. Su diseño está en `docs/LEVEL_DESIGN_REFERENCIAS.md`.

- **Un solo gigante:** `Rooms/04_TheCore/Extractor_Core`. No añadas otro: el director lo lleva a la
  galería para su aparición y lo devuelve al núcleo.
- **Salas 1 y 2:** el gigante no está.
  - Peligro: sus ojos (`Ojos/Ojo_*`, cámaras con `Aim` y `Mount`, como en el tutorial del cuerpo) y
    sus ventanas rojas (`VentanasRojas`). Todos atrapan (`CATCH`).
  - Presencia: `Presence` (`SombraPresence`) con pasos tras el muro, su sombra cruzando la luz
    (`ShadowCaster`), niebla `DarkFog` y el destello `Glint`.
- **Sala 3:** su única gran aparición (`BossDirector`).
  - Dónde surge: `p3_rise_point`, el Marker3D `Aparicion` en el pozo. `p3_rise_depth` es cuánto sube.
  - Su mirada: `p3_gaze`, la luz roja `Mirada`. Está inactiva y solo se enciende mientras mira.
  - Tiempos y cámara: `p3_show_time`, `p3_camera_look`, `p3_trigger_offset`.
  - Atrapa a quien no esté detrás de algo sólido (`Cobertura/Maquina_*`) o en una taquilla. Si mueres
    durante la aparición, la sala se reinicia y vuelve a ocurrir.
- **Sala 4:** colocar la estrella abre `ExitDoor` y el portal, y despierta al gigante.
- **Sala 5 (`05_ElPortal`):**
  - `EscapePortal` (`scenes/library/World/escape_portal.tscn`): anillo, runas, obeliscos, vórtice
    `portal_vortex.gdshader` y la luz.
  - `Souls/Soul_0…7`: placeholders (`scenes/library/Characters/soul_npc.tscn`; cambia su `Figure` o
    el nodo entero).
- **Persecución (`FinalChase`, `SombraFinalChase`):**
  - Recorrido: los puntos `Route_*` del editor.
  - `BurstIn`: por donde irrumpe en la sala 5.
  - `Restart_Core`: dónde espera tras una muerte.
  - Ritmo: `catch_up_speed`, `pursue_speed`, `close_speed` y `catch_distance`. Quien corre sin
    pararse escapa.
  - `keep_open` y `keep_off`: lo que debe seguir abierto o apagado tras morir.

## Audio

Ver `docs/AUDIO.md`.

- **Música adaptativa:** autoload `Music` (`scenes/audio/music_director.tscn`).
- **Buses:** `default_bus_layout.tres`.

## Iteración 8 — reglas de sombra que afectan al diseño de salas

- **La luz solo existe sobre pared real.** El cuadrado de un farol se recorta contra las mallas
  receptoras de la sala: las que llevan `metadata/receiver_wall` y cuya cara está en el plano de
  la pared (LEFT x = -10, RIGHT x = 10, BACK z = fondo de la sala). Por ejemplo, `LeftReceiver`,
  `BackReceiver_0` o `BackLintel`. Una puerta, un hueco o la zona por encima del muro no reciben
  luz. Por eso ahí no hay sombra, ni del jugador ni de las cajas, ni silueta de palanca. Si un
  puzle necesita sombra en un tramo, ese tramo tiene que ser pared receptora. Las salas sin
  paredes etiquetadas conservan el comportamiento anterior (la pared entera).
- **Las cajas empujan la sombra; no la suben encima.** Si la silueta de una caja llega a la
  sombra, la empuja de lado mientras haya luz y hueco libre. Si no queda sitio (borde de la luz u
  otra silueta), la sombra vuelve al cuerpo. Una sombra que ya está de pie sobre la silueta viaja
  con la caja.
- **La orientación de la sombra la decide el cuerpo al soltarla.** Mirando a la pared, la sombra
  sale de frente. De espaldas a la pared, sale de espaldas. De lado, sale de perfil. Después solo
  A y D la cambian; W, S y el salto no.
- **En las esquinas,** la silueta se dobla entre las dos paredes (una copia, `CornerFold`) y la
  cámara de sombra gira de forma gradual a lo largo de 3 m (`CORNER_CAMERA_BLEND` en `main.gd`).
- **Tutorial 2D:** el aterrizaje es continuo sobre las pendientes del suelo dibujado, y un punto
  de reaparición por debajo del suelo aparece sobre la superficie.
- **Pruebas:** `tests/shadow_fixes_check.gd`
  (`-- --only=jumps|lights|walls|crates|facing`).

## Iteración 9 — organización y piezas nuevas

- **Una sola linterna base: `scenes/library/Lanterns/lantern.tscn`.** Modelo, luz y script
  (`SombraLantern`) viven solo aquí. Las tres linternas de la biblioteca heredan de ella y solo
  cambian su configuración en el Inspector:
  - `Static_Lanterns/static_lantern.tscn`: fija y se enciende con E.
  - `Movable_Lanterns/movable_lantern.tscn`: empujable y gira con E.
  - `Movable_Lanterns/blinking_lantern.tscn`: parpadea sola.

  Para cambiar el aspecto de todas, edita la base. Para una linterna distinta, instancia la base
  y ajusta `facing`, `lit`, `interaction`, `pushable`, `light_size` y los tiempos de parpadeo.
- **`SombraSeeThrough`** (`scripts/library/sombra_see_through.gd`): ponlo en el nodo que agrupa
  las mallas de un objeto cercano a la cámara. Se vuelve semitransparente mientras tapa al
  cuerpo. No cambia sus colisiones ni su sombra.
- **Piedras y objetos fijos que proyectan sombra:** un `StaticBody3D` con
  `sombra_movable_box.gd` (`pushable` desactivado) y su `CollisionShape3D` de caja. La silueta en
  la pared es esa caja (1:1). Para un contorno escalonado, usa varias cajas (ver `PiedraD`). El
  aspecto (rocas) va debajo, sin colisión propia.
- **Paredes irregulares:** el borde superior puede ser roto (piezas de distinta altura), pero la
  junta entre dos piezas debe quedar **fuera** del área iluminada. Dentro de la luz se notaría
  una costura.
- **Humo fijo:** el humo de la biblioteca es cíclico (2 s encendido y 2,5 s apagado) y una caja
  lo tapa. Para un humo fijo, pon `active_time` e `inactive_time` a 0 y desactiva
  `blockable_by_crates`.
- **«Antes de la puerta»** es la primera sala de la cueva (`s2c_discovery_cave.tscn`, sala
  `01_AntesDeLaPuerta`). Su interpretación está en `docs/LEVEL_DESIGN_REFERENCIAS.md` y su
  prueba en `tests/level_design_check.gd`.
- **Pinchos del mundo de la sombra:** un `SombraHazard` con `affects_shadow` activado,
  `affects_body` desactivado y `shadow_teeth` (número de púas) mayor que 0, pegado a una pared
  receptora. Se dibuja en esa pared como una fila de púas, solo donde hay luz.
- **Salida por un lateral:** en la sala, grupo *Exit*: `exit_side` = LEFT o RIGHT (una abertura
  en esa pared) y `exit_to` = un Marker3D donde reaparece el cuerpo (por ejemplo, en la sala
  siguiente). Sin `exit_to`, cruzarla termina la secuencia.
- **Humo horizontal:** `Hazards/smoke_pipe.tscn` girado para que su chorro cruce la sala.
- **Archivo:** el contenido obsoleto está en `archive/` (ver su `README.md`).

### Piezas nuevas (Instalación 1)

- **`SombraSwingPlatform`** (`scripts/library/sombra_swing_platform.gd`): una plataforma colgante
  que va y viene mientras su mecanismo está activo. Por ejemplo, mientras alguien pisa una placa.
  Al soltar la placa vuelve a su sitio. Se configura con `travel` (dónde está el otro extremo) y
  `trip_time` (segundos por trayecto). Su silueta es una plataforma, y la sombra que está encima
  viaja con ella.
- **`SombraLightInverter`** (`scripts/library/sombra_light_inverter.gd`): linternas que se turnan.
  Mientras `source` está encendida, las de `targets` están apagadas, y al revés.
- **Proyectar en una sola pared:**
  - `projected_wall` en una palanca de pilar.
  - `cast_on_wall` en una caja o en cualquier objeto que proyecte sombra.

  Úsalos cuando dos luces alcanzan el objeto pero su sombra debe caer en una sola pared.
- **Salida por el fondo hacia un marcador:** `exit_side = BACK` con `exit_to`. El cuerpo aparece
  en el marcador en lugar de seguir caminando hacia la sala siguiente.
- **`SombraSeeThrough`** con `affect_parent` activado: se pone como hijo de una caja u otro
  objeto y lo vuelve semitransparente cuando tapa al cuerpo.
- **Gotcha del editor por código:** un valor igual al valor por defecto del script (`lit =
  false`, `active_time = 0`) no se guarda encima de una escena instanciada que tiene otro valor.
  Las herramientas de la iteración 9 lo escriben a mano. En el editor no hace falta: se guarda al
  cambiarlo en el Inspector.
- **Puertas congruentes:** la entrada de una sala está enfrente de la salida de la anterior. Si
  sales por el fondo, entras por delante; si sales por la derecha, entras por la izquierda. Las
  puertas no tienen que ser iguales, pero sí del mismo estilo que el nivel:
  - Cueva: galerías de mina.
  - Instalación: como la puerta de la sala 1. Marco de madera oscura, pasillo de yeso azul y luz
    fría al fondo (estilo `plaster`). Hay 4 variantes: desnuda, con una puerta enrejada
    entreabierta, con cajas de cartón, y con bombilla muerta y tabla caída.

  Se generan con `_side_opening(sala, lado, rango_z, altura, piedra, grupo, estilo, variante)` en
  `tools/iteration9/build_antes_de_la_puerta.gd`. Cada abertura es un nodo con su `Entry`
  (Marker3D) dentro: apunta el `exit_to` de la sala anterior a ese marcador.
- **Salas 1 y 4 de la Instalación 1** (`01_LaReja`, copia de `level_01`, y `04_The_Fragment`) ya no
  son instancias: son locales a `s4_installation_1.tscn`. Edítalas en esa escena.
- **Ambiente de la instalación** (`_dress` en `build_instalacion_1.gd`): yeso azul, postes de madera
  y luz fría que entra por la puerta de salida (`DoorwayLight`). Ver `docs/LEVEL_DESIGN_REFERENCIAS.md`.

### Piezas nuevas (Instalación 2 y jefe)

- **`SombraPowerLine`** (`scripts/library/sombra_power_line.gd`): una lámpara y unos humos en la
  misma corriente. Al empezar la escena, los humos copian el ritmo de parpadeo de `lamp`:
  - `WHILE_LIT`: soplan mientras la lámpara brilla.
  - `WHILE_DARK`: soplan mientras está apagada (la corriente invertida de la sala 3).

  Para cambiar el ritmo, cambia solo los tiempos de la lámpara (`blink_on_time`, `blink_off_time`,
  `blink_offset`); los humos lo siguen. Los humos conservan su aviso ámbar antes de soplar. El cable
  del suelo (`CableCorriente`) es solo decoración para que se lea la conexión.
- **Suelos rotos de hormigón:**
  - `Suelo` es un `CSGPolygon3D`: edita sus puntos en el Inspector.
  - En la sala 3 de la Instalación 2, `Suelo` es un `CSGCombiner3D` con `Losa` menos `Hueco`. El
    `Hueco` lleva material de hormigón porque las caras del corte toman el material de la forma
    que resta.
  - `Bordes/Rim_*` son los bordes invisibles que impiden caer. Si mueves un borde del suelo,
    mueve también su `Rim`.
  - `Abajo` es lo que se ve al fondo de la caída.
- **Linternas y palancas proyectadas:** la palanca solo proyecta su silueta si queda dentro del
  cono de luz de la linterna, entre la linterna y la pared. Si la linterna está muy cerca de la
  pared, el cono es estrecho y una palanca algo apartada queda fuera. Aleja la linterna o acerca la
  palanca al centro de su cuadrado.
- **Para soltar la sombra, el cuerpo tiene que estar dentro del haz de la linterna**, entre ella y
  la pared. Coloca los puntos de suelta pensando en ese cono, no solo en el cuadrado de la pared.
- **Una tabla en una esquina** proyecta en las dos paredes y hace un saliente que dobla la
  esquina (`TablaEsquina`, sala 3 de la Instalación 2). Desde la iteración 9, la sombra que va
  montada en ella ya no salta a la silueta gemela de la otra pared al reconstruirse las sombras.
