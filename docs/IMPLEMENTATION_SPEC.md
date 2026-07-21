# Food Freaks — Implementation Specification

Source plan: `Food Freaks: Full-Vision Roadmap` (do not edit the plan file).
This document is the single source of truth for building the game. It is organized
into **work packages (WP-00 … WP-15)** that can be assigned to subagents. Each WP
lists its files, exact behavior, dependencies, and acceptance criteria.

---

## 0. How to use this spec (subagent protocol)

- Work only inside `c:\Users\yhail\Desktop\RobloxProjects\Games\firstGame`.
- Complete a WP fully before marking it done. Do not start a WP whose dependencies are unmet.
- Never redesign shared contracts (Section 2–5). If a contract is insufficient, add to it
  additively and note the change at the bottom of this file under "Contract changelog".
- Verification for every WP: `selene src` passes, `rojo build -o firstGame.rbxlx` succeeds,
  no new Luau strict-mode errors, no circular `require`s.
- All Luau files start with `--!strict`.
- Use `task.wait/spawn/delay/defer` only (never deprecated `wait`, `spawn`, `delay`).
- Server is authoritative for everything: rolls, inventory, currency, combat, loot.
  Clients only send intents through the Network layer.

### Suggested parallel batches

| Batch | WPs | Notes |
|---|---|---|
| 1 | WP-00 | Must land first (project skeleton) |
| 2 | WP-01, WP-02 | Parallel-safe (different files) |
| 3 | WP-03, WP-04 | Depend on WP-01 |
| 4 | WP-05, WP-06, WP-07 | Depend on WP-02/03/04 |
| 5 | WP-08, WP-09 | Depend on WP-06/07 |
| 6 | WP-10, WP-11 | Depend on WP-03 (client) and services |
| 7 | WP-12, WP-13, WP-14 | Phase-3/quality layer |
| 8 | WP-15 | Backlog / polish planning |

---

## 1. Global conventions

- **Pattern:** server "services" and client "controllers", each a ModuleScript returning a
  table with optional `init(deps)` and `start()` functions. `init` receives a table of all
  services/controllers (dependency injection). No service requires another service directly —
  only via the injected table — to prevent circular requires.
- **Bootstrap order (server):** DataService → Network → EconomyService → InventoryService →
  CreatureService → BaseService → CombatService → BotService → MatchService → RaidService →
  QuestService → AnalyticsService → WorldBuilder (build map) → connect PlayerAdded.
- **Bootstrap order (client):** Net → UIController → InputController → BuilderController →
  RollController → BaseHudController → RaidHudController → SquadCommandController →
  EffectsController → AudioController → OnboardingController → MobileController.
- **Naming:** PascalCase modules, camelCase functions/locals, UPPER_SNAKE constants.
- **IDs:** part instances use `HttpService:GenerateGUID(false)`. Definition IDs are short
  strings (`"burger_head"`). Plot IDs are `"Plot1"`…`"Plot8"`.
- **No external assets initially.** All world geometry, creatures, and UI are built from
  code (primitives + UI instances) so the game runs from `rojo build` with zero uploads.
- **No Wally runtime dependencies** for phases 1–3. TestEZ is added as a dev dependency only (WP-14).

---

## 2. Rojo project layout (target state)

```
default.project.json      -- updated per WP-00
src/
  shared/                 -- ReplicatedStorage.Shared
    Types.luau
    Constants.luau
    NameGenerator.luau
    BuildVisuals.luau     -- constructs display models from visual specs (shared by server + client preview)
    RollCore.luau         -- pure weighted-roll + pity logic (unit-testable)
    SynergyCore.luau      -- pure synergy/stat computation (unit-testable)
    CombatMath.luau       -- pure damage/status math (unit-testable)
    LootMath.luau         -- pure raid loot calculation (unit-testable)
    defs/
      BodyPartDefinitions.luau
      TraitDefinitions.luau
      RecipeSynergies.luau
      CombatBalance.luau
      EconomyBalance.luau
      QuestDefinitions.luau
    util/
      Signal.luau
      TableUtil.luau
      FormatNumber.luau
  server/                 -- ServerScriptService.Server
    init.server.luau      -- bootstrapper
    net/
      Network.luau
    services/
      DataService.luau
      RngService.luau
      InventoryService.luau
      CreatureService.luau
      BaseService.luau
      EconomyService.luau
      CombatService.luau
      BotService.luau
      RaidService.luau
      MatchService.luau
      QuestService.luau
      AnalyticsService.luau
      LeaderboardService.luau   -- WP-12
    world/
      WorldBuilder.luau
      CreatureFactory.luau
    tests/                -- WP-14 (TestEZ specs, Studio-only)
  client/                 -- StarterPlayer.StarterPlayerScripts.Client
    init.client.luau      -- bootstrapper
    net/
      Net.luau
    controllers/
      InputController.luau
      UIController.luau
      BuilderController.luau
      RollController.luau
      BaseHudController.luau
      RaidHudController.luau
      SquadCommandController.luau
      EffectsController.luau
      AudioController.luau
      OnboardingController.luau
      MobileController.luau
docs/
  IMPLEMENTATION_SPEC.md  -- this file
```

Delete `src/shared/Hello.luau`.

---

## 3. Shared contracts — Remotes

All remotes live in `ReplicatedStorage/Remotes` (folder created by server Network at startup).
Names come from `Constants.Remotes`. All are RemoteEvents (no RemoteFunctions; request/response
uses an event pair with the payload echoed back).

### Client → Server intents

