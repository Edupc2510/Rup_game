# Protagonista 2D (prueba 2.5D)

El muñeco-conejo de `assets/main_character.glb` redibujado como marioneta 2D por recortes
(*cut-out*), para probar un protagonista 2D en un mundo 3D. Todo está dibujado con código
(Canvas 2D), así que se puede retocar y regenerar sin un programa de dibujo.

## Qué hay

| Archivo | Para qué |
| --- | --- |
| `tools/sprite2d/protagonist_puppet.html` | La marioneta: piezas, paleta, poses y animaciones. Ábrelo en Chrome/Edge para ver todas las animaciones en bucle |
| `tools/sprite2d/render_protagonist.ps1` | Exporta los fotogramas PNG (Chrome/Edge headless) |
| `tools/build_protagonist_sprites.gd` | Crea `assets/characters/protagonist_2d/protagonist_frames.tres` (SpriteFrames) |
| `tools/capture_protagonist_2d.gd` | Capturas dentro del juego en `artifacts/protagonist_2d/` (necesita GPU) |
| `scenes/characters/protagonist_visual.tscn` | Visual del protagonista, ahora en 2D |
| `scenes/characters/protagonist_visual_3d.tscn` | La versión 3D anterior, para comparar |

## Animaciones (fotogramas de 512×512, pies en y = 492)

| Animación | Vistas | Fotogramas | FPS | Uso |
| --- | --- | --- | --- | --- |
| `idle_*` | down, up, left, right | 8 | 7 | Cuerpo quieto (respira, orejas y farol se mecen) |
| `walk_*` | down, up, left, right | 8 | 12 | Cuerpo caminando |
| `push_*` | down, up, left, right | 8 | 8 | Cuerpo empujando cajas o farolas |
| `jump_*` | left, right | 4 | 12 | Sombra saltando (sin bucle) |
| `fall_*` | left, right | 4 | 10 | Sombra cayendo (orejas al viento) |

`left` y `right` no son espejos: mirando a la derecha se ven el botón y el bolso; mirando a la
izquierda, el ojo cosido en X y el farol en la mano cercana.

## Regenerar después de editar la marioneta

```powershell
powershell -ExecutionPolicy Bypass -File tools\sprite2d\render_protagonist.ps1
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/build_protagonist_sprites.gd
```

Los `.import` de los fotogramas tienen los *mipmaps* activados (el sprite se ve reducido en 3D y sin
ellos parpadea). Si se añaden animaciones nuevas, activa *Mipmaps > Generate* en su importación.

## Cómo funciona en el juego

- `SombraCharacterVisual` (modo SPRITES) usa un `AnimatedSprite3D` que gira solo en Y hacia la
  cámara, recibe la luz de la escena y proyecta sombra en el suelo. Elige `estado_dirección`
  según el movimiento relativo a la cámara.
- La **sombra jugable** usa los mismos fotogramas de perfil, pegados a la pared (sin billboard)
  con `shaders/shadow_silhouette.gdshader`: el contorno sale del alfa del fotograma, así que
  sigue apareciendo solo dentro de la luz. `update_side_motion()` elige correr, saltar o caer.
- Tamaño: `pixel_size = 0.00267` (1,15 m de alto, como el GLB) y `sprite_offset = (0, 236)`
  pone los pies en el origen.
- **Volver al 3D:** en `protagonist_visual.tscn`, vacía `sprite_frames` en el Inspector (o
  instancia `protagonist_visual_3d.tscn`). La jugabilidad no cambia.
