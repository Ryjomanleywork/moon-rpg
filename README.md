# Moon RPG

A low-poly space RPG prototype in Godot 4.7.2.

![The first colonist in the lunar test scene](docs/colonist-on-moon.png)

## Step 1.4.2 · Click to move

Open `project.godot` in Godot and press **F5**. **Left-click the ground** to move to that spot at the usual WASD speed. Click again to change course. You can turn or zoom the camera on the way.

Press any **WASD** key to cancel the destination and steer immediately. Releasing the key stops the colonist where they are.

The colonist travels in a straight line over the terrain. Rocks are still passable and the pose is static.

## Step 1.4.1 · Free WASD movement

Hold **WASD** to move relative to the camera. Try holding **W** while turning with **Q** or **E**. Movement speed is three world units per second, including on diagonals.

Release the keys to stop exactly where you are. Tap a direction to make small adjustments.

The colonist follows the crater slopes and stops at the map edges.

## Step 1.3 · Space colonist

The colonist wears a faded navy jumpsuit, black gloves and work boots. Use the orbit camera to check the silhouette and proportions.

![Three views of the colonist in neutral studio lighting](docs/colonist.png)

The [Blender source](art/colonist.blend) has 17 individually editable parts. Godot uses the [GLB export](characters/colonist.glb) with its origin between the boots. You can run the game without Blender installed.

## Step 1.2 · Camera controls

The camera follows and orbits the colonist. Hold either rotation key to sweep around the landscape and release it to stop at any angle.

| Control | Action |
| --- | --- |
| Q / E | Turn left / right |
| Right or middle mouse drag | Drag sideways to turn or vertically to tilt |
| Option + left drag on Mac | Turn and tilt with a trackpad |
| Mouse wheel or two-finger scroll | Zoom in and out |

## Step 1.1 · Moon terrain and lighting

![The original lunar plain with two shallow craters and three boulders](docs/moon.png)

The ground spans 32 × 32 world units. The terrain and rocks use fixed seeds so the layout stays the same each time you open the scene.

To inspect the lighting or framing, open [moon/moon.tscn](moon/moon.tscn) and select **Sun** or **CameraRig → InspectionCamera**.