| Name | Args | Validation | Rate limit / cooldown |
|---|---|---|---|
| `RollPart` | `()` | profile loaded; ingredients >= roll cost | cooldown 0.8s |
| `EquipPart` | `(creatureIndex: number, partUuid: string)` | 1<=idx<=3; uuid owned; slot of def is free-able | 10/10s |
| `UnequipPart` | `(creatureIndex: number, slotName: string)` | valid slot name | 10/10s |
| `DiscardPart` | `(partUuid: string)` | owned; not equipped | 10/10s |
| `RenameCreature` | `(creatureIndex: number)` | regenerates name only (no free text; avoids filtering) | 5/10s |
| `SetSquadOrder` | `(order: {number})` | permutation of {1,2,3} | 5/10s |
| `CollectProduction` | `()` | — | cooldown 1s |
| `BankIngredients` | `()` | unbanked > 0 | cooldown 1s |
| `BuyUpgrade` | `(upgradeId: string)` | id in EconomyBalance.Upgrades; can afford; below max level | 5/10s |
| `RequestTargets` | `()` | not in a raid | cooldown 2s |
| `StartRaid` | `(targetPlotId: string?)` | nil ⇒ bot raid; plot exists, not own, not shielded, not locked; squad has ≥1 complete creature | cooldown 3s |
| `SquadCommand` | `(commandId: string, targetId: string?)` | commandId in {"Focus","Rally","Retreat"}; player is raid attacker; command off cooldown | 10/10s |
| `ClaimQuest` | `(questId: string)` | quest complete and unclaimed | 5/10s |
| `OnboardingStep` | `(stepId: string)` | matches expected next step server-side | 10/30s |

### Server → Client

| Name | Payload |
|---|---|
| `ProfileLoaded` | full client-safe profile snapshot (see Section 4) |
| `CurrencyChanged` | `{ ingredients: number, unbanked: number, trophies: number }` |
| `InventoryChanged` | `{ added: {PartInstance}?, removed: {string}? }` (uuids) |
| `CreatureChanged` | `(creatureIndex: number, build: CreatureBuild, stats: CreatureStats, name: string)` |
| `RollResult` | `{ part: PartInstance, odds: {[rarity]: number} }` — odds table shown pre/post roll |
| `BaseState` | `{ productionLevel, vaultLevel, pendingProduction, upgrades: {...}, shieldUntil }` |
| `RaidTargets` | `{ { plotId, ownerName, trophies, unbankedEstimateTier, isBot } }` |
| `RaidStateChanged` | `RaidClientState` (Section 5) |
| `CombatEvents` | batched array of `CombatEvent` (Section 5), sent max 10x/sec |
| `RaidResult` | `{ won: boolean, loot: number, trophiesDelta: number, summary: {...} }` |
| `QuestUpdated` | `{ quests: {QuestProgress} }` |
| `Notify` | `{ kind: "info"|"success"|"error", message: string }` |
| `OnboardingState` | `{ stepId: string?, data: {...}? }` |
| `DefenseReport` | `{ attackerName, lootLost, timestamp, won }` (WP-12) |

Rate limiting (server-side, per player per remote): default window 10s, default max 30,
violations counted; kick after 5 violations. Handlers silently drop invalid requests
(no error messages that help exploiters).

---

## 4. Shared contracts — Data model

`DataService` profile template (SchemaVersion 1). DataStore name `"FoodFreaks_v1"`,
key `"p_" .. UserId`.

```luau
PlayerProfile = {
  SchemaVersion = 1,
  -- Currencies
  Ingredients = 0,        -- banked, safe
  Unbanked = 0,           -- stealable
  Trophies = 0,
  -- Inventory: [uuid] = PartInstance (compact)
  Parts = {},             -- { d: string (defId), r: number (rarityId 1..6), t: string? (traitId), o: number (obtainedAt) }
  PartCount = 0,          -- maintained counter, cap 200
  -- Creatures: exactly 3 build tables
  Creatures = {
    { Slots = { Head=nil, Body=nil, Arms=nil, Legs=nil, Topping=nil } },  -- values are part uuids
    { Slots = { ... } },
    { Slots = { ... } },
  },
  SquadOrder = {1, 2, 3},
  -- Base
  Base = { ProductionLevel = 1, VaultLevel = 1, LastCollect = 0 },
  ShieldUntil = 0,        -- unix time
  -- RNG pity counters (rolls since last hit at tier or above)
  Pity = { Rare = 0, Epic = 0, Legendary = 0 },
  -- Meta
  RecipeIndex = {},       -- [defId] = true (discovered parts)
  Quests = { Daily = {}, LastReset = 0 },   -- [questId] = { p: number (progress), c: boolean (claimed) }
  Onboarding = { Done = false, Step = "welcome" },
  Stats = { Rolls = 0, RaidsWon = 0, RaidsLost = 0, TotalStolen = 0, TotalLost = 0, JoinedAt = 0, Playtime = 0 },
  RaidLog = {},           -- last 10 DefenseReport entries
  Settings = { Music = true, Sfx = true },
}
```

Rules:
- Client-safe snapshot = full profile minus nothing sensitive today (odds are public);
  still send through one `ProfileLoaded` payload, then deltas.
- Reconcile loaded data against template (fill missing keys recursively).
- Migrations table `{ [fromVersion]: (profile) -> () }` applied in order.
- Session cache keyed by Player; save every 120s, on PlayerRemoving, and BindToClose
  (parallel saves, 25s deadline). Retry saves 3x with backoff. Never save invalid data
  (validate: numbers not NaN, PartCount matches, uuids referenced in Creatures exist in Parts).
- Studio toggle: `RunService:IsStudio()` + missing API access ⇒ in-memory only, warn once.

---

## 5. Shared contracts — Types (authoritative list for `Types.luau`)

