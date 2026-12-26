# Astro Void

A low-poly space RPG prototype in Godot 4.7.2.

## Step 1.9 · Cargo Depot and Relay repairs

![HOOT & PYLE'S and the Cargo Depot on either side of the communications relay](docs/outpost.png)

Follow the trail lights through the broken ridges to the western settlement. Look for the communications dish above the cargo stacks between the two buildings.

### Personal storage

Click the blue **Cargo Depot** sign or entrance, then the lit yellow hatch inside. Choose **1**, **5**, **10** or **All**. Click a Space Pack slot to deposit from that stack, or click a [storage row](docs/depot.png) to withdraw. Right-click or Control-click to choose a quantity for one transfer.

Each pilot has a private locker for ore, bars and spare Impact Alloy pickaxes. Each withdrawn pickaxe needs a free pack slot. Your equipped tool and starter pickaxe stay with you.

### HOOT's first job

1. Visit HOOT next door. Choose **Jobs** and accept [Relay repairs](docs/relay-repairs.png).
2. Carry **4 lunar bars** and **2 meteoric iron bars**. The tracker counts bars in both Space Pack bays. Withdraw any bars you need from storage.
3. Return to HOOT, open **Jobs** and click **Deliver bars** to hand over the shipment for **125 credits**. Each pilot can earn this reward once.

The server saves locker contents and job progress separately for each pilot. HOOT's shop stock remains shared.

## Step 1.8 · Crater mine, minimap and sprint

![Sprinting past lunar ore and meteoric iron with the refinery selected on the minimap](docs/crater-mine.png)

The landing region spans **234 × 288 world units**. Crossing it takes about 78 seconds east to west or 96 seconds north to south on foot. Allow 15–29 seconds to walk between the main stops on the mining and crafting route. The shop and depot are a short walk apart. Follow the trails around the central basin or cut across open ground.

| Control | Action |
| --- | --- |
| Click the minimap | Walk to the selected ground. A dashed line shows the route. |
| Click a landmark icon | Head for the mine, shop, depot, refinery or workbench. Icons on the rim point toward distant stops. |
| Click the compass | Turn the camera back to north. The map follows the camera as it rotates. |
| + / − or scroll over the map | Change map scale independently of the camera. |
| Click **Sprint** or hold **Shift** | Double movement speed on foot or along a clicked route. Gold means active. Sprint is unlimited for this playtest. |

The white dot marks your position. A second pilot appears in mint green. The five blue deposits give lunar ore and the five rust-red deposits give meteoric iron at Mining level 2. Grey dots indicate empty rocks. Each rock has its own hidden yield and refill timer shared across pilots.

![Trails around the basin joining the western settlement, refinery in the northeast, workbench in the east and crater mine in the south](docs/lunar-trails.png)

## Step 1.7.1 · Trade

### HOOT & PYLE'S

Click the sign or lit entrance of the teal shop to walk inside. Left-click **HOOT** behind the counter, or right-click him and choose **Trade**.

![HOOT's shared stock and the pilot's Space Pack](docs/hoot.png)

The shop opens in **Value** mode. Click an item in the shop to see what it costs or in either Space Pack bay to see what HOOT pays.

Select **1**, **5**, **10** or **50**, then click stock to buy or cargo to sell. Hover over an item to preview the quantity and total. Each click trades up to the selected amount, limited by available stock or cargo. Sales start in the clicked slot and can draw matching items from both bays. A purchase requires enough credits and space for the displayed quantity.

Right-click or Control-click an item for a one-time trade, a price check or **Examine**. Press **Esc**, close the shop or walk away to finish. A previously folded Space Pack folds again.

| Item | Buy from HOOT | Sell to HOOT | Opening stock |
| --- | ---: | ---: | ---: |
| Impact Alloy pickaxe | 125 cr | 100 cr | 2 |
| Lunar ore | 5 cr | 3 cr | 12 |
| Meteoric iron | 8 cr | 5 cr | 8 |
| Lunar bar | 12 cr | 8 cr | 6 |
| Meteoric iron bar | 20 cr | 14 cr | 4 |

Your current tool and starter pickaxe stay protected. Each pilot starts with zero credits and can see their balance above the open Space Pack. Credits take no slots. Buying a pickaxe still requires a free slot per copy and Mining level 3 to equip it.

Both pilots trade from the same stock. Goods you sell become available for either pilot to buy at the listed price while supplies last. The server saves the stock, wallet and pack together after each trade. Reopening the game preserves sold-out items.

## Step 1.6.1 · Fabrication XP

Every Impact Alloy pickaxe you make at the outdoor workbench earns **25 Fabrication XP**, including spares. The recipe shows its XP reward. The hammer tracker shows your Fabrication level and progress while you use the bench.

| Fabrication level | Total XP | Pickaxes crafted |
| --- | ---: | ---: |
| 1 | 0 | 0 |
| 2 | 50 | 2 |
| 3 | 150 | 6 |

Each pilot starts at Level 1 with zero Fabrication XP. The server saves the tool, materials spent and XP together. Picking up or equipping a tool gives no XP. The Impact Alloy recipe still requires Mining level 3 and is available from Fabrication level 1.

## Step 1.6 · Fabricate a pickaxe

Look east of the blue lunar ore rock for the freestanding workbench with a blue task light and gold clamps. Click it to walk over and see the recipe. At **Mining level 3**, select **Craft pickaxe** to turn **4 lunar bars and 3 meteoric iron bars** into an Impact Alloy pickaxe. Mining the eight lunar ore and six meteoric iron yourself earns 170 XP, enough to unlock the recipe.

The new pickaxe goes into your Space Pack. Click it or right-click and choose **Equip**. The old pickaxe takes its place in the same slot. The strip above the open pack shows the active tool. Switching tools stops mining, so click the rock again to start a new swing.

| Pickaxe | Mining level | Time per swing |
| --- | ---: | ---: |
| Lunar | 1 | 1.50 s |
| Impact Alloy | 3 | 1.25 s |

You can craft another Impact Alloy pickaxe while carrying or using one. Each copy takes one slot. Right-click a crafted pickaxe and choose **Drop**, or drag it out of the pack. Any nearby pilot can click it to pick it up. Mining level 3 is required to equip it. Your starter Lunar pickaxe always stays with you. The server saves your tools and other pilots can see which one you use.

## Step 1.5.1 · Refining

Enter the refinery and click the glowing furnace opening. Your pilot walks to the loading edge. You can also click the rollers on either side. Choose a recipe to make one bar every two seconds until you run out of ore or pack space.

| Refining level | Ore per bar | Output | Refining XP |
| --- | --- | --- | ---: |
| 1 | 2 lunar ore | 1 lunar bar | 15 |
| 2 | 2 meteoric iron | 1 meteoric iron bar | 25 |

Refining has its own XP. Four lunar bars take you past the 50 XP needed for Level 2. Click **Stop** to change recipes. Walk away or press **Esc** to leave the furnace. The server spends ore and saves the bar and XP together when each cycle finishes. Leaving partway through a cycle costs nothing. Refining stops when you disconnect.

## Step 1.5 · Walk-in lunar refinery

| Exterior | Interior |
| --- | --- |
| ![Refinery entrance and exhaust stacks](docs/refinery.png) | ![The roof cutaway and furnace floor](docs/refinery-floor.png) |

Follow the furnace icon northeast from the mine to the three exhaust stacks. Scroll out to frame the whole building. Click the **REFINERY** sign, doorway or striped entrance to walk in. You can also walk through using WASD.

The roof lifts out of view as you enter. The near walls lower when you rotate the camera. The furnace stays in place even when it blocks your view of your pilot. Click the marked threshold to leave. Both pilots share the same room and can return to their saved positions inside.

## Step 1.4.15 · Meteoric iron

Mine five pieces of lunar ore to reach **Mining Level 2** at 50 XP. Look for the wide rock with rust-red seams by the large crater, west of the blue-gray lunar rock. Left-click it to mine **meteoric iron** for **15 XP per piece** at the usual swing speed. At Level 1, clicking it tells you the requirement without moving your pilot.

Both pilots share each deposit. Each rock refills independently 15 seconds after it runs out. Iron and lunar ore have distinct icons, stacks and ground piles. Drag one ore onto the other in the Space Pack to swap their slots. The folded pack shows the total of the most recently collected ore across both bays.

## Step 1.4.14 · Mining XP

Mining a piece of lunar ore earns **10 XP**. A cyan number rises above your pilot when the server confirms a hit. The upper-right tracker shows your Mining level, lifetime XP and how much more you need. The bar fills for the current level, flashes gold when you level up and fades away four seconds after you stop mining.

| Mining level | Total XP | Pieces if mining only lunar ore |
| --- | ---: | ---: |
| 1 | 0 | 0 |
| 2 | 50 | 5 |
| 3 | 150 | 15 |
| 4 | 320 | 32 |
| 5 | 580 | 58 |

Each pilot starts at Level 1 and keeps any existing ore. XP stays with the miner even if another player picks up the ore. The server saves XP with each ore reward. Mining levels unlock materials and tools. Your equipped pickaxe determines swing speed.

## Step 1.4.13 · Local multiplayer and character saves

On Mac, press **F5** in Godot to play one pilot. To start two together, close existing game windows and double-click [Play Together.command](Play%20Together.command) in Finder. Click the window you want to control. The other pilot has a blue name above their head.

Both pilots can walk, mine the same vein and pick up each other's dropped ore. A single piece goes to one pilot. The server remembers each character's exact Space Pack slots, preferred stack for each ore, active bay, folded state, position and facing. Each character comes back idle. Loose ore and each vein's refill time also survive a restart.

### Running the test world

The launcher uses Godot in Applications and `/usr/bin/python3` with the Python standard library. The first game starts [the local server](server/world.py) on `127.0.0.1:43861`. It exits after 15 seconds with no players. To launch a second pilot alongside an existing F5 session, run this from the project folder.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --pilot=2
```

The server awards ore, verifies interaction distance and commits transfers to SQLite before confirming them. It saves movement every second and on disconnect. For a backup, close both games, wait for the server to stop and copy the entire `~/Library/Application Support/Godot/app_userdata/Astro Void/` folder. Keep the private `pilot-*.key` files with the `server/` folder. The server also snapshots the previous database as `world.sqlite3.bak` on startup.

This is a development world for one Mac. Movement and rock collision still run in Godot with server checks for position, speed and reach. Public hosting, online account authentication and large-scale multiplayer remain future work. Keep the server on loopback. To test the server with temporary databases, run `python3 -B -m unittest discover -s server -v`.

## Step 1.4.12 · Split, merge and drop stacks

Each bay has one continuous grid of 20 slots. Hold the left mouse button to drag a stack. Move over the other bay's tab to open it, or release on that tab to use its first free slot.

- **Split** by right-clicking an empty slot or matching stack while dragging. Each right-click puts one piece in that slot. Release there to leave the rest in its original slot, or keep dragging the remainder elsewhere.
- **Merge** by dragging one stack onto another of the same kind and releasing the left button.
- **Drop** the held stack by releasing over the game world. Left-click the ore by your boots to pick it up. Nearby drops of the same ore share a pile.
- **Cancel** with Esc. Pieces already placed stay where you put them.

Right-click or Control-click a stack without dragging to **Examine**, **Drop one**, or **Drop all**. These actions apply only to that stack.

## Step 1.4.10 · Left-click mining

Left-click the tall blue-gray ore rock to mine it. A red X flashes where you click. Clicking again leaves the current swing running. Clicking an empty vein shows a message without moving the colonist. Right-click still opens the options menu.

## Step 1.4.9 · Space Pack

Click **Bay A** or **Bay B** in the bottom-right Space Pack. The first piece of lunar ore goes into the selected drawer if it has space. Later hits add to the original stack wherever it is. If you remove it, new ore goes to the first remaining stack. The gold number on each stack shows its quantity and the footer counts occupied slots across both drawers.

Click the **Space Pack** header to fold it down to the latest pickup and its quantity. Click the pack icon to reopen the same drawer. Mining continues while you switch drawers or fold the pack.

## Step 1.4.8 · Continuous mining

Right-click the tall blue-gray rock to the right of the starting position and choose **Mine rock** once. The colonist walks over and keeps swinging until the vein is empty. The open blue ring above the rock fills toward the next strike and flashes gold on impact. Each hit releases blue chips and confirms one piece of lunar ore in the bottom-left corner.

Each fresh vein has a hidden, variable yield. Once the rock turns gray, mining stops and **Mine rock** is disabled until the vein returns 15 seconds later.

Press **WASD** or click a destination to stop. Completed hits count and the vein retains its remaining ore. You can rotate the camera or choose **Examine rock** without interrupting mining.

## Step 1.4.6 · Examine a rock

Open `project.godot` in Godot and press **F5**. Right-click the tall blue-gray rock on the right of the starting view, then select **Examine rock**. A red X confirms the action. The description appears immediately in the bottom-left corner for four seconds, even if the colonist is walking somewhere else.

**Walk here** takes the colonist to the rock without mining. Choose **Cancel**, press **Esc**, or move the pointer away to dismiss the menu. Hovering alone shows no popup. Right-drag still rotates the camera.

## Step 1.4.5 · Click feedback

Left-click the ground to move. A sky-blue X expands and breaks into four tips over 0.4 seconds. It stays where you clicked on the screen as the camera moves. Click again to restart the animation at the new point. Pressing **WASD** clears the X and cancels the route.

## Step 1.4.4 · Rock collision and pathfinding

Tilt the camera to look down from above and click visible ground beyond a boulder. The colonist walks around it to reach the spot you chose. Clicking a rock without a vein selects the nearest accessible edge.

With **WASD**, walk straight into a rock to stop, or approach at an angle to slide along its side. Pressing a movement key cancels the entire click route.

The three rocks share the same collision and routing rules. At scene startup, the game projects their meshes onto the ground and leaves room for the colonist around each outline. It connects corners with clear lines of sight for A* pathfinding. Movement stays continuous and tile-free.

## Step 1.4.3 · Walking animation

Zoom in and walk across the screen with **A** or **D**. Try clicking a destination, then steering with **WASD** mid-stride. Both controls share the same walk cycle. When movement stops, the colonist returns to the original standing pose.

The [Blender source](art/colonist.blend) contains a 16-bone rig with `Walk-loop` and `Mine` actions. Two steps cover two world units in 40 frames at 60 fps. Godot imports the walk as `Walk` and the standing pose as `RESET`.

## Step 1.4.2 · Click to move

**Left-click the ground** to move to that spot at the usual WASD speed. Click again to change course. You can turn or zoom the camera on the way.

Press any **WASD** key to cancel the destination and steer immediately. Releasing the key stops the colonist where they are.

## Step 1.4.1 · Free WASD movement

Hold **WASD** to move relative to the camera. Try holding **W** while turning with **Q** or **E**. Movement speed is three world units per second, including on diagonals.

Release the keys to stop exactly where you are. Tap a direction to make small adjustments.

The colonist follows the crater slopes and stops at the map edges.

## Step 1.3 · Space colonist

The colonist wears a faded navy jumpsuit, black gloves and work boots. Use the orbit camera to check the silhouette and proportions.

![Three views of the colonist in neutral studio lighting](docs/colonist.png)

The [Blender source](art/colonist.blend) has 17 individually editable character parts and a separate pick. Godot uses the [GLB export](characters/colonist.glb) with its origin between the boots. You can run the game without Blender installed.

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

The original plain measured 32 × 32 units. The terrain and rocks use fixed seeds so the layout stays the same each time you open the scene.

To inspect the lighting or framing, open [moon/moon.tscn](moon/moon.tscn) and select **Sun** or **CameraRig → InspectionCamera**.

## Credits

[Jersey 10](https://github.com/google/fonts/tree/main/ofl/jersey10) by the Soft Type Project Authors is included under the [SIL Open Font License 1.1](fonts/OFL.txt).
