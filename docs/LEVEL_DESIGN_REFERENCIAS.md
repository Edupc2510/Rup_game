# Interpretación de las referencias de Level Design (iteración 9)

Fuente: `references/Level Design/` (dibujos `Images/1.png` y `Images/2.png`, y
`Level Design.docx`). Los dibujos dicen **dónde** va cada cosa; el documento dice **qué hace**.

## Cómo se leen los dibujos

- **Vista en perspectiva** (habitación con suelo y techo en fuga): la cámara mira la pared del
  fondo. Las paredes llevan números (1, 2, 3).
- **Vista de pared** (rectángulo con el número de la pared): lo que se proyecta en esa pared, es
  decir, el mundo de la sombra. Las siluetas de las cajas y piedras son las plataformas.
- **Zona gris:** la parte iluminada de la pared.
- **Letras:** cada objeto tiene la función que el documento da a su letra, **dentro de su sala**.
  La «a» de una sala no es la «a» de otra.
- **Columna rayada con palanca:** una palanca de sombra sobre su poste.
- **Pasto / pinchos:** lo que aparece entre siluetas en las vistas de pared son pinchos que solo
  existen en el mundo de la sombra (confirmado). La sombra que los toca se deshace.

## Niveles identificados

### Antes de la puerta (dibujo 1) — construido

Es la primera sala de la cueva (`s2c_discovery_cave.tscn`, sala `01_AntesDeLaPuerta`). Sustituye
a la sala anterior y lleva a la sala de la Puerta de la Estrella. Pasillo ancho y poco profundo, con la pared 1
al fondo y la luz en su parte central.

| Elemento | Función (documento) | Dónde (dibujo) |
| --- | --- | --- |
| Piedra a | Piedra fija. Si tapa al jugador, se ve semitransparente | Delante, cerca de la cámara; su silueta es el primer escalón de la sombra |
| Colgante b | Baja a la altura justa para cruzar de la piedra a a la piedra d cuando se pisa la placa c | Sobre el hueco entre a y d, colgado de cadenas |
| Placa de presión c | Baja el colgante b | Entre a y el humo e, bajo el colgante |
| Piedra d | (Sin texto propio) piedra con la palanca encima | A la derecha del humo e; escalonada hacia la derecha |
| Palanca | Apaga e y enciende f; al volver a pulsarla, apaga f y enciende e | Encima de la piedra d |
| Humo e | Cierra el paso hasta que la palanca lo apaga | Chorro horizontal desde la pared 1, entre la placa c y la piedra d |
| Humo f | Encendido por la palanca; cierra el último tramo | Chorro horizontal en el extremo derecho, delante de la salida |
| Flecha | Entrada del jugador | Izquierda |
| Pinchos | Solo en el mundo de la sombra: la deshacen | Pared 1, entre las siluetas de a y d |
| Salida | Abertura en la pared derecha | Detrás del humo f; lleva a la sala de la Puerta |

**Solución:** soltar la sombra a la izquierda de a (soltarla sobre la placa la echa a los pinchos) → Q al cuerpo → pisar c (b baja) → Q a la sombra → piedra a → colgante b → piedra d → palanca (e
apagado, f encendido) → el cuerpo cruza donde estaba e → Q a la sombra, que sigue sobre d (o soltar otra a la
derecha de d y subir por su escalón) → palanca (f apagado, e encendido) → salida por la derecha.

### Instalación 1 (dibujo 2) — construida

Salas 1 a 3 de `s4_installation_1.tscn`, generadas con `tools/iteration9/build_instalacion_1.gd`.
La sala 4 (el fragmento) conserva su contenido; ahora es local a la escena para poder darle una
entrada a la izquierda. Las salas se comunican por aberturas: el cuerpo cruza una y aparece en la
entrada de la siguiente. Prueba completa: `tests/instalacion_1_check.gd`.

**Sala 1, «La reja»** (pared 1 = fondo). Es la sala 1 de antes (`scenes/rooms/level_01.tscn`, la que
sigue la imagen `references/ambience.jfif`) con las piezas del dibujo; ahora es local a la escena.