```luau
export type SlotName = "Head" | "Body" | "Arms" | "Legs" | "Topping"
export type RarityId = number -- 1 Common, 2 Uncommon, 3 Rare, 4 Epic, 5 Legendary, 6 Mythic

export type PartInstance = { uuid: string, d: string, r: RarityId, t: string?, o: number }

export type PartDefinition = {
  id: string, slot: SlotName, displayName: string, nameFragment: string,
  baseStats: { hp: number, atk: number, spd: number },
  traitPool: { string },            -- traits this part can roll
  visual: VisualSpec,               -- primitive build recipe (see BuildVisuals)
}

export type VisualSpec = { { shape: "Block"|"Ball"|"Cylinder"|"Wedge", size: Vector3,
  offset: CFrame, color: Color3, material: Enum.Material? } }

export type TraitDefinition = {
  id: string, displayName: string, description: string,
  status: { kind: "burn"|"slow"|"weaken"|"heal"|"shieldSelf"|"haste", magnitude: number, duration: number, chance: number },
}

export type SynergyRule = {
  id: string, displayName: string, description: string,
  requires: { traitId: string, count: number },   -- N parts with trait on one creature
  grants: { statMult: { hp: number?, atk: number?, spd: number? }?, ability: string? },
}

export type CreatureBuild = { Slots: { [SlotName]: string? } }  -- uuids
export type CreatureStats = { hp: number, atk: number, spd: number, abilities: {string}, power: number }

export type RaidPhase = "Idle" | "Scouting" | "Deploying" | "Active" | "Resolved"
export type RaidClientState = {
  phase: RaidPhase, targetPlotId: string?, isBot: boolean?,
  endsAt: number?,                                 -- server clock for timer
  attackers: { CombatantSnapshot }?, defenders: { CombatantSnapshot }?,
  commands: { [string]: number }?,                 -- commandId -> readyAt (server time)
}
export type CombatantSnapshot = { id: string, name: string, hp: number, maxHp: number, team: "attack"|"defend" }

export type CombatEvent =
    { kind: "damage", targetId: string, amount: number, crit: boolean }
  | { kind: "death", targetId: string }
  | { kind: "status", targetId: string, statusKind: string, duration: number }
  | { kind: "objective", objectiveId: string, hp: number, maxHp: number }
```

---

## 6. Balance contracts (initial numbers; live in `defs/`)

**Rarity weights (base, %):** Common 45, Uncommon 27, Rare 16, Epic 8, Legendary 3.5, Mythic 0.5.
**Rarity stat multipliers:** 1.0 / 1.25 / 1.6 / 2.1 / 2.8 / 4.0.
**Trait chance on roll:** Common/Uncommon 25%, Rare 50%, Epic+ 100%.
**Pity:** guaranteed Rare+ within 8 rolls, Epic+ within 30, Legendary+ within 90 (counters in profile; on force-hit, reset that tier and lower tiers).
**Roll cost:** 25 Ingredients (banked or unbanked, spend unbanked first).
**Production:** `perMinute = 4 * 1.35 ^ (ProductionLevel - 1)`, offline accrual capped at 8h, pending capped at `240 * ProductionLevel`.
**Vault cap (banked):** `500 * 1.6 ^ (VaultLevel - 1)`.
**Upgrades:** Production L1→10 cost `100 * 1.9^L`; Vault L1→10 cost `80 * 1.9^L` (paid from banked only).
**Steal cap:** winner takes `min(35% of defender Unbanked, 400 + 100*attacker ProductionLevel)`. Partial: each defender creature killed = 20% of the cap, pantry destroyed = 100% of the cap (not additive beyond cap).
**Shields:** 15 min after being successfully raided; 5 min after logging in; attacking cancels your own shield. Same attacker→same target lockout 10 min.
**Trophies:** win +20 base, ±1 per 10 trophy difference (clamped 5..40); loss −10 for attacker. Defender gains +10 on successful defense, loses nothing else.
**Combat:** damage per hit `atk * (0.9 + 0.2*rand)`, crit 10% ×1.5; attack period `max(0.6, 2.2 - spd/50)` seconds; raid duration 150s; squads: 3 creatures/side; statuses per TraitDefinitions.
**Power score:** `hp/10 + atk*2 + spd` summed over squad (used for bot scaling + matchmaking display).

Every number above must live in `CombatBalance.luau` / `EconomyBalance.luau` — never inline
in services.

---

# Work packages

## WP-00 — Project skeleton and bootstraps

**Depends on:** nothing.
**Files:** `default.project.json`, `src/server/init.server.luau`, `src/client/init.client.luau`,
delete `src/shared/Hello.luau`, create empty folders per Section 2 (Rojo needs at least one file;
add placeholder `init.luau`-less module files only where a WP will fill them — otherwise create
the module stubs listed in Section 2 returning empty tables with a `-- TODO(WP-XX)` header).

**Do:**
1. Update `default.project.json`: keep existing tree; ensure `Workspace` keeps Baseplate;
   add `$properties` `StreamingEnabled = false` for now (small map); no other mapping changes needed
   (all new folders live under the three existing roots).
2. `init.server.luau`: requires `net/Network` and every module in `services/` and `world/`,
   builds the deps table, calls `init(deps)` on all in bootstrap order (Section 1), then `start()`
   on all, then `WorldBuilder.build()`, then wires `Players.PlayerAdded/PlayerRemoving`
   (delegating to DataService + BaseService) including the already-present-players loop.
   Wrap each service start in `xpcall` with a clear `[Boot]` warn so one failure doesn't kill boot.
3. `init.client.luau`: same init/start pattern for controllers; waits for `ProfileLoaded`
   before enabling gameplay UI (controllers subscribe via Net).
4. Add `stylua.toml` (column_width 110, quote_style AutoPreferDouble) — optional formatting aid.

**Accept:** `rojo build` succeeds; running the place prints `[Boot] server ready` and
`[Boot] client ready` with zero errors; all stub modules load.

---

## WP-01 — Shared foundation

**Depends on:** WP-00.
**Files:** `shared/Types.luau`, `shared/Constants.luau`, `shared/util/Signal.luau`,
`shared/util/TableUtil.luau`, `shared/util/FormatNumber.luau`, `shared/NameGenerator.luau`.

**Do:**
- `Types.luau`: exactly the types in Section 5 (plus any payload aliases needed).
- `Constants.luau`: `Remotes` name table (Section 3), `SLOT_NAMES` ordered array,
  `RARITY_NAMES`/`RARITY_COLORS` (gray/green/blue/purple/gold/red-hot), rate-limit defaults,
  `RAID_DURATION = 150`, misc caps (PART_CAP = 200).
