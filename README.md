# Sandstrider: Crossing of Vhar

Ride a giant sandworm 2.3 km across a procedural desert to the green beacon.

## Launch
1. Install [Godot 4.4](https://godotengine.org/download) or newer (standard build, not .NET).
2. In the Project Manager choose **Import**, select `project.godot`, then press **F5**.

Or from a terminal in this folder: `godot --path .`

## Controls
| Input | Action |
|---|---|
| W / S | Accelerate / brake (the worm drifts slowly with neither held) |
| A / D | Steer |
| Mouse | Camera and aim (re-centres after 2.5 s) |
| Left click (hold) | Fire energy bolts (6 energy each) |
| Shift | Speed boost, 2.5 s (25 energy) |
| Space | Leap over rocks and ruin walls |
| Esc | Pause / resume |

Put a raider near the crosshair to lock on. Bolts then home in.

## Rules
- Hitting rock at speed or taking raider fire costs health. Tall pillars and canyon walls cannot be leapt.
- Three blue checkpoints heal you and let you continue after a game over. **Restart** builds a new desert.
- Raiders return 10 s after being destroyed.

| Power-up (beam colour) | Effect |
|---|---|
| Yellow | 6 s free speed boost |
| Blue | 8 s shield |
| Purple | Full energy |
| Green | +40 health |
| Red-orange | 15 s of longer weapon range |

## Layout
`scenes/` holds the entry scene and entity scenes. `scripts/` holds `main` (game flow), `world` (terrain and obstacles),
`worm`, `camera_rig`, `npc`, `projectile`, `powerup`, `hud`, `minimap` and `util`.
All meshes, materials and shaders are generated in code. There is no audio.

## Test
`godot --headless --import` (first time only), then `godot --headless --fixed-fps 60 -s tests/smoke_test.gd`
