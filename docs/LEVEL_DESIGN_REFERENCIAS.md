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

### Instalación 1 (dibujo 2) — pendiente de validar la prueba

- **Sala 1.** Caja a fija y caja b alta y movible; reja que se levanta y palanca alta (rayada).
  La sombra usa a → b → palanca (en la vista de pared, el pasto separa b de la palanca). La
  palanca levanta la reja (la valla con flechas hacia arriba).
- **Sala 2.** Cajas a y b movibles. Humos c y d pegados a la pared: activos hasta que una caja
  los tape. Humo e: cíclico. Palanca: abre la puerta (arco enrejado a la derecha). En la pared 1
  hay una palanca sobre una plataforma colgada de una cadena; en la pared 2, otra palanca sobre
  su poste. Zona negra en el suelo: suelo roto o hueco.
- **Sala 3.** Paredes 1, 2 y 3. La pared 2 está siempre iluminada (su luz no se ve). Dos
  linternas empujables: empieza encendida la derecha; encender la izquierda apaga la derecha y
  apagarla vuelve a encender la otra. Piedras a (paredes 1 y 2) y b (paredes 2 y 3), fijas.
  Cajas c y d movibles, f fija. Placa e: pone en marcha una plataforma colgante de ida y vuelta,
  que vuelve a su sitio si se sale de ella. Río negro en el suelo: un abismo entre las dos
  mitades.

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
7. **Instalación 1, sala 2:** en la palanca de la plataforma colgada de la pared 1, ¿la cadena la
   mueve algo, o es fija?
8. **Instalación 1, sala 2:** ¿qué representa la zona negra del suelo?
9. **Instalación 1, sala 3:** en la frase «Si se sale de la plataforma, regresa a su punto
   inicial», ¿quién se sale, el cuerpo o la sombra?
