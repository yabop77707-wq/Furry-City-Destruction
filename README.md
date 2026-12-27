# Furry City Destruction

A third-person 3D giant-furry city-smashing prototype made with Godot 4.

## Current prototype
- Procedurally generated miniature city.
- Giant stylized fox character built from 3D primitives, now wearing oversized yellow rubber boots.
- 36 abandoned cars scattered around the map, built from 3D parts.
- Stomped cars flatten into wreckage and throw physics debris; each car is worth 250 points.
- Third-person follow camera.
- Walk/run controls and stomp attack.
- Buildings collapse into simple physics debris; cars can be crushed by a nearby stomp.
- Touch controls: drag on the left side to move; tap the right side to stomp.

## Run
1. Install Godot 4.2 or newer.
2. Import this repository's `project.godot`.
3. Press Play (F6/F5).

## Desktop controls
- WASD / arrow keys: move.
- Shift: run.
- Space: stomp.

## Android
The project uses the Godot GL Compatibility renderer for broad mobile support. Open it in Godot 4, install Android build templates, configure the Android SDK/JDK in Editor Settings, then export an APK.

This is an early playable prototype. Car and character models are assembled from 3D primitives; richer art, animations, audio and optimization are planned for later milestones.
