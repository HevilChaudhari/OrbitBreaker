# Orbit Breaker

A 2D portrait mobile arcade shooter made in **Godot 4.8** with typed GDScript.

You defend a space station from the inside of an orbital ring. Drag a thumb dial to spin the
ring, hold the curved shield arc towards incoming enemies, and let the ring's turrets shoot
everything else. Collect energy shards, level up mid-run, then spend Tech Cores in the Hangar
on permanent upgrades.

Everything is drawn with simple vector shapes and the sound effects are synthesized at startup,
so the project has **no external art or audio assets**.

> **Status: playable prototype, not a finished game.** All gameplay systems work and are
> covered by automated checks, but art and audio are placeholders, ads are a mock, balance has
> not been tuned by playtesting, and nothing has been tested on a real phone yet. See
> [What's missing](#whats-missing).

## Running it

1. Install **Godot 4.8** (standard build, no .NET needed).
2. Open the project (`project.godot`) in the editor and press **F5**.

The project is set up for 1080x1920 portrait (9:16, `canvas_items` stretch, `expand` aspect,
portrait orientation lock). On desktop, mouse input stands in for touch.

| Input | Action |
|---|---|
| Drag the bottom dial (touch or mouse) | Rotate the ring 360 degrees |
| EMP button, double-tap the dial, or **Space** | Fire the screen-clearing EMP when the bar is full |
| Pause button (top right) or **Esc** | Pause menu: resume, settings, restart, quit |

## Features

- **Combat:** station with hull HP, orbital ring with a shield arc, auto-firing turrets, and an
  Overcharge EMP that fills each time the shield blocks something.
- **In-run upgrade draft:** every time the XP bar fills the game pauses and offers 3 random
  upgrades (with a re-roll). Four weapons (Twin Laser, Spinning Saw Blades, Homing Missiles,
  Frost Pulse) and three passives (wider shield, faster rotation, bigger shard magnet), each
  levelling to 5.
- **5 sectors**, each defined by a data file, with its own colours, enemy mix, difficulty,
  Tech Core multiplier and boss every 5 waves. Clearing a sector unlocks the next one and its
  **Endless Mode**. Gravity-pull hazard in the last sector.
- **Enemies:** Swarm Drone, Meteor Chunk (splits), Sniper Pod (telegraphed shot), Leech Mine
  (detonates on the hull), Shielded Drone, and the Sector Boss.
- **Hangar:** four permanent upgrades, sector select strip with lock state and Endless toggle.
- **Sector Map:** a main-menu screen showing every sector, how many waves and bosses the
  campaign has, and what is locked or cleared.
- **Retention:** 7-day login streak, 3 daily missions, rotating events (Solar Flare Rush, Boss
  Bounty), Tech Crates, a gem exchange and event energy.
- **Monetization hooks:** a rewarded-ad stub (`MonetizationManager`) with a mock ad dialog,
  wired to revive, 2x Tech Cores and upgrade re-roll. The real ad SDK is not connected.
- **Save and resume:** progress saves to `user://save_data.json`; a run is stored when the app
  is backgrounded so it can be resumed from the main menu.
- **Settings:** master and effects volume, vibration on/off and strength, saved separately to
  `user://settings.json`.
- **Game feel:** screen shake, hit flashes, floating damage numbers, particle bursts, synthesized
  sound effects and phone vibration.

## Sectors

| # | Name | Waves | Core mult. | New in this sector |
|---|---|---|---|---|
| 1 | Neon Nebula | 15 | 1.0x | Swarm Drones, Meteor Chunks |
| 2 | Asteroid Belt | 20 | 1.5x | Sniper Pods |
| 3 | Red Void | 20 | 2.2x | Leech Mines, faster spawns |
| 4 | Cryo Rift | 25 | 3.0x | Tougher enemies, Shielded Drones |
| 5 | Singularity | 30 | 4.5x | Gravity pull speeds enemies up near the station |

All numbers are first guesses and unbalanced.

## Project layout

```
scenes/            .tscn scenes: main/ (menu, arena), entities/, weapons/, ui/, effects/
scripts/
  autoload/        GameState, SaveManager, SettingsManager, AudioManager, HapticsManager,
                   MonetizationManager, RetentionManager
  combat/          wave spawner, orbital controller, weapon manager, weapons
  entities/        station, ring, enemies, boss, shards, projectiles
  data/            Resource classes (SectorData, WeaponData, EnemySpawnData, ...)
  ui/              HUD, Hangar, Sector Map, Events hub, Settings, upgrade draft
  effects/         VFX, screen shake, floating text, sector backdrop
data/              .tres content: weapons, enemies, missions, events, crates, upgrades
resources/sectors/ the five sector files plus the Solar Flare event sector
```

Design notes:

- **Data-driven.** Sectors, weapons, enemies, missions, events and crates are `Resource` files.
  Adding a sector means adding a `.tres` under `resources/sectors/` and listing it in
  `GameState.CAMPAIGN_SECTORS`.
- **Signal-based.** Entities report what happened through signals; `CombatArena` is the one
  place that connects them to the HUD, audio, haptics and save systems.
- **Autoloads own persistent state**, scenes own run state.

## Dev switches to turn off before release

- `HangarMenu.debug_unlock_all` (default **on**) opens every sector and Endless Mode.
- `MonetizationManager.use_mock` and `mock_auto_complete` control the fake ad dialog.
- `RetentionManager.date_override` fakes the date for testing daily rewards.

## Android export

Follow [`EXPORT_CHECKLIST.md`](EXPORT_CHECKLIST.md) for the `.aab` build for Google Play,
including the `VIBRATE` permission that the haptics setting needs.

## What's missing

- Real art, music and sound effects (everything is placeholder).
- A real ad SDK (AdMob), consent for ads, a privacy policy, store assets, a release keystore.
- Testing on real devices: touch feel, performance, safe areas and notches.
- Balance from real playtesting; the five sectors share one boss design.
- A tutorial, localization, analytics, crash reporting, cloud save.

## License

No license has been chosen yet. Until one is added, all rights are reserved by the author.
