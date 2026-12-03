# Iteración final: dirección artística, assets, audio, gameplay y presentación

Resumen de lo que cambió, dónde está y cómo editarlo. Fecha: 02/12/2026.
Punto de respaldo anterior a esta iteración: etiqueta git `respaldo-antes-iteracion-final`.

## 1. Dirección artística (referencia `references/ambience.jfif`)

La regla visual es **mundo frío, luz cálida**:
- **Ambiente:** azul-gris y violeta, niebla fría y sombras profundas.
- **Linternas:** islas ámbar, con un charco cálido sobre el suelo y sobre el muñeco.

| Cambio | Dónde | Cómo editarlo |
| --- | --- | --- |
| Charco de luz cálida de cada linterna (OmniLight sin sombras, 3,4 m) | `scripts/library/sombra_lantern.gd` (`pool_energy`, `pool_range`, `pool_color`) | Inspector de cada linterna. Un nodo hijo `WarmPool` propio sustituye al automático |
| Mundo abierto: cielo de caverna, nunca negro | `shaders/cavern_sky.gdshader`, `materials/environment/crater_environment.tres` | Colores en el material del cielo |
| Mundo abierto: niebla menos densa, para que el fondo se lea en planos | `crater_environment.tres` (niebla 0,0125; volumétrica 0,018) | — |
| Mundo abierto: anillo de formaciones gigantes, rocas colgantes y bancos de niebla | Nodo `DistantBackdrop` de `s3_underground_hub.tscn` | Mover, escalar o borrar en el editor |
| Paleta propia de la Instalación 2: hormigón manchado, suelo agrietado con malla oxidada y metal oxidado | Referencias de material de `s5_installation_2.tscn` | — |
| Paleta propia del jefe: chapa remachada, suelo de chapa y óxido descascarillado | Referencias de material de `s6_extraction_core.tscn` | — |
| Cajas fijas de chapa de acero y cajas movibles de madera | `sombra_movable_box.gd` (`fixed_material`) | Inspector |
| Dibujos colgantes del tutorial 2D en las paredes, visibles solo con la luz encendida | `SombraWallInk` (`scripts/library/sombra_wall_ink.gd`); nodos `WallInk_*` en cada sala; dibujos en `art/wall_details/` | Dibujo, ancho y opacidad en el Inspector |
| Salida de la cueva convertida en boca de cueva: jambas y dintel de roca, derrumbe y profundidad fría detrás | Nodo `CaveExit` en la sala 2 de `s2c_discovery_cave.tscn` | — |
| Pies de la sombra apoyados en el suelo, sin franja clara | `shaders/shadow_silhouette.gdshader` | — |

**Pies de la sombra.** La franja clara bajo los pies salía de que el shader suavizaba también el borde inferior de cada zona de luz, que es la arista pared-suelo. Ahora ese borde es nítido en todos los niveles 3D y también afecta a cajas y palancas. Los laterales y el superior siguen suaves.

## 2. Assets (documento `references/Assets/Links_.docx`)

| Enlace | Resultado |
| --- | --- |
| ambientCG: Concrete042C, Concrete031, Road012B, Road014C, MetalPlates013, MetalPlates002, Metal009, Metal020, Metal005, Rope002 | Descargados en 2K y convertidos en materiales de `materials/pbr/` (CC0). Créditos en `assets/third_party/ambientcg/CREDITS.md` |
| Poly Haven: rusty_metal_04, rusty_metal_05 | Descargados; son `rusty_steel` y `flaking_rust` (CC0) |
| Poly Haven: old_stone_wall | Ya estaba en el proyecto |
| Poly Haven: utility_box_02, trashbag | Descargados; escenas `Props/utility_box` y `Props/trash_bag` (CC0) |
| Sketchfab: rocas, piedras, botón, palanca, interruptor | **No integrados.** Sketchfab exige iniciar sesión para descargar, aunque son CC-BY o Free Standard. Las rocas se sustituyeron por equivalentes CC0 de Poly Haven |
| Free3D: dos cajas | **No integradas.** La web devuelve 403 a descargas automáticas y su licencia exige cuenta |
| itch.io: pack de 50 linternas | **No integrado.** La ficha no declara ninguna licencia, son modelos generados con IA y el pack pesa 1,8 GB |
| itch.io: Brackeys VFX Bundle | Integrado: selección de texturas de humo, chispas y destellos en `assets/third_party/brackeys_vfx/` (CC0; licencia incluida) |

