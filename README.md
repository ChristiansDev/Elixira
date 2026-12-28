<p align="center"><img src="docs/logo.png" alt="Elixira logo" width="160"></p>

# Elixira

A World of Warcraft addon for **WoW Forever** that recommends the right consumables for your level, class, spec and professions, so you keep your stats as high as possible while you level.

## Features

- **One recommendation per slot.** You get the best health potion, mana potion, elixir of each kind, flask, scroll, food, bandage and weapon buff you can use right now.
- **Tooltips.** Item tooltips get one extra line: recommended, outclassed (and by what), not useful for your class, or not usable. Nothing in the original tooltip is replaced.
- **Professions.** If one of your professions makes the recommended item, Elixira says so. When you know the recipe it also lists the materials missing from your bags. When you don't know it yet, it tells you the recipe is available for your skill.
- **Level-up notice.** When you level up, a chat message lists any new recommendations. Nothing is printed if there are none.
- **Elemental resistances.** A Resistances section lists the potions and elixirs that protect you from fire, nature, frost, shadow, arcane and holy damage, grouped by element. It shows every one your class and faction can use, with its required level; the ones you can't use yet are dimmed. Each row says how much it protects: resistance points (for example `+50 resistance`) or damage absorbed (`Absorbs 1300 damage`), and the strongest one you can use of each kind is marked. These are situational, so they never crowd your recommendations; their tooltip points you to the Resistances section instead.
- **Panel and minimap icon.** A dark, flat panel with a section sidebar (Recommendations, Resistances, Sets and Settings). Recommendations are grouped by category in a scrolling list; click a category header to fold or unfold it (remembered per character). Each row shows level, how many you carry and crafting status, and filter chips narrow the list. The header shows your character's name and level.
- **Use with one click.** Click an item in the panel to use it from your bags. The `+` button at the end of the row shows its reagents and recipe. The panel closes when you enter combat, because the game blocks these buttons in combat.
- **Drinkable sets.** Group elixirs, flasks and buff potions into named sets (Leveling, Raid, Dungeon, Battleground...) to drink before you start. Health and mana potions are left out. Each set becomes a character macro (`ELX <name>`) that you drop on your action bar and bind to a key. The macro is a queue: each key press drinks the next item, and one on cooldown waits until you press again. Potions always go last so a shared potion cooldown never blocks your elixirs. The queue restarts when you leave combat. Macros can't be changed in combat, so edit sets out of combat.
- **Expiry warning.** A chat and on-screen warning when an elixir, flask, scroll, food buff or weapon enhancement is about to run out (20 seconds by default, adjustable with a slider in Settings or with `/elx warn <seconds>`). It also works in combat: the game hides buffs from addons in combat, so Elixira keeps counting down from the last time it could read them.
- **Whole class, sorted by spec.** You see every consumable that helps any spec of your class, so a Retribution paladin still finds the defense elixir. Your current spec decides the order and the top pick of each slot. It is detected from your talents, including dual spec, and you can also set it by hand.
- **Update notice.** When another player in your guild, party, raid or battleground has a newer Elixira, a chat message tells you once per session where to download it. Addons can't make web requests, so copies of Elixira share only their version number (`VER:1.2.3`) through hidden addon messages. Turn the notice off in Settings.
- **Localized.** English and Spanish (Spain and Latin America) for now. Other languages fall back to English.

## Usage

| Command | What it does |
|---|---|
| `/elixira` or `/elx` | Open or close the panel |
| `/elx list` | Print your recommendations in chat |
| `/elx config` | Open the settings |
| `/elx spec <name>` | Sort by a spec of your choice, for example `/elx spec frost` |
| `/elx spec auto` | Detect your spec from your talents again |
| `/elx warn <seconds>` | Warn this many seconds (5 to 60) before a consumable buff expires |
| `/elx warn off` | Turn the expiry warning off |
| `/elx version` | Print your version and, if known, the newest one |

Elixira can only read the recipes you know while a profession window is open. Open each crafting profession once so it can remember them.

## Privacy and security

- The addon makes no network requests. The only thing it sends to other players is its own version number, through addon messages to your guild and group. Messages it receives are strictly validated and never printed as is.
- It saves only its own settings, your drinkable sets and the recipes your character knows, in `ElixiraDB`, per character. It creates or edits only macros whose name starts with `ELX `.
- Saved data is validated on load. A corrupted file falls back to the defaults instead of breaking the addon.
- Stat weights are curated by hand, using Wowhead's WoW Forever stat priority guides as a manual reference. Nothing is scraped from Wowhead.

## Development

Requirements: Lua 5.1, [busted](https://lunarmodules.github.io/busted/) and [luacheck](https://github.com/lunarmodules/luacheck). On Ubuntu: `sudo apt-get install lua5.1 lua-busted lua-check`.

```sh
busted
luacheck .
```

The code is split into `Domain/` (pure Lua, no game API), `Adapters/` (game API), `UI/` and `Data/`. See [CONTEXT.md](CONTEXT.md) for the domain language and conventions, [docs/plan-mvp.md](docs/plan-mvp.md) for the MVP plan and [docs/modos-y-uso-rapido.md](docs/modos-y-uso-rapido.md) for one-click use, expiry warnings and scrolls, [docs/resistencias-elementales.md](docs/resistencias-elementales.md) for elemental resistances, and [docs/consumibles-que-faltaban.md](docs/consumibles-que-faltaban.md) for crit, max mana and curated items (all in Spanish).

To try the addon in game without packaging, put LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and LibDBIcon-1.0 in `Libs/`. They are not committed. Without them the addon still works, just without the minimap icon. The in-game test list is in [docs/checklist-juego.md](docs/checklist-juego.md).

### Consumable data

`Data/Consumables.lua` is generated from the game client's DB2 tables, published by [wago.tools](https://wago.tools), using the TypeScript generator in [`tools/generate-data`](tools/generate-data). Do not edit it by hand. Manual fixes go in `tools/generate-data/overrides.json`.

To regenerate it, run the **Generate consumable data** workflow from the Actions tab. Leave the build empty to use the latest WoW Forever build listed by wago.tools, or type one, for example `1.60.1.70959`. The workflow also runs every Monday. It opens a pull request only when the data changes.

Generator tests:

```sh
cd tools/generate-data
npm ci
npm test
npm run typecheck
```

### Test builds

To try a branch in game before merging it, for example the branch of a pending pull request, run the **Test build** workflow from the Actions tab and type the branch name (a tag or commit also works). It lints and tests that branch, packages it with the same packager as a release, and uploads the result as a workflow artifact. Nothing is published to GitHub Releases or CurseForge.

When the run finishes, download the `Elixira-test-<commit>` artifact from the run summary, unzip it and copy the `Elixira` folder into your WoW Forever client's `Interface/AddOns` folder, replacing the old one. The in-game version shows the commit it was built from. Artifacts expire after 14 days.

### Releasing

Pushing a tag like `v1.0.0` runs `.github/workflows/release.yml`. It lints and tests the addon, then packages it with the [BigWigsMods packager](https://github.com/BigWigsMods/packager) and creates a GitHub release. It also uploads to CurseForge when the `CF_API_KEY` repository secret and the `## X-Curse-Project-ID` line in `Elixira.toc` are set.

## Status

In development. The MVP is almost complete.

## License

[MIT](LICENSE)
