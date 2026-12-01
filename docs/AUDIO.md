# Audio de SOMBRA (iteración 7)

## Cómo se evaluaron los archivos

**No pude escuchar los archivos como lo haría una persona.** En este entorno no hay salida de
sonido. Lo que hice fue analizar la señal:

- Decodifiqué cada MP3 (con `mpg123-decoder`, en una carpeta temporal fuera del proyecto).
- Medí su duración, su nivel (RMS y pico) y cómo evoluciona el volumen a lo largo del tiempo.
- Calculé su brillo (centroide espectral), si es tonal o ruidoso (planitud), su reparto de graves,
  medios y agudos, y su densidad de golpes.
- Dibujé un espectrograma de cada archivo y lo miré.

Con eso se distingue, por ejemplo, un dron tonal de un ruido, una percusión de un impacto o una
voz de un efecto sintético. **Revisa a oído las decisiones de esta tabla.**

Hay dos pares de archivos idénticos byte a byte: `interfaz1` = `interfaz4`, y `ABRIR O DESBLOQUEAR`
y su versión `2` (distintos pero muy parecidos).

## 1. Archivos analizados (`assets/audio/musicalización y sonidos/`)

| Archivo | Duración | Qué muestra el análisis |
| --- | --- | --- |
| MUSICA DE PERSECUCIÓN/persecucioin.mp3 | 150 s | Percusión densa en todo el espectro, muy intensa, con una caída hacia el final |
| MÚSICA DE EXPLORACIÓN/EXPLORACION 1.mp3 | 120 s | Grave (centroide ≈ 380 Hz), tonal y sostenido, con pulsos suaves; un primer tramo más tranquilo |
| MÚSICA MENÚ/MENU 1.mp3 | 120 s | Pulso regular y tonal |
| MÚSICA MENÚ/interfaz1.mp3 (= interfaz4) | 0,6 s | Tono breve (clic o confirmación) |
| MÚSICA MENÚ/interfaz2.mp3 | 1,3 s | Tono que decae |
| MÚSICA MENÚ/interfaz3.mp3 | 5,5 s | Golpe de campana o carillón con cola larga |
| SONIDOS GENERAL/AMBIENTE 3.mp3 | 30 s | Dron grave, tonal e irregular, oscuro |
| SONIDOS GENERAL/AMBIENTE.mp3 | 25 s | Textura grave y media, baja; entra y sale con fundido |
| SONIDOS GENERAL/AMBIENTE2.mp3 | 25 s | Como AMBIENTE pero más presente; también con fundidos |
| SONIDOS GENERAL/sonido4.mp3 | 2,5 s | Impacto o boom muy grave (99 % de la energía en graves) con resonancia |
| SONIDOS GENERAL/sonidotension1.mp3 | 3 s | Barrido grave muy potente (tipo «braam») |
| SONIDOS GENERAL/sonidotension2.mp3 | 2 s | Armónicos que caen de tono: un aguijón de tensión |
| SONIDOS GENERAL/ABRIR O DESBLOQUEAR(2).mp3 | 2,9 s | Golpe grave con resonancias metálicas (un mecanismo) |
| SONIDOS GENERAL/SALTO1/2.mp3 | 2 s (0,5 s útiles) | Golpe corto con armónicos: un salto |
| SONIDOS GENERAL/sonido3.mp3 | 0,9 s | Pitidos tonales breves |
| SONIDOS GENERAL/ssonido5.mp3 | 1 s | Transitorio agudo y metálico, suave |

## 2 y 3. Archivos usados y dónde