| Elemento | Función | Dónde |
| --- | --- | --- |
| Caja a | Fija; primer escalón de la sombra | Delante, a la izquierda |
| Caja b | Alta y movible; empieza separada de a, junto a los pinchos | A la derecha de a, con un hueco entre ambas |
| Pinchos | Solo en el mundo de la sombra | Pared 1, entre b y la torre |
| Palanca | En una torre tras la reja: levanta la reja | Tras la reja |
| Reja | Corta la sala de lado a lado; sube con la palanca | A media sala |
| Linterna | Apagada al empezar; E la enciende | Delante |
| Salida | La puerta del fondo a la derecha de siempre, con su luz fría | Pared 1, derecha |

**Sala 2, «Dos palancas»** (pared 1 = izquierda, pared 2 = fondo)

| Elemento | Función | Dónde |
| --- | --- | --- |
| Linterna | Una sola, en una isla de roca en el centro del abismo; E la gira (pared 1 → pared 2 → pared 3). No se empuja | Centro |
| Camino de roca | Corto (2 m) y estrecho; única forma de llegar a la isla; el abismo la rodea como una herradura | De delante a la isla |
| Cajas a y b | Movibles: escalones en la pared 1, luego en la pared 2, y al final tapan los humos c y d | Delante, a la izquierda |
| Palanca colgada | Sobre una tabla colgada de cadenas; su silueta cae en la pared 1, arriba, cerca de la esquina | Fondo izquierdo |
| Palanca de la torre | Su silueta cae en la pared 2 | Fondo, tras el abismo |
| Puerta enrejada | Se abre solo con las dos palancas | Pared derecha, al fondo |
| Abismo | Hueco en el suelo alrededor de la isla y hacia la derecha | Centro y derecha |
| Humo c | Fijo; una caja lo tapa (se tapa primero, empujando desde la izquierda) | Al fondo, en el paso hacia la puerta |
| Humo d | Fijo; la otra caja llega por el carril junto a la pared del fondo, detrás de la que tapa c | Al fondo, tras c, más pegado a la pared |
| Humo e | Cíclico | Al fondo, justo antes de la puerta |

**Solución de la sala 2** (comprobada empujando las cajas con el cuerpo):
1. Empujar b y luego a contra la pared izquierda (a delante, b detrás).
2. Soltar la sombra en la pared 1: a → b → tabla colgada → palanca colgada.
3. Por el camino de roca hasta la isla; E gira la linterna hacia el fondo.
4. Llevar b a la franja del fondo, junto a la torre, y a justo a su izquierda.
5. Soltar la sombra junto a la pared del fondo: a → b → palanca de la torre. La puerta se abre.
6. Echar b hacia la pared del fondo y empujar a sobre el humo c, desde la izquierda.
7. Empujar b por el carril junto a la pared, detrás de a, hasta el humo d.
8. Pasar por delante de las cajas y cruzar el humo e cuando se apaga.

**Sala 3, «El abismo»** (paredes 1, 2 y 3)

| Elemento | Función | Dónde |
| --- | --- | --- |
| Luz de la pared 2 | Siempre encendida; no se ve (está en el abismo) | — |
| Linternas | Empujables; empieza encendida la derecha. Encender la izquierda apaga la derecha y al revés | Una a cada lado del abismo |
| Piedra a | Fija, en la esquina de las paredes 1 y 2 | Fondo izquierdo |
| Piedra b | Fija, en la esquina de las paredes 2 y 3 | Fondo derecho |
| Cajas c, d | Movibles: escalones hasta a en la pared 1 | Mitad izquierda |
| Caja f | Fija, entre los dos grupos de pinchos de la pared 3 | Mitad derecha |
| Placa e | Mientras el cuerpo la pisa, la plataforma colgante va y viene por la pared 2; al soltarla vuelve a su sitio | Mitad izquierda, delante |
| Pinchos | Pared 3: entre b y f, y entre f y la palanca | Pared 3 |
| Palanca | Baja un puente sobre el abismo | Mitad derecha |
| Abismo | Parte la sala de delante a atrás; solo se cruza por el puente | Centro |