- `Signal.luau`: minimal typed signal (`new`, `Connect`→disconnectable, `Fire`, `DestroyAll`).
- `TableUtil.luau`: `deepCopy`, `reconcile(target, template)`, `keys`, `count`.
- `FormatNumber.luau`: abbreviations (1.2K/3.4M) + comma formatting.
- `NameGenerator.luau`: `generate(build: CreatureBuild, resolve: (uuid) -> PartDefinition?, seed: number?) -> string`.
  Deterministic given seed: combines `nameFragment`s, e.g. Head fragment = leading adjective/noun
  ("Burger-Headed"), Body = core noun ("Noodle"), Legs = verb-ish suffix ("Stomper"), Topping =
  optional prefix ("Spicy"). Handles missing slots gracefully ("Headless Noodle Stomper").

**Accept:** modules pass strict typing; NameGenerator returns stable, filter-safe names composed
only from definition fragments (no user text).

---

## WP-02 — Content definitions

**Depends on:** WP-01.
**Files:** everything under `shared/defs/` + `shared/BuildVisuals.luau`.

**Do:**
- `BodyPartDefinitions.luau`: **15 parts minimum** — 3 per slot. Suggested set:
  - Heads: `burger_head`, `pineapple_head`, `donut_head`
  - Bodies: `noodle_body`, `soda_can_body`, `toast_body`
  - Arms: `baguette_arms`, `fork_arms`, `sausage_arms`
  - Legs: `drumstick_legs`, `fry_legs`, `jelly_legs`
  - Toppings: `cheese_topping`, `chili_topping`, `ice_cream_topping`
  Each with `baseStats` (roughly: heads = balanced, bodies = hp-heavy, arms = atk-heavy,
  legs = spd-heavy, toppings = small all-around), `traitPool` (2–3 trait ids), `nameFragment`,
  and a `visual` spec of 2–5 primitives sized to attach at its slot (see BuildVisuals contract).
- `TraitDefinitions.luau`: 6 traits — `spicy` (burn: 3%maxHP/s, 3s, 30% on hit),
  `frozen` (slow: −30% spd, 2.5s, 30%), `sticky` (weaken: −20% atk, 3s, 25%),
  `sweet` (heal self 2% maxHP on hit, 100%), `greasy` (haste self +15% spd 2s, 25%),
  `stale` (shieldSelf: absorb next hit, every 8s).
- `RecipeSynergies.luau`: 6 rules, one per trait at `count = 3` on a single creature, granting
  a stat mult and an ability tag, e.g. `spicy×3 → "Inferno Aura"` `{ atk = 1.2 }`,
  `sweet×3 → "Sugar Rush"` `{ spd = 1.25 }`, etc. (abilities are display tags + stat mults in v1).
- `CombatBalance.luau` / `EconomyBalance.luau`: all Section 6 numbers, including
  `RarityWeights`, `RarityMults`, `Pity`, `RollCost`, upgrade cost functions,
  steal/shield/trophy constants. Include `getRollOddsTable(pity) -> {[rarityName]: percent}` helper.
- `QuestDefinitions.luau`: 5 daily quests — roll 5 parts (reward 75), win 1 raid (150),
  bank 200 ingredients (75), equip a full creature (100), use 3 squad commands (75).
- `BuildVisuals.luau`: `buildPart(def: PartDefinition, rarity: RarityId) -> Model` (primitives,
  anchored, CanCollide false, rarity tint on one accent piece) and
  `attachTo(rig: Model, slot: SlotName, partModel: Model)` — welds the model to named attachment
  parts on the rig (`HeadMount`, `BodyMount`, `LeftArmMount`, `RightArmMount`, `LegsMount`, `ToppingMount`).
  Also `buildRig() -> Model`: a simple humanoid-compatible rig — `HumanoidRootPart` (2×2×1,
  invisible), a visible `Torso` block, `Humanoid`, and the six mount parts welded to the torso.
  Total per creature ≤ 30 parts.

**Accept:** definitions type-check against Section 5 types; every part's traitPool ids exist;
every synergy references an existing trait; odds helper sums to 100.

---

## WP-03 — Networking layer

**Depends on:** WP-01.
**Files:** `server/net/Network.luau`, `client/net/Net.luau`.

**Do (server `Network`):**
- `init()`: create `ReplicatedStorage/Remotes` folder and one RemoteEvent per name in
  `Constants.Remotes` (both directions share the folder).
- `register(config: { name, handler, validator?, cooldown?, rateLimit? })`: wraps
  `OnServerEvent` with, in order: per-player rate limit (sliding window, default 30/10s),
  per-player cooldown, validator `(player, ...) -> (boolean, string?)`, then handler.
  Violations: warn + count; kick at 5 ("Too many requests.").
- `fireClient(name, player, ...)`, `fireAllClients(name, ...)`, `cleanupPlayer(player)`.

**Do (client `Net`):**
- `on(name, callback)` (WaitForChild-safe), `fire(name, ...)`,
  plus `onceProfileLoaded(cb)` convenience that caches the snapshot.

**Accept:** firing an unknown remote name errors loudly in Studio; rate limiting demonstrably
drops floods (add a debug print behind `RunService:IsStudio()`).

---

## WP-04 — DataService (profiles & persistence)

**Depends on:** WP-01, WP-03.
**Files:** `server/services/DataService.luau`.

**Do:** implement Section 4 exactly:
- Template + `TableUtil.reconcile` + migrations array.
- `loadPlayer(player)` (3 retries, kick on total failure: "Couldn't load your kitchen. Please rejoin."),
  guard against player leaving mid-load, fire `ProfileLoaded` snapshot, apply login shield
  (`ShieldUntil = max(now+300, existing)`), compute offline production accrual by calling into
  EconomyService (via deps) after load.
