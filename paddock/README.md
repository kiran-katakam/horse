# Rowan

Rowan is a standalone Godot 4.7.2 riding game for macOS. Extract the ZIP and move Rowan.app into Applications. It runs offline. The local macOS build is ad hoc signed, so macOS may ask for approval under System Settings → Privacy & Security. The Apple silicon target requires macOS 13 or later.

## Ride

Hold **W** to start down the trail. Aim between the posts of a red and white obstacle, then press **Space** about half a second before reaching the rail. At full gallop that means roughly six metres. The marker at the top points toward an uncleared jump. The map contains ten.

| Input | Action |
| --- | --- |
| W, A, S, D or arrow keys | Go forward, turn left, brake and back up, turn right |
| Shift + W | Accelerate through canter into gallop |
| Control + W | Walk |
| Space | Jump |
| C | Cycle through follow, saddle and trackside views |
| Drag, pinch or scroll | Look around or zoom |
| Double-click | Reset camera |
| N | Generate a new map |
| B, L | Bookmark the current map or load the last bookmark |
| R | Return to the start of the current map |
| Esc | Pause and show all controls |
| F, H, M | Full screen, hide the display, mute |

The bookmark stores one map seed on this Mac. A new bookmark replaces it. The jumps and distance counter reset on loading a map. External views show the horse with tack. The saddle camera represents the rider's viewpoint.

## Development

Open `paddock/project.godot` and press F5. The project uses Godot's Forward+ renderer with Metal on macOS. The rig uses a fixed 90 Hz simulation, hoof targets and inverse kinematics. The ground, trees and jumps are generated from the seed. The renderer culls terrain tiles and switches distant trees to simpler meshes. It adjusts the 3D resolution separately from the interface.

With the Godot 4.7.2 editor and matching export templates, run the following from the repository root.

```sh
godot --headless --path paddock --import
godot --headless --path paddock --script "$PWD/sculpt/check_ride.gd"
godot --headless --path paddock --export-release "Rowan macOS" "$PWD/Rowan-macOS.zip"
```

The baked horse, bridle and groom are in `paddock/art`. The following optional workflow regenerates those assets from the anatomical cross sections, skin weights and strand curves. It uses Python 3.12 with NumPy, SciPy, scikit-image, trimesh and fast-simplification.

```sh
python3 sculpt/anatomy.py
python3 sculpt/finish.py
godot --headless --path paddock --script "$PWD/sculpt/resources.gd"
```

The pasture material uses a generated ground texture. The terrain geometry, canopy cutouts, sky, coat shading, hoof sounds and wind are procedural. Godot and Open Sans license notices are in `art`.
