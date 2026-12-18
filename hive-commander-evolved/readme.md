# Hive Commander Evolved

A Factorio 2.1 mod where you leave your engineer life behind and direct a biter hive. Built on top of a full integration of Hive Mind Reworked and Unit Control.

## How it works

1. Press **Join the Hive** to become the hive director, or **Reject the Hive** to opt out. Both are permanent, so both buttons are two-step: click once to arm, click the red confirm to commit.
2. You receive one **Hatchery** seed and **1000 pollution**. Fly anywhere and pick your ground — the hive feeds on biters born at wild nests inside its 100×100 box. Placement starts a 30-second binding; mine the hive during those seconds to take the seed back.
3. Biters drift in, walk onto the hive, and are absorbed into the network's shared pool. The read-out at the top of the screen shows the pool's pollution; hover to see how many nests feed you and how fast.
4. **Build** by placing items or ghosts. A hive worker — a ground-bound wriggler — walks from the nearest hive or node and grows the structure on arrival. Every build costs pollution; tooltips show costs.
5. **Creep Tumors** extend construction, recruitment, and creep outward. Node count is evolution-gated (exponential curve, uncapped at evolution 0.90).
6. **Evolution Chambers** self-feed Pollution Science Packs from the pool and unlock the hive-only tech tree.
7. Take the fight to the engineer:
   - **Release Pheromones** — a single-shot lure at your position.
   - **Pheromone Vents** — a standing lure, buildable anywhere, dispatches autonomous attack groups.
   - **Hive Supremacy** — anything standing on your creep that isn't hive withers and dies.
8. **Promote Node** converts a node into a second Hatchery — shared storage, a second recruit pole, real redundancy.

## Unit control

The mod fully integrates Unit Control:

- **Alt+H** — selection tool. Drag a box to select your units.
- **Right Click** on the ground — move, attack-move, or attack (game picks the right command by what's under the cursor).
- **Shift+Right Click** — queue commands.
- **Alt+A / Alt+M / Alt+P / Alt+S / Alt+H** — attack-move, move, patrol, stop, hold position.
- **Alt+1..9** — assign the currently selected units to hotkey group N.
- **1..9** — select hotkey group N. Units can belong to multiple groups.
- **Delete** / **Ctrl+Delete** — self-destruct one or all selected units.

The bottom panel shows your current selection with a sprite-button per unit type, plus command buttons.

## Production queue

Spawning Pool and Mutation Altar use a **production queue** instead of instant spawn:

- Clicking a recruitment/upgrade button adds a task to the queue.
- Pollution is spent up front; cancelled tasks refund 100%.
- The queue panel is in the top-left of the screen. Per-task **pause** and **cancel**; global **pause all** and **clear all**.
- **×1..×5 speed** button in the header scales the whole queue. Higher speed = shorter intervals, higher cost, with fair refund on downgrade.

## Pentapods

Three classes from Space Age, each with its own role:

- **Hive Wriggler** — fast melee, cheap, good in numbers.
- **Hive Strafer** — fragile ranged, long range, hits hard.
- **Hive Stomper** — heavy assault boss, huge HP.

## Balance

- **Biters** — tanks: high HP, low damage.
- **Spitters** — artillery: low HP, high damage, longer range.
- **Pentapods** — hybrid: fast wrigglers, ranged strafers, tanky stompers.

All unit stats are absolute (not multiplier-based) for predictable scaling.

## Fog of war

Hive memory accumulates as your units and buildings scout the world — exactly like an engineer's chart. Nothing is auto-cleared. Your camera is tethered to the nearest hive presence within 96 tiles; getting too far pulls you back gently.

When you place your first hive, the entire map is uncharted once to clear any god-mode scouting you did before joining.

## Demolition

Two ways to tear down hive buildings:

1. **GUI button** — open the building (barracks, altar, lab, chemical hive, hive node) and click **Demolish**. Returns 50% of the base cost.
2. **Alt+Right Click** a hive building with a biter selected — the nearest selected biter walks to it and tears it down on arrival. Same 50% refund.

The anchor Hatchery itself cannot be demolished — it is permanent.

## The forbidden zone

Human territory repels the director: chunks near engineer structures are closed to you unless something of the hive — a biter, a worker, a building — stands near. Before your first hive exists you may scout freely. Violations teleport you back.

## Research

All hive research runs on Pollution Science Packs. Hive Spawners (auto: first hive) and Evolution Chambers (auto: first creep) unlock from gameplay; worm tiers, Hive Supremacy, Pheromone Vent, Attack Group Size (infinite, +2 per level), Attraction Reach (infinite, +10% recruit radius per level), and Phase 2 unit upgrades (Swarm Fury, Fast Legs, Regeneration, Caustic Saliva) are researched in the lab. The vanilla tree is hidden.

All 16 hive technologies use custom icons shipped with the mod.

## Buildings

| Item | Cost (pollution) | Notes |
|---|---|---|
| Hatchery | free | One seed per player, permanent after 30-second binding |
| Creep Tumor | 100 | Extends network; 50×50 box; evolution-gated count |
| Evolution Chamber | 150 | Research, self-feeds science packs |
| Chemical Hive | 150 | Converts 5 pollution → 1 Pollution Science Pack |
| Spawning Pool | 500 | Recruitment of biters / spitters / pentapods |
| Mutation Altar | 1000 | Unit upgrades (tier-to-tier) |
| Pheromone Vent | free | Autonomous attack-group dispatch |
| Biter / Spitter Spawner | 500 | Enemy-force spawners after the build-time swap |
| Worms (small / medium / big / behemoth) | 200 / 350 / 600 / 1000 | Tier-gated defences |

## Credits

- **Hive Commander** by Deablo — the mod this is a fork of.
- **Hive Mind Reworked** — original mod, on which this build is based.
- **Unit Control** by Klonan — full unit management integration.
- **Space Age** by Wube — pentapod assets.

## Links

- `/hm-help` — in-game summary at any time.
- **Tips and tricks** window — Hive Mind Reworked section with pages that unlock as you play.