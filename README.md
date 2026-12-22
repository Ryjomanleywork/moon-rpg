# Moon RPG

A low-poly space RPG prototype in Godot 4.7.2.

![A lunar plain with two shallow craters and three boulders beneath a black starfield](docs/moon.png)

## Step 1.2 · Camera controls

Open `project.godot` in Godot and press **F5**. The camera orbits the center of the moon. Hold either rotation key to sweep around the landscape and release it to stop at any angle.

| Control | Action |
| --- | --- |
| Q / E | Turn left / right |
| Right or middle mouse drag | Drag sideways to turn or vertically to tilt |
| Option + left drag on Mac | Turn and tilt with a trackpad |
| Mouse wheel or two-finger scroll | Zoom in and out |

The player and movement are still to come. WASD and ordinary left and right clicks are reserved for later steps.

## Step 1.1 · Moon terrain and lighting

The ground spans 32 × 32 units, with one unit reserved for each future tile. The triangular surface and crater rims are independent of that grid. The terrain and rocks use fixed seeds so the layout stays the same each time you open the scene.

To inspect the lighting or framing, open [moon/moon.tscn](moon/moon.tscn) and select **Sun** or **CameraRig → InspectionCamera**.