Alternativas CC0 de Poly Haven, en `scenes/library/`:
- **Rocas** (`Rocks/`): rock_face_01 y rock_face_02 como `giant_rock_a` y `giant_rock_b`; rock_07 como `rubble_stone`.
- **Objetos y puertas** (`Props/` y `Gates/`): Lantern_01, vintage_oil_lamp, wooden_crate_02, Barrel_01, industrial_wall_lamp, modular_electric_cables y rollershutter_door.

Las palancas y la placa de presión siguen siendo los modelos propios del kit (`assets/models/industrial`).

Tipografía: IM FELL English (SIL OFL 1.1), en `assets/fonts/`. Es el tema global `assets/ui/sombra_theme.tres`.

## 3. Audio

Copias en `assets/audio/soundtrack/`; los originales siguen en `references/Assets/Audio`. Todo se mezcla por capas en `scenes/audio/music_director.tscn`, con los buses Music > Layers y SFX.

| Archivo | Dónde suena |
| --- | --- |
| `fondo_mundoAbierto` | Base del mundo abierto, con fundido cruzado con la base de exploración de las demás secuencias |
| `sala_1` … `sala_4` | Ambiente de la sala N de cada instalación y del núcleo. La sala 5, el portal, queda en silencio de ambiente |
| `puerta` | Ambiente de la sala de la Puerta de la Estrella. Es una textura de 30 s, no un golpe |
| `Sonido_Metal` | Recortado a `monster_metal_step.wav` (el golpe único que empieza a los 2,17 s); es cada pisada del gigante |
| `latidos_corazon` | Capa Heartbeat: solo con el gigante a menos de unos 26 m (o su oscuridad), plena a 7 m y en las persecuciones |
| `gritos_almas` | Capa Souls: muy baja y solo con el gigante muy cerca |
| `alerta_enemigo` | Capa Alert: mientras algo ha detectado al cuerpo. Es una textura de 42 s, así que funciona como capa y no como golpe |
| `persecucion` | Capa Chase: cualquier persecución (mancha 2D, cacería del mundo abierto, huida final) |
| `menu_1` | Menú principal |
| `creditos` | Final y créditos |

**Pisadas sincronizadas.** Antes sonaban cada `step_stride` metros, sin relación con la animación. Ahora suenan en cada apoyo del ciclo de piernas, que es el punto más bajo del balanceo del cuerpo, junto con el temblor de cámara.

Ninguna capa se reinicia: si deja de sonar se pausa y se mezcla de nuevo con fundido.

Además:
- `assets/audio/water_drip.wav`: la gota del despertar, sintetizada con `tools/iteration_final/generate_drip.gd`.
- Los sonidos `interfaz1` y `interfaz2` de la carpeta antigua se usan al pasar por los botones del menú y al pulsarlos.

## 4. Cinemáticas y transiciones

- **Despertar del tutorial 2D** (`shadow_runner_2d.gd`, grupo *Awakening*):
  1. La sombra está sentada y respirando.
  2. Se forma una gota bajo la tubería de arriba (`drip_origin`), cae y suena al impactar, con salpicadura.
  3. La figura da un respingo, mira hacia el sonido, sacude la cabeza y se incorpora con un pequeño rebote.
  4. La cámara empieza más cerca y vuelve al encuadre de juego. Solo entonces hay control y aparece «You woke up… Do you remember anything?».
- **Caída final** (grupo *Fall*):
  1. La cámara acompaña la caída; la figura gira y se aleja en profundidad; suben estelas.
  2. La oscuridad (`shaders/fall_darkness.gdshader`) cierra el encuadre.
  3. Las frases del agujero salen una a una, con «RUP» la última.
  4. Justo después, negro total y el logo de `art/Title` (`scenes/ui/title_card.tscn`), y luego el tutorial del cuerpo.
