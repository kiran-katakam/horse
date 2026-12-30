# Equus for macOS

Unzip the release, move **Equus.app** to Applications, and open it. The universal app includes the engine and all assets. It runs offline on Apple silicon and Intel Macs. The local build is ad hoc signed and has no Apple notarization. macOS may ask for approval under **System Settings → Privacy & Security** after the first launch attempt.

## Controls

| Action | Input |
| --- | --- |
| Look around the horse | Drag or use the arrow keys |
| Zoom toward a detail | Pinch or scroll over it |
| Pan when zoomed in | Shift-drag or right-drag |
| Reset the view | Double-click or press R |
| Get the horse's attention | Click in the scene or press C |
| Switch between idle, walk, trot and gallop | 1, 2, 3, 4 |
| Change coat | Select a swatch in the lower left |
| Pause or resume | Space |
| Cycle through full, half and quarter speed | S |
| Toggle wind and hoof sounds | M |
| Toggle full screen or hide the controls | F or H |
| Show the controls guide | ? |

## Run the project

Open `project.godot` with Godot 4.7.2 and press F5. The project targets Metal on macOS. The animated mesh, strand geometry and textures are included here.

To build from a terminal, install the matching Godot export templates and run these commands in this directory with `godot` on your path.

```sh
godot --headless --path . --import
godot --headless --path . --export-release macOS "$HOME/Equus-macOS.zip"
```

The horse uses a 21-bone rig and a procedural gait cycle. The legs use inverse kinematics to follow the hoof paths. The meadow is a parallax backdrop. The horse moves in place so you can study its stride from different angles.

In the full repository, run `godot --headless --path native --script "$PWD/tools/check_native.gd"` from the repository root after importing the project to check the controls, gait transitions and hoof paths.

In the full repository, you can regenerate the mesh resources from the original sculpt and strand generator. Run `npm ci` and then `node tools/bake-native.mjs` from the repository root. This step is only needed after changing those assets.

The engine and font licenses are in `assets/*-LICENSE.txt`.