**Solución de la sala 3:**
1. Empujar la linterna izquierda hacia el fondo y encenderla (se apaga la derecha).
2. Colocar c y d como escalones.
3. Soltar la sombra en la pared 1 y volver al cuerpo con Q.
4. Pisar la placa e y pasar a la sombra con Q.
5. Con la sombra: c → d → a, por encima de la esquina, subir a la plataforma, dejar que la lleve y saltar a b.
6. Con el cuerpo: bajar de la placa y apagar la linterna izquierda (se enciende la derecha).
7. Con la sombra: de b a la pared 3, saltar los pinchos hasta f y tirar de la palanca (baja el puente).
8. El cuerpo cruza el puente y sale por la derecha.

### Tutorial del cuerpo (Level Design 2) — construido

Fuente: `references/Level Design/Level Design 2.pdf` (dibujado sobre la plantilla de planta,
`docs/plantillas/`) y `Level Design 2.docx`. Escena `s2_body_tutorial.tscn`, generada con
`tools/iteration9/build_tutorial_cuerpo.gd`. El nivel se lee **de izquierda a derecha**: cada sala se
entra por la izquierda y se sale por la derecha. No hay sombra. Prueba completa (el cuerpo camina
y empuja todo): `tests/tutorial_cuerpo_check.gd`.

**Sala 1, «La caída».** Una franja diagonal de suelo de cueva entre dos abismos, con bordes de
precipicio irregulares (un borde invisible impide caer).

| Elemento | Función | Dónde |
| --- | --- | --- |
| E | El muñeco aparece tirado y se levanta (`start_lying` en la raíz de la escena) | Bolsillo de la izquierda |
| Humos a, b, c | Horizontales, siempre encendidos. Cada uno sale de un borde y deja hueco en el otro: zigzag | Primera mitad de la franja |
| Humos d, e, f | Horizontales, cíclicos (1,5 s encendidos, 2,5 s apagados), uno tras otro: una ola | Antes de la salida, de borde a borde |
| Salida | Galería en la pared derecha | Arriba a la derecha |

**Sala 2, «El laberinto».** Muros de roca bajos (1,5 m) e irregulares siguiendo los trazos del
dibujo (`MAZE` en el constructor: una línea por muro). Las cajas están dibujadas de 1 m: son la caja
de la biblioteca a escala 0,6 (1,08 m).

| Elemento | Función | Dónde |
| --- | --- | --- |
| Caja a → placa b | Apaga el humo h | Abajo, en el centro |
| Caja c → placa d | Apaga el humo i | Arriba a la izquierda |
| Caja e → placa f | Apaga el humo j | En el centro |
| Caja g | Tapa el humo k; el cuerpo pasa por su lado | Abajo a la derecha del centro |
| Humos h, i, j, k | Verticales (rejillas en el suelo), siempre encendidos hasta que se apagan o se tapan | Huecos del laberinto |

**Solución de la sala 2:** a → b (h se apaga) → por h hacia el norte, rodeando por la izquierda
hasta el pasillo de arriba → c → d (i se apaga) → bajo el muro largo, por i y por el hueco de arriba
del muro central a la mitad derecha → e → f (j se apaga) → por j y por la derecha hasta g → g sobre k
→ rodear g → salida.

**Sala 3, «El almacén».** El almacén de antes sin la habitación roja del fondo ni la puerta del
fondo: entrada por la izquierda, salida por la derecha. Tres **ojos del monstruo** (cámaras
robóticas viejas colgadas del techo, `Ojos/Ojo_1..3`) barren el suelo de delante a atrás, cada uno
a su ritmo; entre sus franjas hay suelo seguro. Si la luz te alcanza, te atrapa y la sala se
reinicia. Las taquillas siguen sirviendo para esconderse.

