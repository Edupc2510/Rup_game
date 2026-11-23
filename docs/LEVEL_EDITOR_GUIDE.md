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
