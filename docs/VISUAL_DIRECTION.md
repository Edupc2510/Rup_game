# Dirección visual de SOMBRA

Imagen de referencia: `references/ambience.jfif`. Aplicada en la escena principal
(`scenes/main.tscn`, salas `level_01` y `level_02`).

## Identidad

Edificio abandonado de muros de yeso azul pizarra desconchado, suelos de hormigón manchado,
marcos de madera oscura y hierro oxidado, todo envuelto en una neblina azul fría. Un muñeco
pequeño con una linterna de barrotes. Referencias: Little Nightmares, Coraline y 9.

- **Paleta:** azul-gris frío y desaturado (ambiente, neblina, luz de las puertas) frente a la
  isla ámbar de la linterna. Saturación 0,8 y contraste 1,1.
- **Luz principal de cada sala:** luz blanca fría que entra por la puerta del fondo y proyecta
  hacia la cámara las sombras de la reja y de los objetos.
- **Firma de la linterna:** los barrotes y la tapa proyectan sombras radiales desde la ascua
  sobre el suelo, y el personaje proyecta la suya.
- **Regla de lectura:** cálido significa jugable. Solo las linternas producen cuadros ámbar
  en las paredes receptoras.

## Iluminación

| Luz | Dónde | Función |
| --- | --- | --- |
| `ReceiverLight` (creada por `SombraLantern`) | Proyector perpendicular a la pared | Ilumina exactamente el cuadro lógico de juego. Sin sombras, para que el cuadro sea exacto |
| `SquareBeam` (malla, no es luz) | Del cristal al cuadro | Pirámide truncada aditiva y tenue que muestra adónde va la luz; no ilumina nada |
| `DoorwayLight` + `CorridorGlow` (level_01) | Pasillo tras la puerta del fondo | Luz fría por la puerta, sombras de la reja hacia la cámara y haz en la niebla |
| `HighColdLight` (level_02) | Esquina alta delantera | Relleno frío; ni cajas ni cuerpo sombrean las paredes |
| `DawnBeyondExit` + `DawnBehindExit` (level_02) | Tras la puerta sellada | El amanecer que se revela al abrir la salida |

Reglas:
- **Una linterna no ilumina nada a su alrededor.** Su única luz es el cuadrado de bordes
  suaves sobre la pared jugable (`ReceiverLight`). El cristal brilla por emisión, sin emitir luz.
  `LanternLight` se conserva solo como ayuda de orientación, apagada.
- Las cajas (capa 20), el cuerpo (capa 3) y la jaula de la linterna (capa 19) no proyectan
  sombra en las luces de juego.
- Las cajas, el cuerpo y las linternas no proyectan sombras de las luces de juego. En las
  paredes receptoras, la única sombra de una caja es la plataforma 1:1 que dibuja el sistema.
- Las luces de ambiente no deben crear cuadros cálidos en las paredes receptoras.
- La linterna lee su energía desde el Inspector (grupo *Lighting*): `wall_light_energy`,
  y `beam_opacity`.

## Entorno (`materials/environment/sombra_environment.tres`)

- Tonemapping AgX con exposición 1,45.
- Ambiente frío débil (0,75).
- SSAO marcado, para el contacto de objetos y esquinas.
- Niebla volumétrica tenue (0,034), que hace visibles los haces de luz.
- Niebla de distancia azulada.
- *Glow* con umbral 1,15, para que solo brillen ascuas y bombillas.

Una escena que incluye su propio `WorldEnvironment` lo conserva; si no, `main.gd` crea el
entorno antiguo del capítulo.

## Materiales PBR (`materials/pbr/`, texturas CC0 de Poly Haven en 2K)

| Material | Uso |
| --- | --- |
| `weathered_blue_plaster` | Paredes y techos de los niveles (yeso azul desconchado, tintado a pizarra) |
| `stained_concrete_floor` y `materials/stone_floor.tres` | Suelos de los niveles |
| `dark_wood_frame` | Marcos de puerta y postes de esquina |
| `aged_plaster_wall` | Paredes de la sala de pruebas (yeso con ladrillo visto) |
| `worn_wood_floor` | Suelo de tablones |
| `worn_planks` | Cajas, techo y vigas |
| `rusted_metal` | Reja, puerta y palancas |
| `aged_stone` | Pilastras |
| `damaged_concrete` | Zócalos y bases |
| `dirty_carpet` | Alfombras y telas |

- Todos son `ORMMaterial3D`: difuso, normal OpenGL y ARM (oclusión, rugosidad, metal).
- Usan mapeado triplanar en espacio de mundo para la arquitectura y en espacio local para los
  objetos que se mueven, para que la textura no "resbale" al empujarlos.

## Atrezo y efectos (`scenes/library/Props/`, `scenes/library/Environment/`)

- **Atrezo:** mecedora, estantería, lámpara colgante y alfombra. Los modelos son CC0 de Poly
  Haven, escalados ~1,6–1,8× para reforzar la sensación de mundo gigante.