### Instalación 2, «La corriente» — construida (sin dibujo, con los patrones de los anteriores)

Escena `s5_installation_2.tscn`. El constructor `tools/iteration9/build_instalacion_2.gd` sustituye
las salas 1 a 3. La sala 4 (el segundo fragmento) se conserva y ahora se entra por su izquierda. El
nivel se lee **de izquierda a derecha**. Prueba completa: `tests/instalacion_2_check.gd`. En ella
el cuerpo empuja cada caja y lámpara, y la sombra trepa y corre con las teclas.

**Regla de la instalación: lámparas y conductos comparten la corriente** (`SombraPowerLine`).
Mientras la lámpara brilla, sus conductos soplan; cuando se apaga, callan. La sombra trabaja con
luz. Cuando la luz muere, la sombra vuelve sola al cuerpo, y el cuerpo cruza a oscuras. Así se
pasa de la sombra al cuerpo en cada respiración de la luz.

**Suelos:** hormigón con partes hundidas (bordes rotos con varillas y trozos de losa colgando,
caída al nivel de abajo con luz fría). Un borde invisible impide caer.

**Sala 1, «La lámpara que respira».** Lámpara parpadeante (4 s encendida, 3 s apagada). El suelo se
ha hundido delante a la derecha.

| Elemento | Función | Dónde |
| --- | --- | --- |
| Linterna | Respira sola; ilumina la pared del fondo | Delante, a la izquierda |
| Caja fija | Primer escalón de la sombra | Fondo, izquierda |
| Caja alta | Movible: el cuerpo la lleva hasta la caja fija | Delante; se empuja hacia el fondo |
| Palanca (torre) | Abre la puerta enrejada | Junto a la caja alta |
| Humos | Van con la lámpara: soplan mientras brilla | Delante de la puerta de salida |

**Solución:** empujar la caja alta al fondo → soltar la sombra justo al encenderse la luz → caja
fija → caja alta → palanca (en una sola respiración) → la luz muere, la sombra vuelve → cruzar los
humos a oscuras.

**Sala 2, «El relevo».** Tres lámparas en la pared del fondo se pasan la corriente. Cada una brilla
3 s de cada 6 y la siguiente se enciende 2 s después, así que dos lámparas seguidas coinciden 1 s.
Hay un abismo delante.

| Elemento | Función | Dónde |
| --- | --- | --- |
| Linternas 1, 2, 3 | Una ola de luz de izquierda a derecha | Pared del fondo |
| Linterna 2 | Empujable; empieza torcida y su luz deja huecos; contra el tope (bolardo) toca a sus vecinas | Centro |
| Pinchos | Solo en el mundo de la sombra | Centro de la pared del fondo |
| Caja | Movible: escalón sobre los pinchos | Izquierda; se empuja al centro y al fondo |
| Palanca (baja) | Abre la puerta | Derecha |
| Humos | Van con la lámpara 3 | Delante de la puerta |

**Solución:** empujar la lámpara 2 hasta el tope → la caja ante los pinchos → soltar la sombra
cuando se enciende la lámpara 1 → esperar al borde de su luz → con la 2 encendida, saltar a la caja
y pasar los pinchos → con la 3, llegar a la palanca → cruzar los humos cuando la 3 se apaga.

**Sala 3, «El apagón».** Dos paredes, dos alientos. El centro de la sala se ha hundido: queda un
anillo de suelo alrededor de un pozo.

| Elemento | Función | Dónde |
| --- | --- | --- |
| Linterna izquierda | Respira, salvo mientras alguien pisa la placa (entonces no se apaga) | Fondo izquierdo |
| Linterna del fondo | Respira a su ritmo (2,5 s encendida, 3,5 s apagada) | Izquierda |
| Placa | Mantiene encendida la linterna izquierda | Junto a la pared izquierda |
| Cajas a, b | Movibles: escalones contra la pared izquierda | Delante a la izquierda |
| Tabla de la esquina | Su silueta cae en las dos paredes: un saliente que dobla la esquina | Esquina del fondo izquierdo |
| Tabla colgada + palanca | Abre la puerta | Pared del fondo |
| Humos | Corriente **invertida**: soplan cuando la linterna del fondo se apaga | Delante de la puerta |