- **Presentación del gigante** (`hub_world.gd::_present_monster`):
  - Solo la primera vez que se sale de la cueva; queda guardada como bandera de partida.
  - Dura 7 s: plano bajo por encima del hombro, el gigante patrullando a unos 20 m, gruñido y latido, y vuelta suave a la cámara normal.
  - Se edita con el marcador `MonsterIntro` y `intro_duration`.
- **Viñeta negra y roja:** se quitó del mundo abierto y de la persecución final. Solo queda en la entrada a la puerta monumental (`star_gate_sequence.gd`). El peligro se cuenta con niebla y luz rojizas, temblor y sonido.

## 5. Gameplay

| Cambio | Detalle | Dónde |
| --- | --- | --- |
| Cámara del mundo abierto con ratón | El movimiento horizontal gira la cámara con suavizado. W/A/S/D caminan respecto a la cámara y A/D ya no giran nada. Esc suelta el ratón y un clic lo recaptura. Las flechas siguen girando para quien no tenga ratón | `hub_world.gd` |
| Cajas y sombras (cierre reportado) | No se pudo reproducir: 5 escenarios en `tests/crate_shadow_check.gd`, con y sin GPU, sin cierre. Se endureció el código (ver tabla siguiente) | `main.gd` |
| Puertas | `SombraGate.motion`. SWING: las puertas enrejadas, macizas y barandillas giran sobre su bisagra, siempre hacia el lado contrario al jugador. PORTCULLIS: el rastrillo de la Instalación 1 sube a tirones de cadena. LIFT: el comportamiento antiguo | `sombra_gate.gd` |
| Puerta secundaria de la sala de la Estrella | Adelantada 2 m: paredes, dintel, túnel y marcador | Constructor `build_cave_npcs_final.gd` |
| Ventanas rojas | La mancha de la siguiente ventana parpadea en el suelo, en el sitio exacto, durante `warning_time` (1,3 s; 1,4 s en la sala de bombas) y la ventana parpadea. Al encenderse hay `arm_time` (0,35 s) antes de que cuente | `sombra_red_light.gd` |
| Persecución final en la sala anterior al portal | Ver detalle debajo | `final_chase.gd`, `build_boss_final.gd` |
| Más dificultad (antes pinchos, ahora humo) | Ver detalle debajo | `scenes/library/Hazards/smoke_vent.tscn` |

**Endurecimiento contra el cierre con cajas y sombras:**
- el cuerpo nunca empuja la caja sobre la que está ni empuja en el aire;
- las mallas de proyección se liberan de forma diferida;
- una posición de sombra no válida devuelve la sombra al cuerpo.

**Persecución final:**
- Al colocar la estrella se abren 5 hileras de respiraderos de humo (`ChaseGas`) y la sala del núcleo se convierte en un zigzag de unos 23 m.
- El gigante sigue la misma ruta que el jugador, así que nunca corta camino.
- Al entrar en la sala del portal, la puerta se cierra tras el cuerpo, el gigante se queda y se hunde, y el portal pasa a ser un lugar de llegada.
- Las luces rojas que laten se trasladaron a la sala del núcleo.

**Humo en lugar de pinchos (iteración final 2):**
- En el mundo físico ya no hay pinchos: la pieza `floor_spikes` se eliminó y sus usos pasaron a `smoke_vent` (el humo es el único peligro del cuerpo). Los pinchos de sombra siguen igual.
- Usos:
  - el laberinto de la persecución (`Rooms/04_TheCore/ChaseGas`);
  - la salida de la Instalación 2, sala 1 (`GasSalida_0` y `GasSalida_1`, constructor `build_inst2_exit_gas.gd`).

## 6. Menú, guardado, idioma

- **Menú** (`scenes/sequences/title.tscn`, `scripts/ui/main_menu.gd`):
  - fondo animado de caverna fría con una linterna cálida y el logo PNG;
  - botones Play, Continue, Options y Quit, con navegación por teclado y ratón;
  - Options: solo Resolution e Language.