- **`dust_motes`:** polvo que solo se ve donde hay luz y se desvanece cerca de la cámara.
- **`wall_grime_decal`:** suciedad en la base de los muros (gradiente procedural, sin textura
  externa).
- **`cinematic_overlay`:** viñeta y grano de película muy sutiles.
- **No colocar nada que sobresalga de una pared receptora** por debajo de 10 m. Taparía la
  sombra y las plataformas. Las pilastras van en salas o zonas sin paredes receptoras.

## Renderizador

El proyecto usa **Forward+**, necesario para proyectores, niebla volumétrica, calcomanías y
SSAO. Con *GL Compatibility* el juego sigue funcionando con el aspecto anterior:
`SombraLantern.uses_real_lighting()` decide qué ruta de iluminación usar.

## Sala 1 «El despertar» (`scenes/rooms/level_01.tscn`, nodo `SetDressing`)

Sótano de un orfanato abandonado donde despierta el muñeco. Todo es una instancia de
`scenes/library/Props/` y se puede mover desde el editor.

| Zona | Elementos | Función |
| --- | --- | --- |
| Primer plano izquierdo | Somier oxidado, alfombra, maletas, cuadro vacío; haz frío desde una grieta del techo (`BedCeilingCrackLight`) | Donde despierta el muñeco: el punto de partida se lee de un vistazo |
| Primer plano derecho | Reloj de pie, estantería, mecedora orientada hacia la cama | Enmarca el plano; alguien estuvo mirando |
| Arriba | Bombilla muerta colgando | Silueta sobre la neblina, sin luz |
| Tras la reja | Silla de ruedas mirando a la pared, rueca, estantería en la esquina | Misterio en silueta contra la luz de la puerta |
| Junto a la puerta | Cajas de cartón apiladas | Conducen la mirada a la salida iluminada |

Zonas que se dejan libres: el muro del fondo de x = −4,5 a 2,5 hasta 6,5 m de altura (cuadro
de luz y palanca), el frente central (para soltar la sombra), el hueco de la puerta y el camino
hacia ella.

## Protagonista 2D (prueba 2.5D)

El protagonista se dibuja en 2D dentro del mundo 3D: un `AnimatedSprite3D` iluminado por la
escena, con contorno de tinta, arpillera y costuras pintadas. Se basa en el modelo
`assets/main_character.glb` (bufanda granate, ojo de botón, ojo cosido en X, bolso y farol).
La sombra jugable usa los mismos dibujos de perfil. Todo el flujo está en
`tools/sprite2d/README.md`; las capturas de comparación 2D/3D, en `artifacts/protagonist_2d/`.

## Modo sombra

- **Cámara semifija:**
  - frontal y perpendicular a la pared activa;
  - fija en vertical, encuadra siempre la altura completa del cuadro de luz con un margen y
    una franja libre debajo para los avisos;
  - solo se desliza en horizontal siguiendo a la sombra, así que saltar no la mueve.
- **Invisibilidad global** por capas de render (las colisiones e interacciones no cambian):
  - **Se ocultan:** muebles, rejas, puertas, decoración (capa 17), cajas y cristal de linterna
    (capa 20), jaulas de linterna (capa 19) y cuerpo (capa 3).
  - **Quedan visibles:** paredes, suelo, techo, palancas, el cuadro de luz, las plataformas de
    sombra de las cajas y la silueta.
- **Excepciones:** una pieza que forma parte de un muro (p. ej. la puerta sellada de la sala 2)
  lleva `metadata/keep_in_shadow_view = true` para que el muro no parezca abierto.
- **Plataformas de sombra:** casi negras, con penumbra de 1,4 cm y sin niebla, para que se lean
  nítidas a cualquier distancia.
- **Sombra de contacto:** cajas y linternas proyectan en el suelo una calcomanía
  (`ContactShadow`) que solo afecta al suelo y se oculta con el objeto en modo sombra.

## Sala 2 «Taller abandonado» (`scenes/rooms/level_02.tscn`, nodo `SetDressing`)

| Zona | Elementos |
| --- | --- |
| Derecha | Banco de trabajo con tornillo, latas y llave grifa; mazo apoyado; taladro de columna |
| Junto a la salida | Conjunto de tuberías con válvula |
| Arriba | Viga de acero en I y dos fluorescentes de jaula apagados |
| Tras la salida sellada | Puerta enrejada entreabierta (`Gates/barred_door.tscn`), en silueta contra el amanecer |
| Luz | Haz frío de una claraboya rota sobre el banco y el suelo (nunca sobre una pared) |

- **Despejado para el puzzle:** el carril de empuje de la caja pequeña (z −26…−28), la caja alta
  y el pie del muro del fondo bajo la palanca, la pared izquierda de la zona por defecto y el
  camino a la salida.
- **Caja alta:** dos cajas apiladas bien proporcionadas
  (`Movable_Boxes/movable_crate_tall.tscn`), con una sola colisión de 1,8 × 3,2 × 1,8.