| Archivo | Uso | Dónde |
| --- | --- | --- |
| EXPLORACION 1 | Música base de toda la partida; nunca se corta entre escenas y baja bajo la persecución | Autoload `Music` (`scenes/audio/music_director.tscn` › Explore) |
| MENU 1 | Base del título y del final (fundido cruzado con la anterior) | `Music` › Menu |
| persecucioin | Capa de persecución | `Music` › Chase: masa oscura 2D, persecución final, cacería en el mundo abierto |
| AMBIENTE 3 | Capa de tensión: luz roja buscando, sensor llenándose, cercanía del monstruo. También el temblor previo a la Puerta | `Music` › Tension; `SombraStarGateSequence.rumble` |
| AMBIENTE2 | Capa de la oscuridad que consume el mundo | `Music` › Dread (la activan las cinemáticas) |
| sonido4 | Pisada del monstruo | Extractor del mundo abierto (`step_sound`), `SombraPresence` (pasos tras los muros), secuencia de la Puerta |
| ABRIR O DESBLOQUEAR 2 | Sonido mecánico entre pisadas | Extractor del mundo abierto (`servo_sound`) |
| ABRIR O DESBLOQUEAR | La Puerta de la Estrella se abre | `SombraStarGateSequence.gate_sound` |
| sonidotension1 | Aguijón: empieza una persecución o aparece el monstruo | `Music.sting_chase`; aparición en la secuencia de la Puerta |
| sonidotension2 | Aguijón: te han visto (la amenaza pasa de 0,55) | `Music.sting_spotted` |

Los buses están en `default_bus_layout.tres`: **Music** (base) › **Layers** (capas) y **SFX**. Los
volúmenes máximos, los tiempos de fundido y los aguijones se cambian en el Inspector de
`music_director.tscn`. Cada capa entra y sale con un fundido lineal (de 1,2 a 4 s). La base baja de
forma gradual bajo la persecución: no hay cortes.

## 4. Descartados (por ahora)

| Archivo | Por qué |
| --- | --- |
| interfaz1–4 | Son sonidos de interfaz. El juego casi no tiene menús (solo el de desarrollo, F1); quedan listos para la interfaz |
| SALTO1/2 | En el tutorial 2D, sí servirían para el salto de la sombra. No los cambié porque ese tutorial no se tocaba en lo jugable |
| sonido3 | Pitidos tonales de carácter electrónico: no encajan con la estética del juego |
| ssonido5 | Muy suave y agudo; podría servir para chispas o cristales, pero no hay un evento que lo pida |
| AMBIENTE | Muy bajo (-39 dB RMS) y con fundido de entrada y salida, así que no sirve como bucle. Se podría recortar |

## 5. Lo que falta

- **Voces y susurros de almas grabados de verdad.** El único recurso vocal es externo (ver abajo) y
  es corto. Faltan más variaciones: susurros, llantos y nombres ininteligibles.
- **Pisadas del monstruo con más variaciones.** Ahora hay una sola, con cambios de tono.
- **Respiración del monstruo**, para escenas en silencio.
- **Ambiente propio de la cueva** (goteo y eco).
- **Sonido del portal**, distinto de `portal_open`.
- **Un tema musical para el final.**
- **Stems de la música** (bajo, percusión, pads por separado), para capas sincronizadas. Ahora las
  capas son pistas independientes mezcladas por volumen.

## 6. Recursos externos (todos CC0, dominio público)

| Archivo en el proyecto | Recurso | Autor | Fuente | Licencia |
| --- | --- | --- | --- | --- |
| `assets/audio/external/ghost_moan.mp3` | Ghost Monster Voice Moaning & Growling | qubodup | https://opengameart.org/content/ghost-monster-voice-moaning-growling | CC0 |
| `assets/audio/external/cold_wind.wav` | A Cold Wind | umplix | https://opengameart.org/content/a-cold-wind | CC0 |

- **`ghost_moan`:** gemidos y gruñidos vocales (unas 5 frases). Son las almas dentro del Extractor:
  voces 3D en la masa (`SombraSoulShroud.voices`, a tono 0,72), la capa Souls de la música y los
  pasos de `SombraPresence`.
- **`cold_wind`:** viento sostenido con silbidos. Es el aire del mundo abierto (en bucle).

Ambos se analizaron igual que los demás. También revisé «Dark Cavern Ambient» (Paul Wortmann, CC0),
pero no lo usé: los dos anteriores cubrían lo que faltaba.

Los sonidos sintéticos que se generaron en la iteración anterior para las pisadas del gigante
(`giant_stomp`, `giant_servo`) se **eliminaron**: ahora se usan los archivos del proyecto. Los
sonidos originales del juego (`assets/audio/*.wav`) siguen en uso para la interfaz de juego y los
efectos.