- **Guardado** (`GameState`, `user://savegame.cfg`):
  - Punto de guardado al empezar cada secuencia jugable: secuencia, fragmentos, pistas aprendidas, banderas y punto de vuelta al hub.
  - Continue lo carga; está desactivado y explica por qué si no hay partida.
  - Play pide confirmación si hay partida guardada, que solo se reemplaza cuando la nueva llega a su primer punto de guardado.
- **Ajustes** (autoload `Settings`, `user://settings.cfg`):
  - el idioma (inglés por defecto) y la resolución se conservan entre sesiones;
  - solo se ofrecen las resoluciones que caben en la pantalla, más pantalla completa.

## 7. Idioma

- Todo el texto del juego está en inglés en escenas y scripts. El español sale del sistema de traducción de Godot: `locale/strings.csv` (columnas keys, en, es) genera `strings.en.translation` y `strings.es.translation`.
- **Para añadir otro idioma:** añadir una columna al CSV y su código en `Settings.LANGUAGES`.
- **Textos con varias frases:**
  - `A|B` muestra frases encadenadas;
  - `A||B||C` elige una variante al azar (muertes, reinicios).
  - Lo resuelve `scripts/game/sombra_text.gd`.
- La fuente es `docs/Guion_textos_y_dialogos.docx` con las ediciones del usuario. El español del CSV es su versión; el inglés es una traducción manual.
- `tools/iteration_final/texts_apply.js` queda solo como registro. No hay que volver a ejecutarlo: el CSV es ahora la fuente.

**Correcciones mínimas al guion, a revisar:**
- «TÍ» pasa a «TI», «Le puerta» a «La puerta», «deja vú» a «déjà vu» y «sólo» a «solo».
- Los humos de la sala 3 de la Instalación 2 tenían un texto que decía lo contrario de lo que hacen. Ahora dice «Estos conductos soplan a oscuras. Cruza mientras la lámpara esté encendida».
- Los avisos de los agujeros del mundo abierto quedan vacíos, como pide el guion («Debe haber un hint»).

## 8. NPC provisionales

Escena base: `scenes/npcs/npc_placeholder.tscn` (silueta de capa, orejas largas y ojos tenues; el nombre solo se ve en el editor). Cada NPC es una escena heredada en `scenes/npcs/`.

| NPC | Escena | Dónde |
| --- | --- | --- |
| 1 · La que espera en la vía | `npc_01_rail_waiter` | Mundo abierto, sentada junto a la vía a la salida de la cueva (2,8, 0, -20,2) |
| 2 · El guardián de la puerta | `npc_02_gate_keeper` | Cueva, sala 2, a la izquierda de la escalinata de la Puerta de la Estrella |
| 3 · La que escucha la piedra | `npc_03_stone_listener` | Cueva, sala 2, a la derecha de la escalinata |
| 4 · El electricista | `npc_04_electrician` | Instalación 2, sala 1, junto a la entrada |
| 5 · Lo que queda de alguien | `npc_05_what_remains` | Jefe, sala 1, en un rincón junto a la entrada |
| 6 · El de la tubería (easter egg) | `npc_06_pipe_easter_egg` | Mundo abierto, sentado junto a la alcantarilla nueva (`SewerOutlet`, al este de las chabolas) |

Las posiciones 1 y 3 a 6 salen de la propuesta del guion; la 2 y la 3 cumplen «dos en la puerta». Todas son provisionales y editables.

## 9. Pruebas

Pruebas nuevas:
- `tests/menu_save_check.gd`: menú, guardado, Continue, idioma y resoluciones.
- `tests/crate_shadow_check.gd`: cajas y sombras.

Pruebas actualizadas a las reglas nuevas: `jefe_check`, `instalacion_2_check`, `sequences_check`, `smoke_check` y `shadow_fixes_check`.

Herramienta de capturas: `tools/shot.gd`. Admite ráfagas (`--burst`), recortes, encender linternas, colocar la sombra, abrir puertas y lanzar la caída.