- `getProfile(player) -> profile?`, `markDirty(player)`.
- Autosave loop (120s, staggered), `unloadPlayer` (save + clear), `BindToClose` parallel save.
- Validation before save per Section 4 rules; skip + warn on invalid.
- Studio/in-memory fallback flag.
- leaderstats folder: `Trophies` IntValue mirroring profile (update via a public
  `syncLeaderstats(player)` called by EconomyService/RaidService).

**Accept:** join/leave in Studio round-trips data (with API access on); corrupting a field in
memory blocks the save with a warning; second login within 5 min still shielded.

---

## WP-05 — RngService + InventoryService

**Depends on:** WP-02, WP-04.
**Files:** `shared/RollCore.luau`, `server/services/RngService.luau`, `server/services/InventoryService.luau`.

**Do (`RollCore` — pure, no Roblox APIs beyond math/random seed injection):**
- `roll(rng: Random, pity: PityTable, weights) -> { rarity: RarityId, forced: boolean }`
  implementing pity per Section 6 (check Legendary pity first, then Epic, then Rare).
- `pickDefinition(rng, slotAgnosticPool)` — uniform among defs; v1 rolls any slot.
- `pickTrait(rng, def, rarity)` — trait chance per Section 6, uniform from `traitPool`.
- `advancePity(pity, rarity)` — reset tiers at/below hit rarity, increment others.

**Do (`RngService`):**
- Owns a `Random.new()` per server. `doRoll(player) -> PartInstance?`:
  spend roll cost via EconomyService (unbanked first; reject if broke), call RollCore,
  create PartInstance, add via InventoryService, update `RecipeIndex`, increment `Stats.Rolls`,
  advance quest progress ("roll"), fire `RollResult` with the *current* odds table
  (`EconomyBalance.getRollOddsTable(profile.Pity)`).
- Register `RollPart` remote. Support server-forced outcomes for onboarding:
  `setForcedQueue(player, { {defId, rarity, traitId?} })` consumed before random rolls.

**Do (`InventoryService`):**
- `addPart(player, instance) -> boolean` (enforce PART_CAP; on full: Notify error, refund roll cost, return false),
  `removePart(player, uuid)`, `getPart(player, uuid)`.
- `DiscardPart` remote: reject if uuid equipped on any creature; refund
  `floor(RollCost * 0.4 * RarityMult)` to Unbanked; fire `InventoryChanged` + `CurrencyChanged`.
- Maintain `PartCount`.

**Accept:** unit-style check in Studio: 1,000 simulated rolls with fixed seed show pity
guarantees hold (no gap > thresholds); discarding an equipped part is rejected.

---

## WP-06 — CreatureService + CreatureFactory

**Depends on:** WP-02, WP-05.
**Files:** `server/services/CreatureService.luau`, `server/world/CreatureFactory.luau`,
`shared/SynergyCore.luau`.

**Do (`SynergyCore` — pure):**
- `computeStats(build, resolvePart: (uuid) -> (PartDefinition?, RarityId?, traitId?)) -> CreatureStats`:
  sum base stats × rarity mult per equipped part; count traits; apply matching SynergyRules
  stat mults; collect ability tags; compute `power` per Section 6. Creature is **complete**
  when Head+Body+Arms+Legs are filled (Topping optional); incomplete creatures have
  `power = 0` and can't deploy.

**Do (`CreatureService`):**
- Handlers for `EquipPart` / `UnequipPart` / `SetSquadOrder` / `RenameCreature`:
  - Equip: validate ownership; determine slot from the part's definition; if that slot occupied,
    swap out (old uuid becomes unequipped); if the same uuid is equipped on another creature,
    remove it there first. Recompute stats + name; fire `CreatureChanged`; quest progress ("equip_full")
    when a creature becomes complete.
  - Maintain a reverse index `equippedIndex[uuid] = {creatureIndex, slot}` per player for O(1) checks.
- `getSquadSnapshot(player) -> { {build, stats, name} }` in SquadOrder, complete creatures only —
  used by RaidService/BotService.
- Rename: regenerate via NameGenerator with a new random seed.

**Do (`CreatureFactory`):**
- `spawnCreature(snapshot, cframe, team) -> Model`: `BuildVisuals.buildRig()`, attach each equipped
  part's visual, set Humanoid `MaxHealth/Health = stats.hp`, `WalkSpeed = clamp(8 + stats.spd/8, 8, 26)`,
  name the model, add `BillboardGui` health bar + name tag (green/red by team), tag with
  CollectionService `"FFCreature"`, set attributes `CombatantId`, `Team`, `Atk`, `Spd`.
- `despawn(model)`.

**Accept:** equipping 4 core parts flips a creature to complete and its computed stats match a
hand-calculated example (document one example in a comment inside SynergyCore).

---

## WP-07 — World, BaseService, EconomyService

**Depends on:** WP-02, WP-04.
**Files:** `server/world/WorldBuilder.luau`, `server/services/BaseService.luau`,
`server/services/EconomyService.luau`.

**Do (`WorldBuilder.build()`):** generate the map in code under `Workspace/FoodCourt`:
- Central plaza (flat disc, food-court styling from primitives, spawn location).
- 8 kitchen plots in a ring (radius ~140 studs), each a `Model` named `Plot1..8` containing:
  - `Floor` (24×1×24), low walls, color-coded canopy
  - `Fridge` (roll station): part + ProximityPrompt ("Open Mystery Fridge")
  - `Pantry` (raid objective): 6×8×4 block, attribute `MaxHp` (scales with VaultLevel ×; base 600)
  - `BankChest` part + ProximityPrompt ("Bank ingredients")
  - `ProductionCounter` part + ProximityPrompt ("Collect")
  - `DefenderSpawns` folder (3 invisible pads) and `AttackerSpawns` folder (3 pads at plot edge)
  - `OwnerSign` (SurfaceGui text set by BaseService)
- All prompts fire the matching remote intent from a small server prompt-listener (prompts are
  server objects; on `Triggered`, call the same validated service functions the remotes use).

