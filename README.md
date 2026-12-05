# Drone Battle Showdown

Stylized team-objective drone combat for **mobile and PC**, built with [Godot 4.7](https://godotengine.org/).

You fly a small fleet of combat drones around a floating arena, contesting a central **Capture Hub** against bot operators. It is **offline-first**: no account, no network, no telemetry — every match runs locally against AI.

> **Status:** playable single-player (3v3 bot battles) with a full hangar/economy hub. Online matchmaking and accounts are *not* implemented yet.

---

## Features

- **Capture Hub battles** — 3v3 team combat. Hold the hub, escort your carrier, score points, wipe the enemy fleet. First to 100 or highest score at 5:00 wins.
- **Bot operators with fleets** — every bot is an operator with a 1–4 drone fleet that redeploys after each drone is destroyed, and one of four playstyles (rusher, sniper, capturer, skirmisher) with smart target selection.
- **Six airframes, each with an ability** — Sparrow (Nitro), Hornet (Charge), Aegis (Dome), Vesper (Repair Link), Falcon (Deadeye), Phantom (Phase Out).
- **Weapon families** — Striker (rifle), Breaker (shotgun), Apex and Lynx (long-range/sniper), with per-generation damage and dual side-mounted guns.
- **Aerie hub** — a carrier-deck menu hub: hangar, Drone Hub shop/collection, pilot profile, crates, upgrade cards, level track, and daily/weekly tasks.
- **Dual currency economy** — Coins and Gems, crates, upgrade cards, drone/weapon point banks, and progression rewards.
- **Runs on modest hardware** — GL Compatibility renderer targets integrated GPUs and mobile. ETC2/ASTC texture compression for mobile VRAM.
- **Touch and mouse/keyboard** — auto-detected controls, a customizable on-screen touch layout, and PC mouse-capture steering.

---

## Tech stack

| | |
|---|---|
| Engine | Godot **4.7.2** stable |
| Language | GDScript |
| Renderer | **GL Compatibility** (`gl_compatibility`) — widest device support |
| Physics | Jolt Physics |
| Platforms | Android (handheld-first), Windows |
| Networking | None (offline) |

---

## Repository layout

```
.
├── game/                 # The Godot project (open this folder in Godot)
│   ├── project.godot     # Project config — main scene: res://src/boot/Boot.tscn
│   ├── export_presets.cfg# Windows + Android export presets
│   ├── src/              # All source code
│   │   ├── boot/         # Boot / loading
│   │   ├── aerie/        # Hub menus (shop, hangar, profile, crates, tasks…)
│   │   ├── match/        # Match.gd (scene/HUD) + MatchSim.gd (rules engine)
│   │   └── core/         # GameState (autoload), catalog, controls, calibration
│   └── assets/           # Models, icons, audio, shaders
├── tools/                # Headless verification suites + editor bake tools


## Run from source

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard, not .NET).
2. Open Godot → **Import** → select `game/project.godot`.
3. Press **F5** (Run Project). Main scene is `Boot.tscn`.

### Verify headlessly

The `tools/` folder contains deterministic test suites. Run them from the repo root:

```bash
# Pure rules/logic tests (fast, no rendering)
./Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy \
  --path game --script "tools/verify_match.gd"

# Live Match scene probe (needs a GPU; pick an arena)
DRONE_ARENA=map-1 ./Godot_v4.7.2-stable_win64_console.exe \
  --rendering-driver opengl3 --audio-driver Dummy \
  --path game --script "tools/verify_arena.gd"
```

Each prints `... failures=0` on success. Run suites sequentially (they share one save file).

---

## Build & release

### One-time setup

1. **Export templates** — Editor → *Manage Export Templates…* → download the **4.7.2.stable** templates (~1 GB). Required for every target.
2. **Android only** — install **JDK 17**, the **Android SDK + NDK + build-tools + platform-tools**, and set their paths in *Editor → Editor Settings → Export → Android*. (See [`BUILD.md`](BUILD.md) for exact steps.)

### Windows `.exe`

Editor → **Project → Export → Windows Desktop** → *Export Project*. Or headless:

```bash
./Godot_v4.7.2-stable_win64_console.exe --headless \
  --path game --export-release "Windows Desktop" ../build/DroneBattle.exe
```

### Android `.apk`

Editor → **Project → Export → Android** → *Export APK*. Enable **Gradle Build** in the preset if you add native plugins or need custom permissions.

See [`BUILD.md`](BUILD.md) for the full command list, signing, and release checklist.

---

## Controls

**PC** — mouse-capture steering, WASD move, wheel/keys for pitch & descent, per-side fire/reload, `F` ability, `Esc` pause.
**Touch** — on-screen joystick + round control cluster; layout is customizable in *Settings → Controls*.

---

## Engine & third-party assets

Built on Godot Engine (MIT). Drone/weapon models, icons, audio, and fonts are original or licensed for this project. 

---