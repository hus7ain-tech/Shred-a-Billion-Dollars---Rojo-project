# Shred a Billion Dollars - Rojo project

**Status: complete source, never run.** All 38 source files for the game are in this folder. None of it has been synced into Roblox Studio, executed, type-checked or playtested. Treat it as a first build to debug, not a finished game.

Written on 2 December 2026 by Claude (Anthropic) from the owner's game specification.

## What the game is

A multiplayer Roblox simulator. Each player gets a private bank vault holding $1,000,000,000. They grab cash from the pile, carry it to an industrial shredder, feed it in and earn points for every dollar destroyed. Points buy upgrades and power-ups. Rebirthing resets the run for a permanent point multiplier.

The whole world (corridor, eight vaults, money piles, shredders) is built from parts by server code when the game starts. The place looks empty in Studio's edit mode; press Play to see it.

## How to run it

1. Download this folder from Google Drive (it arrives as a zip) and unzip it.
2. Install Rojo: the command-line tool and the Studio plugin. The newest release found while writing this was 7.7.0.
3. Open a terminal in the unzipped folder and run `rojo serve`.
4. Open a place in Roblox Studio, connect with the Rojo plugin, and press Play.
5. In Game Settings, set Max Players to 8 (one per vault).
6. In Studio, set Lighting > LightingStyle to Realistic by hand. That property cannot be set from a script.
7. In Avatar Settings > Movement, leave the Character Controller Library off. The movement code targets the classic Humanoid. A fallback writes `ControllerManager.BaseMoveSpeed`, but that path is the least certain.

Without Rojo: recreate the same tree by hand in Studio. Every `.luau` file is a ModuleScript, `Main.server.luau` is a Script and `Main.client.luau` is a LocalScript. `default.project.json` shows where each folder goes.

## Layout

```
default.project.json            maps src/ into the place
src/
  shared/                       -> ReplicatedStorage.Shared
    Remotes.luau                creates the six RemoteEvents, Notify helpers
    Config/                     every tunable number (8 files)
      GameConfig.luau           world size, distances, data store settings, sounds
      EconomyConfig.luau        vault balance, cash types, collectibles, milestones
      UpgradeConfig.luau        all upgrades, cost and value formulas
      MachineConfig.luau        shredder tiers and processing tick
      PowerUpConfig.luau        the four power-ups
      RebirthConfig.luau        rebirth requirements and multipliers
      EventConfig.luau          the six server-wide events
      CosmeticConfig.luau       vault themes, lighting, shredder skins, money styles
    Types/PlayerDataTypes.luau  saved-data shape and defaults
    Utilities/FormatNumber.luau number formatting
    Utilities/Validation.luau   rate limiter, distance checks
  server/                       -> ServerScriptService.Server
    Main.server.luau            loads the services, runs Init then Start
    World/Build.luau            part, label, light and prompt helpers
    World/Generators/           EnvironmentGenerator, VaultGenerator, MoneyPoolGenerator, ShredderGenerator
    Services/                   12 services
      PlayerDataService.luau    session-locked saving, autosave, retries
      PlotService.luau          builds the world, assigns vaults
      VaultService.luau         vault sessions, cosmetics, restock, lifecycle events
      MoneyPoolService.luau     shrinks and regrows the visual pile
      UpgradeService.luau       the single purchase path
      EventService.luau         timed server-wide events
      CarryService.luau         carried cash, back stack, walk speed
      CashService.luau          pooled collectibles and pickups
      PowerUpService.luau       power-up activation, cooldowns
      RebirthService.luau       rebirth and milestones
      ShredderService.luau      feeding, processing loop, points
      LeaderboardService.luau   leaderstats and global boards
  client/                       -> StarterPlayerScripts.Client
    Main.client.luau            loads the controllers
    Controllers/                Audio, Movement, Camera, Interaction, Effects, UI
```

The server decides every amount, cost and reward. The client sends only an id or a boolean, and draws what the server replicates as Player attributes.

## Design decisions made where the spec left a gap

Flag any of these you want changed; each is a small edit.

