# Hive Commander Evolved

A Factorio 2.1 mod where you leave your engineer life behind and direct a biter hive. Built on top of a full integration of Hive Mind Reworked and Unit Control.

## How it works

1. Press **Join the Hive** to become the hive director, or **Reject the Hive** to opt out. Both are permanent, so both buttons are two-step: click once to arm, click the red confirm to commit.
2. You receive one **Hatchery** seed and **400 minerals**. Fly anywhere and pick your ground: plant it beside ore, with a gas vent (crude oil or any other fluid patch) close by. Placement starts a 30-second binding; mine the hive during those seconds to take the seed back.
3. The finished Hatchery hatches **4 drones**. Drones gather **minerals** from any ore within 40 tiles, and never use the ore up. The read-outs at the top of the screen show minerals, gas and drones; hover for income.
4. Click the Hatchery to hatch more drones (75 minerals each) or move them between minerals and gas. A Hatchery supports **16 mineral drones**; more than that add nothing.
5. Grow an **Extractor** on a gas vent and move up to **3 drones** to it for **gas**. Gas pays for research and advanced units.
6. **Build** by placing items or ghosts. A hive worker walks from the nearest Hatchery or Creep Tumor and grows the structure on arrival. Tooltips show costs.
7. **Creep Tumors** extend construction and creep outward. Their number is gated by enemy evolution, and **Spore Blooms** push evolution up.
8. **Evolution Chambers** buy their own science packs with gas while they research the hive-only tech tree.
9. **Promote Node** converts a Creep Tumor into a second Hatchery: 16 more mineral drones, and real redundancy.

## Unit control

The mod fully integrates Unit Control:

- **Alt+H** — selection tool. Drag a box to select your units.
- **Right Click** on the ground — move, attack-move, or attack (game picks the right command by what's under the cursor).
- **Shift+Right Click** — queue commands.
- **Alt+A / Alt+M / Alt+P / Alt+S / Alt+H** — attack-move, move, patrol, stop, hold position.
- **Ctrl+1..9** — assign the currently selected units to hotkey group N.
- **Alt+1..9** — select hotkey group N. Units can belong to multiple groups.
- **Delete** / **Ctrl+Delete** — self-destruct one or all selected units.

The bottom panel shows your current selection with a sprite-button per unit type, plus command buttons.

## Production queue

Spawning Pool and Mutation Altar use a **production queue** instead of instant spawn:

- Clicking a recruitment/upgrade button adds a task to the queue.
- Minerals and gas are spent up front; cancelled tasks refund 100%.
- The queue panel is in the top-left of the screen. Per-task **pause** and **cancel**; global **pause all** and **clear all**.
- **×1..×5 speed** button in the header scales the whole queue. Higher speed = shorter intervals, higher cost, with fair refund on downgrade.

## Evolution gates

Stronger units need enemy evolution, which rises with the engineers' pollution and with your Spore Blooms. The Spawning Pool and Mutation Altar show what each unit needs.

| Evolution | Units |
|---|---|
| 0% | Small biter |
| 10% | Small spitter |
| 15% | Wriggler |
| 20% / 25% | Medium biter / medium spitter |
| 40% | Strafer |
| 50% | Big biter, big spitter, small Destroyer |
| 70% | Stomper, medium Destroyer |
| 90% | Behemoths, big Destroyer |

## For engineers: the orbital drop

Engineers have an **Orbital drop** button in the shortcut bar. Pick it, click a free 6×6 spot within build reach, and four gun turrets land inside a ring of stone walls, loaded with the best magazines your force can craft. Hive units under the drop are hit by the impact. Each engineer has their own cooldown, 5 minutes by default (a map setting).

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

1. **GUI button** — open the building (Spawning Pool, Mutation Altar, Evolution Chamber, Extractor, Creep Tumor) and click **Demolish**. Returns 50% of the base cost.
2. **Alt+Right Click** a hive building with a biter selected — the nearest selected biter walks to it and tears it down on arrival. Same 50% refund.

The anchor Hatchery itself cannot be demolished — it is permanent.

## The forbidden zone

Human territory repels the director: chunks near engineer structures are closed to you unless something of the hive — a biter, a worker, a building — stands near. Before your first hive exists you may scout freely. Violations teleport you back.

## Research

All hive research runs on Hive Science Packs, which Evolution Chambers buy with gas (2 gas a pack). Creep Tumors, Evolution Chambers, Extractors and the Spawning Pool need no research: they unlock when your first Hatchery finishes. Worm tiers, the Mutation Altar, Spore Bloom, Hive Supremacy, the Hive Destroyer and the unit upgrades (Swarm Fury, Fast Legs, Regeneration, Caustic Saliva) are researched in the Evolution Chamber. The vanilla tree is hidden.

## Buildings

| Item | Minerals | Gas | Notes |
|---|---|---|---|
| Hatchery | free | | One seed per player, permanent after 30-second binding. Home of the drones |
| Drone | 75 | | Hatched at a Hatchery; gathers 30 minerals or 25 gas a minute |
| Creep Tumor | 100 | | Extends creep and building reach; count is gated by evolution |
| Extractor | 75 | | Only on a gas vent; holds 3 gas drones; needs no creep |
| Evolution Chamber | 150 | | Research; buys science packs with gas |
| Spawning Pool | 300 | | Spawns biters, spitters, pentapods and destroyers |
| Mutation Altar | 400 | 200 | Unit upgrades (tier to tier) |
| Spore Bloom | 300 | 150 | Pollutes and pushes enemy evolution up |
| Worms (small / medium / big / behemoth) | 150 / 250 / 400 / 600 | 0 / 50 / 150 / 300 | Tier-gated defences |

Saves from 1.x do not load in 2.0. Start a new map.

## Credits

- **Hive Commander** by Deablo — the mod this is a fork of.
- **Hive Mind Reworked** — original mod, on which this build is based.
- **Unit Control** by Klonan — full unit management integration.
- **Space Age** by Wube — pentapod assets.

## Links

- `/hm-help` — in-game summary at any time.
- **Tips and tricks** window — Hive Mind Reworked section with pages that unlock as you play.