**Solución:** empujar b y a contra la pared izquierda → pisar la placa → soltar la sombra → a → b →
tabla de la esquina → esperar a que se encienda la pared del fondo → doblar la esquina, saltar a la
tabla colgada, palanca → volver al cuerpo → cruzar los humos mientras la luz del fondo brilla.

### Nivel del jefe, «El núcleo de extracción» — salas 1 a 3 reconstruidas

Escena `s6_extraction_core.tscn`. El constructor `tools/iteration9/build_jefe.gd` sustituye las
salas 1 a 3. El núcleo, el portal, la persecución final y el director se conservan. Prueba completa:
`tests/jefe_check.gd`, que juega las salas, el núcleo, la estrella y la huida.

**Un solo gigante.** En todo el nivel hay un único Extractor: `Rooms/04_TheCore/Extractor_Core`.
- **Salas 1 y 2:** se siente: pasos tras el muro, su sombra y su niebla (`Presence`); sus ojos y sus
  ventanas atrapan.
- **Sala 3:** el director lo lleva al pozo (`Aparicion`), lo levanta, mira con su `Mirada` y lo
  devuelve al núcleo.
- **Sala 4:** despierta con la estrella para la persecución final.

**Suelos:** hormigón roto con caídas; abajo, brasas rojas y vapor (su guarida).

**Sala 1, «La antesala».** El suelo se ha hundido al fondo a la izquierda, hacia su guarida. Dos
ojos (las cámaras robóticas del tutorial del cuerpo) barren el paso.
- La linterna (E) está bajo el primer ojo: hay que encenderla cuando mira hacia otro lado.
- El cuerpo empuja la caja alta contra la pared derecha, junto a la fija.
- La sombra trepa a la palanca, que abre la puerta. El cuerpo, mientras tanto, espera donde no
  llegan los ojos.
- El gigante ahoga la linterna cada 11 s (`BossDirector.p1_surge_interval`).
- Para salir, hay que cruzar el carril del segundo ojo cuando mira al otro lado.

**Sala 2, «La sala de bombas».** Sus tres ventanas rojas iluminan el suelo por turnos. Cada una cae
sobre un sitio clave: el punto desde donde se suelta la sombra a la izquierda, la placa y el camino
de salida. La puerta necesita dos palancas:
- **A, en la pared izquierda.** La linterna se enciende con E; la sombra trepa por dos bloques fijos.
- **B, en la pared del fondo.** Su lámpara solo arde mientras el cuerpo pisa la placa. El cuerpo
  empuja antes una caja ante los pinchos, para que la sombra la use de escalón.

Cada paso de la sombra se hace entre dos turnos de la ventana que vigila al cuerpo.

**Sala 3, «La galería».** Al pasar la entrada, el gigante se alza del pozo del fondo y mira: su
mirada roja barre toda la galería. Solo se salva quien está detrás de una máquina (`Cobertura`) o
dentro de una taquilla. Luego se hunde. Después:
- la sombra trepa (caja fija y caja alta, que empuja el cuerpo) hasta la palanca que detiene 8 s la
  cortina de humo;
- el cuerpo corre por la puerta del fondo hacia el núcleo.

## Dudas abiertas

1. ~~Dónde va «Antes de la puerta»~~: primera sala de la cueva (resuelto).
2. ~~El pasto~~: pinchos del mundo de la sombra (resuelto).
3. **Humo f:** el documento no dice cómo empieza. Se ha supuesto apagado, porque la palanca «lo
   activa».
4. ~~La salida~~: abertura en la pared derecha (resuelto).
5. **La luz de «Antes de la puerta»** no tiene linterna en el dibujo. Se usa un farol fijo fuera
   de cámara.