## 10. Menú, versión 2 (03/12/2026)

El fondo del menú se compone con los dibujos «Detalles» del tutorial 2D, partidos en techo y suelo (`art/menu/ceiling_N.png` y `ground_N.png`, generados con `tools/iteration_final/split_details_for_menu.gd`) y recoloreados por shader (`shaders/menu_layer.gdshader`).

Capas, en el nodo `Layers` de `title.tscn`, de atrás hacia delante:
1. `CeilingFar` (techo 4, espejado, neblinoso).
2. `GroundFar` (suelo 2, espejado).
3. `CeilingNear` (techo 0, casi negro).
4. `GroundMid` (suelo 3).
5. `GroundNear` (suelo 0, negro, con el borde calentado por la linterna).
6. `LanternGlow`: la linterna (`shaders/menu_glow.gdshader`).

Cada capa tiene `metadata/depth` para el paralaje con el ratón (`parallax_pixels` en el script del menú).

**Para cambiar un dibujo:** cambiar la textura de la capa. **Para cambiar colores:** ajustar `color_top`, `color_bottom`, `fog_amount` y `glow_strength` en su material.

El fondo procedural ya solo pinta cielo, niebla y polvo (`procedural_shapes = 0`).

**Versión anterior guardada:** `scenes/ui/menu_versions/menu_v1_procedural.tscn`, con su propio shader `shaders/menu_backdrop_v1.gdshader`. Para volver a ella, sustituir el contenido de `scenes/sequences/title.tscn` por esa escena, conservando la primera línea con el `uid` de title.

## 11. Iteración final 2: producción, UI, audio, personajes y pulido (03/12/2026)

### Textos
- Todos los subtítulos van abajo, en blanco humo, con IM FELL (`SombraText.style_subtitle`), también en el modo sombra y en el tutorial 2D. Los avisos de tecla ya no se muestran.
- Textos EN/ES tomados del guion final `docs/Guion_textos_y_dialogos.docx`, en `locale/strings.csv`. Con coma, las líneas salen en secuencia; sin coma, son variantes al azar.
- Las tarjetas de pista van a media altura a la derecha, para no tapar nunca los subtítulos.

### Audio (copias de `references/Assets/Audios_nuevos` en `assets/audio/music`, `ambience`, `sfx` y `enemy`)

| Contexto | Música | Ambiente |
| --- | --- | --- |
| Menú | `menu` | |
| Tutorial de sombra (2D) | `dead_factory` | `factory_exterior_1` |
| Tutorial del cuerpo | `cave` | `cave_1-3` |
| Cueva de la Estrella | `cave` (sala 2: `star_gate_hall`) | `cave_4`. Al abrir la Puerta suena `star_gate_opening` |
| Mundo abierto | `crater` | `rails_fog_1` |
| Instalaciones 1 y 2 | `installations` | `boiler_room_*`, `factory_machinery`, `factory_exterior_4` |
| Jefe | | `core_1-3`. Sala 4: susurros y gritos de almas espaciales |
| Sigilo / persecución | `stealth`, `stealth_heavy`, `chase` | |
| Créditos | `credits` | |

- **Enemigo:**
  - pasos `extractor_step_1-4`, recortados al golpe;
  - respiración `extractor_breath_*`;
  - detección `spotted_1/2`;
  - susurros `soul_whisper_*`.
- **Luces rojas:** motor `red_light_motor_1-3` (uno al azar por luz).
- **Humo:** `smoke_vent_loop`.
- **Otros efectos:** puertas `metal_hinge`, portales `portal_open_1-4`, cajas `crate_drag_1`, paredes `wall_groan_1/2`.
- **Latido:** al esconderse en un casillero suena un latido cuyo volumen sigue la cercanía del ojo del enemigo (`MusicDirector.hidden_heartbeat_db`), con subida y bajada suaves.
- **Sala 4 del jefe:** nodo `Rooms/04_TheCore/SoulWhispers` (`scripts/audio/soul_whispers.gd`).
  - 5 puntos `Voice_N` repartidos por la sala, con pausas de 6 a 13 s y tono y volumen al azar.
  - Solo suena mientras el jugador está en esa sala.