**Do (`BaseService`):**
- Assign the lowest free plot on join; teleport player spawn to their plot; release + reset sign
  on leave. `getPlot(player)`, `getOwner(plotId)`, `isLocked(plotId)` (raid lock),
  `setLocked(plotId, locked)`.
- Update pantry MaxHp when VaultLevel changes.

**Do (`EconomyService`):**
- Accrual: lazy computation — `pendingProduction(profile) = clamp((now - LastCollect)/60 * rate, 0, pendingCap)`;
  offline capped at 8h (computed on load).
- `CollectProduction`: move pending → Unbanked, stamp LastCollect, fire `CurrencyChanged` + `BaseState`.
- `BankIngredients`: move Unbanked → Ingredients up to vault cap; overflow stays unbanked; quest progress ("bank").
- `spend(player, amount, allowUnbanked: boolean) -> boolean` (unbanked first when allowed).
- `BuyUpgrade`: validate + deduct from banked only; apply level; fire `BaseState`; resync pantry HP.
- `transferSteal(defender, attacker, amount)`: deduct defender Unbanked, credit attacker Unbanked,
  update both Stats, fire both `CurrencyChanged`.
- `syncLeaderstats` hookups for trophies.

**Accept:** joining spawns you at an owned plot with working prompts; collect→bank→upgrade loop
works end-to-end in Studio with two test clients on different plots.

---

## WP-08 — CombatService + BotService

**Depends on:** WP-06, WP-07.
**Files:** `server/services/CombatService.luau`, `server/services/BotService.luau`,
`shared/CombatMath.luau`.

**Do (`CombatMath` — pure):**
- `hitDamage(rng, atk) -> (amount, isCrit)`; `attackPeriod(spd)`; status application rolls per
  TraitDefinitions; status stacking rule: same status refreshes duration, doesn't stack magnitude.

**Do (`CombatService`):**
- `startEncounter(config) -> EncounterHandle` where config =
  `{ plotId, attackers: {snapshot}, defenders: {snapshot}, objective: {part, hp}, onEvent(events), onFinished(result) }`.
- Spawns models via CreatureFactory at plot spawn pads. Per-combatant agent state:
  `{ id, model, humanoid, stats, team, target, nextAttackAt, statuses }`.
- Fixed-step sim loop (`task.wait(0.1)` driven): target selection = nearest living enemy
  (attackers also target the Pantry objective when no defenders alive OR when commanded);
  movement via `Humanoid:MoveTo(target position)` re-issued when target moves > 4 studs;
  in range (6 studs) ⇒ attack on cooldown; apply trait statuses (attacker's equipped traits,
  chance rolls per hit); tick status effects (burn dot, expiry).
- Objective: pantry takes damage like a combatant; emits `objective` events.
- Squad commands API: `applyCommand(handle, commandId, targetId?)`:
  - `Focus`: all attackers retarget `targetId` (a defender or "pantry"); 15s cd.
  - `Rally`: +30% atk & spd to attackers for 8s; 30s cd.
  - `Retreat`: ends encounter immediately with `retreated = true`.
- Batches events; calls `onEvent` at ≤10 Hz. Finishes when: all of one team dead, pantry destroyed,
  or duration elapsed. Result: `{ winner: "attack"|"defend", pantryDestroyed, defenderKills, retreated, durationUsed }`.
- Rigorous cleanup: despawn models, disconnect everything, on player leave mid-raid ⇒ retreat.

**Do (`BotService`):**
- `makeBotSquad(targetPower: number, difficulty: "tutorial"|"normal") -> { snapshot }`:
  synthesizes 3 snapshots from random defs with stats scaled to `targetPower * 0.6` (tutorial)
  or `0.9–1.1` (normal). Bot names from NameGenerator. Also provides a bot "plot": reuses the
  attacker's own plot mirrored? No — WorldBuilder reserves a 9th `BotArena` plot copy for bot raids
  (add to WP-07 builder: hidden arena 300 studs away, identical layout, no owner).

**Accept:** scripted Studio test: start a bot raid, watch creatures path, fight, and the raid
resolve within 150s with correct winner; no leaked instances after 5 consecutive raids
(check `#workspace.FoodCourt.BotArena:GetChildren()` stable).

---

## WP-09 — RaidService + MatchService

**Depends on:** WP-08.
**Files:** `server/services/RaidService.luau`, `server/services/MatchService.luau`,
`shared/LootMath.luau`.

**Do (`LootMath` — pure):** implement Section 6 steal cap + partial-loot + trophy delta functions.

**Do (`MatchService`):**
- `getTargets(player) -> {RaidTargetInfo}`: all other occupied plots where owner online, not
  shielded, not raid-locked, not in same-target lockout for this attacker; annotate trophies and
  a coarse unbanked tier ("low/med/high" — never exact numbers). Always append a bot entry.
- Same-target lockout registry `{ [attackerUserId..":"..plotId] = expiresAt }`.