6. **Piedra d** no tiene texto en el documento. Su forma escalonada se ha usado como subida desde
   la derecha para la segunda pulsación de la palanca.
7. ~~Palancas de la sala 2~~: hacen falta las dos; la tabla colgada no se mueve (resuelto).
8. ~~Zona negra de la sala 2~~: un abismo (resuelto).
9. ~~Plataforma de la sala 3~~: la usa la sombra; la palanca baja un puente (resuelto).
10. ~~Sala 1~~: las cajas a y b empiezan separadas (resuelto).
11. **Sala 2:** el dibujo no muestra por dónde se entra. Como la sala 1 sale por el fondo a la
    derecha, la sala 2 se entra por delante a la derecha.
12. **Tutorial del cuerpo, humo k:** la caja g que lo tapa llenaría el hueco del dibujo. El hueco se
    ha ensanchado (3,2 m) para que el cuerpo pase por el lado de la caja sobre la rejilla tapada.
13. **Tutorial del cuerpo, laberinto:** dos pasos del dibujo eran más estrechos que el muñeco (el
    hueco de arriba del muro central y el de debajo del muro largo de la izquierda). Se han
    ensanchado un poco sin cambiar la forma.
14. **Instalación 2 y jefe:** no tenían dibujo. Se han diseñado con los patrones de los niveles
    dibujados (suelos irregulares, piezas con letra, salida a la derecha y alternancia entre sombra
    y cuerpo). Si se dibujan después, se rehacen con ese dibujo.

## Regla de puertas congruentes

Una puerta de salida y la de entrada de la sala siguiente son las dos bocas del mismo paso:

- Si se sale por el **fondo**, se entra por **delante** (hay un pasillo real entre las dos salas).
- Si se sale por la **derecha**, se entra por la **izquierda**, y al revés.

| Paso | Salida | Entrada | Aspecto |
| --- | --- | --- | --- |
| Cueva: «Antes de la puerta» → Puerta de la Estrella | Derecha | Izquierda | Galería de mina (roca y entibado) |
| Instalación 1: sala 1 → sala 2 | Fondo derecho | Delante, derecha | La puerta de madera de la sala 1 |
| Instalación 1: sala 2 → sala 3 | Derecha | Izquierda | Marco de madera desnudo / vieja puerta enrejada entreabierta |
| Instalación 1: sala 3 → sala 4 | Derecha | Izquierda | Marco de madera; cajas de cartón / bombilla muerta y tabla caída |
| Tutorial del cuerpo: sala 1 → sala 2 | Derecha | Izquierda | Galería de mina |
| Tutorial del cuerpo: sala 2 → sala 3 | Derecha | Izquierda | Galería de mina / puerta industrial del almacén |
| Instalación 2: salas 1 → 2 → 3 → 4 | Derecha | Izquierda | Puerta enrejada; marcos de madera en yeso azul |
| Jefe: salas 1 → 2 → 3 | Derecha | Izquierda | Puerta enrejada; pórticos industriales de acero |
| Jefe: sala 3 → núcleo | Fondo | Delante | Pasillo real (como antes) |

Las puertas de la instalación salen de `_plaster_passage` (estilo `plaster`, variantes 0 a 3: como la
puerta de la sala 1, con yeso azul, marco de madera oscura y luz fría al fondo) y las de mina de
`_mine_passage`, ambas en `tools/iteration9/build_antes_de_la_puerta.gd`.

## Ambiente de la instalación

Referencia: `references/ambience.jfif` y la sala 1 de siempre (`level_01.tscn`). Todas las salas de
la Instalación 1 usan:

- Paredes de yeso azul gastado (`weathered_blue_plaster`) con postes de madera oscura en las
  esquinas y suciedad abajo.
- Sala oscura. La única luz cálida es la de las linternas.
- Luz fría que entra por la puerta de salida (el camino a seguir se ve iluminado) y un haz frío
  por una grieta del techo, con niebla volumétrica.
