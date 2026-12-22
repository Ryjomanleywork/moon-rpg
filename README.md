# Moon RPG

A low-poly space RPG prototype in Godot 4.7.2.

![A lunar plain with two shallow craters and three boulders beneath a black starfield](docs/moon.png)

## Step 1.1 · Moon terrain and lighting

Open `project.godot` in Godot and press **F5** to see the scene through the fixed inspection camera. This first pass is a visual study. There are no controls or player character yet.

The ground spans 32 × 32 units, with one unit reserved for each future tile. The triangular surface and crater rims are independent of that grid. The terrain and rocks use fixed seeds so the layout stays the same each time you open the scene.

To inspect the lighting or framing, open [moon/moon.tscn](moon/moon.tscn) and select **Sun** or **InspectionCamera**.