- **Balance vs. pile.** "Vault Remaining" drops when cash is shredded. The visible pile shrinks when cash is collected. Cash being carried or sitting in the hopper returns to the vault if the player disconnects.
- **Restock.** An emptied vault refills with $1B after 8 seconds (`EconomyConfig.VaultRestockDelay`). Without this, the spec's $5B, $25B and $100B rebirth requirements cannot be reached from a $1B vault.
- **Rebirth requirement.** Measured on lifetime dollars destroyed. `RebirthConfig.RequirementStat` switches it to per-run.
- **Partial grabs.** A bundle gives as much as the player can still carry, so a trip stays at roughly 1 to 8 pickups at every capacity level.
- **Neighbouring vaults.** Visitors can look in through windows and a laser gate but cannot walk in. The server rejects any cross-vault interaction regardless.
- **Rebirth resets.** All levelled upgrades reset. Power-up unlocks and cosmetics are kept.
- **Extra machine upgrades.** Motor is hopper size. Feeder is feed time, plus auto-feed from level 3.
- **Saves.** Studio sessions use in-memory data by default (`GameConfig.Data.SaveInStudio = false`). A failed load gives a clearly warned unsaved session instead of default data that could overwrite a real save (`OnLoadFailure = "Kick"` is the alternative).
- **Sprint.** Left Shift, so shift-lock is disabled per player.

## Test status

Nothing has been executed. Every item below is open.

For quick manual passes, lower two numbers first: set `EconomyConfig.VaultStartingBalance = 1e6` and the first requirement in `RebirthConfig.Tiers` to `1e6`.

| Spec test | What to check | How |
|---|---|---|
| 1 | Player gets a private vault | Play solo. The sign over one door shows your name and its beams turn green. |
| 2 | Players get different vaults | Start a local server with 2 to 4 players. |
| 3, 18 | No cross-vault interaction | Other gates are solid. A forced trigger gets "belongs to another vault". |
| 4 | Collect own cash | Grab a bundle: Carrying rises, the pile counter on the back wall drops. |
| 5 | Capacity enforced | At a full load the grab is refused with a message. |
| 6 | Carry to shredder | The stack on your back grows and you walk slower when loaded. |
| 7, 9 | Shredded exactly once | Feed once: Carrying goes to 0 and Vault Remaining falls by the same amount. |
| 8 | Correct points | At the start, $3,000 shredded gives 3,000 points. |
| 10 | Pile shrinks | With the $1M balance, chunks disappear from the top as you collect. |
| 11, 12 | Upgrades charge and apply | Buy each one; compare cost and the "now > next" values with the result. |
| 13 | Power-ups | Unlock, activate, watch the countdown, confirm no early re-trigger. |
| 14, 15 | Rebirth | Points and levelled upgrades reset; lifetime, multiplier and unlocks stay. |
| 16 | Persistence | Needs `SaveInStudio = true` with API access on, or a published place. |
| 17 | Cleanup on leave | The vault shows VACANT, a full pile and no collectibles. |
| 19, 20 | Multiplayer and performance | Run 8 players; watch the MicroProfiler and memory. |
| Extra | Failed load or save | With `SaveInStudio = true` and API access off, expect the red "not saved" banner. |
| Extra | Empty vault, spam, disconnects | The vault restocks after 8 seconds; spam the prompts; leave mid-shred and rejoin. |

Roblox Studio has a built-in MCP server (Assistant > ... > Manage MCP Servers) that lets an AI coding client start a playtest, read the output log and simulate input. That is the quickest route to automating this list.

## Not done

- **Machine audio.** The shredder loop, start and stop sound ids in `GameConfig.Sounds` are empty. The UI blips point at stock client clip paths taken from a community list and were not verified.
- **Models and animation.** Everything is built from primitive parts. No meshes were generated or imported, and there are no custom animations (carried cash is a stack on the player's back).
- **Customization.** 4 of the 9 options in section 12 of the spec exist: walls and floor, lighting colour, shredder skin, money pile. Door styles, decorative objects, environmental effects and event-based unlocks are missing.
- **Friends leaderboard.** Marked optional in the spec and left out.
- **Power-up visuals for other players.** The outline effect is local only.
- **Balance.** All economy numbers are a first pass.
- **Type checking.** `--!strict` is on only for `FormatNumber` and `Validation`; the analyzer has not been run on anything.

## Where to tune things

- Prices, capacities and speeds: `Config/UpgradeConfig.luau`
- Cash values and spawn odds: `Config/EconomyConfig.luau`
- Rebirth requirements: `Config/RebirthConfig.luau`
- Event timing and strength: `Config/EventConfig.luau`
- Vault size and layout: `Config/GameConfig.luau`

## Sources used while writing

- Roblox Studio MCP server: https://create.roblox.com/docs/studio/mcp
- Rojo releases: https://github.com/rojo-rbx/rojo/releases
- Unified Lighting announcement (LightingStyle is not scriptable): https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512
- Character Controller Library quick start: https://create.roblox.com/docs/characters/character-controller-library/quick-start
- Best practices for data stores: https://create.roblox.com/docs/cloud-services/data-stores/best-practices
- Player data and purchasing sample (session locking): https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing
- Stock sound paths (community list): https://github.com/Githolz/All-Classic-Roblox-Sound-Paths-