**Do (`RaidService`):**
- Per-attacker raid state machine per Section 5 phases. `StartRaid` handler:
  - Validate (squad ≥1 complete creature, target valid via MatchService, attacker not already raiding,
    target not locked). Bot path when `targetPlotId == nil`.
  - Lock defender plot, cancel attacker shield, snapshot defender squad via CreatureService
    (or BotService), snapshot defender Unbanked at raid start (loot computed from the snapshot so
    banking mid-raid can't zero it; actual transfer clamped to current balance at resolve).
  - Teleport attacker character to target plot's viewing pad (add small `ViewPad` to plot model in WP-07).
  - Start CombatService encounter; relay events to attacker (`CombatEvents`) and, if online, defender.
  - Relay `RaidStateChanged` at each phase + command cooldowns.
- `SquadCommand` handler → CombatService.applyCommand (validate ownership + cooldown; server clock).
- On finish: compute loot (LootMath) if attacker won or partial credit; `EconomyService.transferSteal`;
  trophies via LootMath (bots give fixed +8/-4, no steal from bots — bot raids award generated loot
  `= 30% of cap` instead); apply defender shield (15 min) if defender lost; write defender `RaidLog`
  entry + fire `DefenseReport` if online; set same-target lockout; unlock plot; teleport attacker home;
  fire `RaidResult`; quest progress ("raid_win", "commands").
- Defender logout mid-raid: raid continues against the snapshot (models already spawned).
- Attacker logout: retreat + resolve as loss.

**Accept:** two Studio clients: A raids B, B watches health bars fall, loot transfers within caps,
B gets a shield and a defense report, A cannot re-raid B for 10 min, both profiles stay consistent
after both relog.

---

## WP-10 — Client UI suite

**Depends on:** WP-03; integrates against Section 3 payloads only (can be built in parallel
with WP-05..09 using the contracts).
**Files:** all `client/controllers/*` except Onboarding.

All UI is code-built ScreenGuis under one root (`UIController` owns a `ScreenGui "FoodFreaksUI"`,
`ResetOnSpawn = false`, ZIndexBehavior Sibling). Style: rounded corners (UICorner 10),
chunky food-color palette, GothamBold, TextScaled, min touch target 44×44 px. Every panel must
fit a 16:9 phone (test with device emulator at 667×375).

- **`UIController`:** root gui, layered frames (HUD layer, Panel layer, Overlay layer), `open(panelId)`
  with exclusive panels, `Notify` toasts (top-center, queue, 2.5s), server-clock sync helper
  (`serverNow()` using `workspace:GetServerTimeNow()`).
- **`BaseHudController`:** persistent HUD — top-left currency chips (banked 🧺, unbanked 🍅 with
  "stealable!" tooltip styling, trophies 🏆) driven by `CurrencyChanged`; bottom buttons:
  Freaks (builder), Raid (target list), Quests; base panel (from `BaseState`): production progress bar,
  Collect / Bank buttons (fire remotes), upgrade rows with cost + level pips; shield timer chip when
  `shieldUntil > now`.
- **`BuilderController`:** full-screen panel; 3 creature tabs; center: viewport preview —
  build a display rig client-side with `BuildVisuals` from the current build (needs part defs +
  the client's inventory from `ProfileLoaded`/`InventoryChanged`/`CreatureChanged`); 5 slot buttons
  around the preview showing equipped part icons (colored square by rarity); right: scrolling
  inventory filtered by selected slot, sorted rarity desc, each row = name, rarity color bar,
  stats, trait chip, Equip/Discard buttons (discard confirms); stats footer: HP/ATK/SPD + power +
  synergy chips (from `CreatureChanged`); dice button to reroll name; incomplete-creature warning.
- **`RollController`:** fridge flow — when `RollResult` arrives play a 1.6s reveal: fridge shake
  (camera-light), doors open, part model (BuildVisuals) spins on a pedestal viewport, rarity color
  burst + name + trait; Epic+ gets extended flare + sound; "Roll again (25 🍅)" button; odds table
  button showing the exact percentages from the payload. Roll button disabled while animating.
- **`RaidHudController`:** target panel from `RaidTargets` (rows: name, trophies, loot tier,
  shield/lock badges, Attack button; bot row always present); during `Active` phase: top timer bar
  (endsAt vs serverNow), combatant health bars list (attackers green / defenders red / pantry bar),
  driven by `RaidStateChanged` + `CombatEvents`; results screen from `RaidResult` (win/lose banner,
  loot count-up, trophy delta, Continue).
- **`SquadCommandController`:** during Active phase, 3 big buttons (Focus/Rally/Retreat) bottom-center
  with radial cooldown overlays (from `commands` readyAt map); Focus enters target-pick mode
  (tap a health bar row); fires `SquadCommand`.
- **`EffectsController`:** listens to `CombatEvents`: floating damage numbers (BillboardGui pool,
  max 40 live), crit styling, death poof (ParticleEmitter burst), status icons above heads,
  pantry hit shake. Also roll-reveal particle helpers used by RollController.
- **`AudioController`:** preloaded `Sound` instances from Roblox library ids (pick free UI/impact
  sounds); hooks: roll reveal per rarity, hit, death, win/lose stingers, UI clicks; respects
  `Settings.Music/Sfx`.
- **`InputController`:** binds prompts already handled server-side; adds keyboard shortcuts
  (B builder, R raid, Q quests, 1/2/3 squad commands during raid); routes to controllers.
- **`MobileController`:** detects touch (`UserInputService.TouchEnabled`); enlarges HUD buttons,
  moves command buttons above thumb zone, disables keyboard hints.

**Accept:** with a stub server (or the real services), every panel opens/closes cleanly at
phone resolution; no `Infinite yield` warnings; UI never mutates gameplay state directly.

---

## WP-11 — Onboarding + QuestService

**Depends on:** WP-05, WP-09, WP-10.
**Files:** `server/services/QuestService.luau`, `client/controllers/OnboardingController.luau`
(+ small server onboarding logic inside QuestService or a dedicated section of RaidService).

**Do (server onboarding):** step chain stored in `profile.Onboarding.Step`, advanced by
`OnboardingStep` remote only in the expected order:
1. `welcome` → force-queue 5 rolls via `RngService.setForcedQueue` (guaranteed: one Rare,
   rest Common/Uncommon covering Head/Body/Arms/Legs + Topping) — client told to open fridge.
2. `first_rolls` → after 5 rolls, prompt equip; server detects creature complete → advance.
3. `first_creature` → grant 50 bonus ingredients; prompt bot raid (tutorial difficulty).
4. `first_raid` → on tutorial raid resolve: mark `Done = true`, grant 100 ingredients,
   fire final `OnboardingState(nil)`.
Skippable: `OnboardingStep("skip")` allowed anytime, marks done (no bonuses).

**Do (`QuestService`):** daily reset (compare `os.date("!*t")` day vs `LastReset`), instantiate
QuestDefinitions progress; `addProgress(player, kind, n)` public API (called by Rng/Economy/Raid/
Creature services — those calls are already specified in their WPs); `ClaimQuest` grants reward to
Unbanked; fires `QuestUpdated` on any change.

**Do (`OnboardingController`):** overlay with arrow/highlight helper (`pointAt(guiObject | worldPart)`),
step captions, dimmed backdrop with cutout, driven entirely by `OnboardingState`; quest panel UI
(list, progress bars, Claim buttons).

**Accept:** fresh profile completes the whole funnel in under 3 minutes hitting the plan's
5s/45s/2min/5min beats; skip works; quests reset across a simulated day change.

---

## WP-12 — Social layer (phase 3 extensions)

**Depends on:** WP-09.
**Files:** `server/services/LeaderboardService.luau`, additions to RaidService/MatchService/UI.

**Do:**
- `LeaderboardService`: OrderedDataStore `"FF_Trophies_v1"`, write player trophies on change
  (throttled 60s) and on leave; `getTop(50)` cached 2 min; new remote pair
  `RequestLeaderboard` / `LeaderboardData` (add to Constants + Section 3 additively).
  Physical leaderboard board on the plaza (SurfaceGui, top 10) + full list in UI.
- Defense reports UI: panel listing `profile.RaidLog`; badge on HUD when new since last view.
- Friend assist v1: `InviteAssist` remote — attacker may invite one friend in-server;
  assistant contributes their **first complete creature** as a 4th attacker (defenders get +1 bot
  creature to compensate); both get full trophy reward, loot split 70/30. Validate friendship via
  `player:IsFriendsWith` (pcall). Add remotes additively.
- Anti-abuse hardening: per-attacker raid frequency cap (max 6 raids / 10 min), loot floor
  protection (defender Unbanked can't go below 50 from raids), alt-farming damper
  (same attacker→defender pair max 3 wins/day counted in defender RaidLog).

**Accept:** leaderboard populates across relogs; assist raid works with 2 Studio clients;
frequency caps enforce.

---

## WP-13 — AnalyticsService

**Depends on:** WP-04.
**Files:** `server/services/AnalyticsService.luau`.

**Do:** `track(player, event: string, props: {}?)` — appends to an in-memory ring buffer per
server; flush pathway v1 = structured `print` lines (`[FF_ANALYTICS] json`) + optional
`RobloxAnalyticsService`? No — use `AnalyticsService` (Roblox) custom events if available behind
pcall, else print. Instrument (calls already live in other WPs; verify coverage):
`session_start`, `onboarding_step`, `roll` (rarity, pity-forced), `creature_complete`,
`raid_start` (bot/pvp), `raid_end` (won, duration, loot, commandsUsed), `quest_claim`,
`upgrade`, `bank`, `session_end` (playtime). Funnel metrics from the plan map 1:1 to these events.

**Accept:** a full session prints a coherent, parseable event stream.

---

## WP-14 — Automated tests

**Depends on:** WP-05..09 (pure modules exist).
**Files:** `wally.toml` (add `[dev-dependencies] testez = "roblox/testez@0.4.1"`), `src/server/tests/*.spec.luau`,
`src/server/tests/TestBootstrap.server.luau` (runs only when `RunService:IsStudio()` and attribute
`RunTests` set on ServerScriptService), map `Packages` in `default.project.json` if wally install introduces them.

**Specs to write (target the pure shared modules):**
- `RollCore.spec`: weights honored over 10k seeded rolls (χ² sanity bounds), every pity guarantee,
  pity reset semantics, forced-queue behavior (via RngService seam if practical).
- `SynergyCore.spec`: documented hand-calc example, incomplete creature ⇒ power 0, synergy at
  exactly 3 traits, rarity multipliers.
- `CombatMath.spec`: damage bounds, crit rate over samples, attack period clamps, status refresh rule.
- `LootMath.spec`: steal cap boundaries, partial loot, trophy clamps, bot rewards.
- `TableUtil.spec`: reconcile fills nested defaults without clobbering data; deepCopy isolation.
- `NameGenerator.spec`: determinism per seed, missing-slot handling.

**Accept:** all specs pass in Studio via TestBootstrap; failures print file+line clearly.

---

## WP-15 — Phase 4–6 backlog (specification only, do not build yet)

Captured so future subagents have direction; each item becomes its own WP when scheduled:

1. **Content expansion:** 3 factions (Sweet/Savory/Frozen) × 5 slots × 5 parts = 75+ parts;
   faction-pure bonus synergies; boss raid events vs scripted mega-creatures; rotating weekly
   part pools in the fridge (config table + time gating).
2. **Polish:** custom walk/attack animations (AnimationController + uploaded anims), particle/audio
   pass, device quality tiers (particle budgets per WP-02-style config), pooling for damage numbers
   and creature models, StreamingEnabled with larger map, accessibility (colorblind-safe rarity
   glyphs, reduced-motion setting).
3. **Monetization (fairness-first):** cosmetics only at launch — kitchen themes, creature nameplates,
   emotes, extra build-preset slots; premium conveniences (auto-collect, +1 daily quest);
   ProcessReceipt with idempotency keys stored in profile (`PurchaseLog`), grant-then-acknowledge,
   restoration on rejoin; **no paid RNG**; if ever added: exact dynamic odds UI + `PolicyService`
   `ArePaidRandomItemsRestricted` gating per Roblox policy.
4. **Live ops:** weekly recipe rotation config, monthly part drops, seasonal events calendar,
   exploit monitoring dashboards from analytics, profile rollback admin tool (versioned DataStore
   keys via `GetVersionAsync`), publish checklist run (skill `workflows/publish-checklist.md`).

---

## Contract changelog

- (empty — append here when contracts change)
- WP-12: Added remotes RequestLeaderboard, LeaderboardData, InviteAssist, AssistAccepted, DefenseReportData, RequestDefenseReport to Constants.Remotes (Section 3 additive).
- WP-12: Added anti-abuse functions to LeaderboardService: checkRaidFrequency, checkAltFarming, applyLootFloor.
