# Archivo

Contenido que ya no forma parte del juego, conservado como referencia. Nada de la partida actual
depende de estos archivos (comprobado en la iteración 9). Se pueden abrir en Godot.

| Contenido | Qué es | Por qué se archivó |
| --- | --- | --- |
| `shadow_tutorial_3d/s1_shadow_tutorial_3d.tscn` | Primera versión del tutorial de sombra en 3D | La partida usa el tutorial 2D (`s1_shadow_tutorial.tscn`) |
| `shadow_tutorial_3d/scripts/` | Su controlador y piezas (`SombraRunner*`) | Solo los usaba ese tutorial |
| `shadow_tutorial_3d/library/Runner/` | Cajas, faroles, palancas y marcadores 3D de ese tutorial | Solo los usaba ese tutorial |
| `shadow_tutorial_3d/library/Enemy/extractor_silhouette.tscn` | Silueta 3D del monstruo de ese tutorial | El 2D usa `Runner2D/extractor_silhouette_2d.tscn` |
| `main_root_duplicate.tscn` | Copia antigua de `scenes/main.tscn` en la raíz del proyecto | Ninguna escena, prueba ni ajuste la usaba |

Las herramientas de autoría (`tools/build_levels.gd`, `tools/build_library.gd`) apuntan ya a estas
rutas, por si alguna vez se regeneran.
