# Moon RPG

A low-poly space RPG prototype in Godot 4.7.2.

![The first colonist in the lunar test scene](docs/colonist-on-moon.png)

## Step 1.3 · Space colonist

The colonist stands at the center of the moon in a faded navy jumpsuit, black gloves and work boots. Use the orbit camera to check the silhouette and proportions. This is a static model. Walking, animations and equipment are still to come.

![Three views of the colonist in neutral studio lighting](docs/colonist.png)

The [Blender source](art/colonist.blend) has 17 individually editable parts. Godot uses the [GLB export](characters/colonist.glb) with its origin between the boots. You can run the game without Blender installed.

## Step 1.2 · Camera controls

Open `project.godot` in Godot and press **F5**. The camera orbits the center of the moon. Hold either rotation key to sweep around the landscape and release it to stop at any angle.

| Control | Action |
| --- | --- |
| Q / E | Turn left / right |
| Right or middle mouse drag | Drag sideways to turn or vertically to tilt |
| Option + left drag on Mac | Turn and tilt with a trackpad |
| Mouse wheel or two-finger scroll | Zoom in and out |

WASD and ordinary left and right clicks are reserved for later steps.

## Step 1.1 · Moon terrain and lighting

![The original lunar plain with two shallow craters and three boulders](docs/moon.png)

The ground spans 32 × 32 units, with one unit reserved for each future tile. The triangular surface and crater rims are independent of that grid. The terrain and rocks use fixed seeds so the layout stays the same each time you open the scene.

To inspect the lighting or framing, open [moon/moon.tscn](moon/moon.tscn) and select **Sun** or **CameraRig → InspectionCamera**.