### Personajes
- **Enemigo:** `assets/models/enemy/extractor_game.glb`, reducido en Blender de 1 000 026 a 40 001 triángulos y sin texturas incrustadas (1,5 MB). El original `enemy.glb` se conserva como fuente. Usa el material `materials/enemy/extractor_skin.tres` con las texturas PBR del equipo. El modelo no tiene esqueleto: el balanceo, el cabeceo y el paso son procedurales.
- **RUP:** `assets/characters/rup/rup_frames.tres`, construido con `tools/iteration_final/build_rup_frames.gd` desde `references/Assets/Sprites`.
- **NPC:** `scripts/npcs/sombra_npc.gd`, con escenas en `scenes/npcs/`. Respiran y se balancean. Al acercarse aparece «…»; con E muestran un bocadillo de cómic, que se cierra al alejarse. Solo hay un bocadillo a la vez y respeta el idioma. npc_1 y npc_2 están en la Puerta de la Estrella.

### Mundo
- **Pinchos físicos → humo** (sección 5).
- **Gota inicial del 2D:** ahora es sombra (tinta) y cae sobre la cabeza del personaje.
- **Cadenas:**
  - en el 2D llegan al techo (`chain_to_ceiling`);
  - en 3D, las cadenas de las tablas colgantes proyectan su sombra en la pared, desde la tabla hasta lo alto de la luz (`main.gd`, `_project_chains`). Son solo dibujo: no son plataformas.
- **Abismos:** fondo negro puro y bordes rotos (`build_abyss.gd`).
- **Ambientación** (`tools/iteration_final/build_level_props.gd`, nodo `Dressing` de cada sala):
  - en las instalaciones, bombonas y llantas en las esquinas (las cuevas solo llevan roca);
  - apliques industriales tenues en las paredes que ninguna linterna ilumina;
  - parches de chapa ondulada, ladrillo roto o roca.
  - El constructor nunca coloca nada a menos de 2,2 m de una pieza de puzle.
- **Dibujos de pared:** `art/wall_details` se recortó de nuevo a partir de los `details_*` actualizados.

### UI
- **Pausa:** Esc o P (`scenes/ui/pause_menu.tscn`). Opciones: Continuar y Menú principal, con confirmación que guarda el último punto de control.
- **Créditos cinematográficos** en `ending.tscn`: el key art de fondo y la música `credits`.
- **Pistas:** el estilo nuevo está en `art/hints`. Las que faltaban se generaron con `generate_hints.gd`.

### Assets nuevos de Poly Haven (CC0)
- **Texturas 1K:** `cliff_side`, `broken_wall`, `corrugated_iron_02` y `metal_grate_rusty`. Corresponden a los materiales `materials/pbr/cliff_rock`, `broken_brick_wall`, `corrugated_iron` y `rusty_grate`.
- **Modelos 1K:**

  | Modelo | Escena | Polígonos |
  | --- | --- | --- |
  | `propane_tank` | `Props/propane_tank` | 5,2k |
  | `rusted_wheel_rim_01` | `Props/rusted_wheel_rim` | 16k |
  | `industrial_wall_sconce` | `Static_Lanterns/industrial_wall_sconce` | 9,8k |

- **Descartados por rendimiento:**
  - `modular_chainlink_fence` (89k polígonos);
  - `overhead_crane` (90k).

### Limpieza (tras comprobar que nada los referencia)
- **Pistas antiguas:** se borraron las de `assets/hints`, salvo las 4 que usa `archive/`.
- **Sprites:** se borró el antiguo `assets/characters/protagonist_2d`.
- **Banda sonora:** se borraron las copias sin uso de `assets/audio/soundtrack`; los originales siguen en `references/Assets/Audio`.
- **Audio nuevo:** se borraron las copias que no se usaban; los originales siguen en `references/Assets/Audios_nuevos`.
- **Modelo del enemigo:** se borraron las texturas que Godot había extraído por duplicado del modelo.
- **Comprobación:** no queda ninguna ruta `res://` rota.
