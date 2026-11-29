<p align="center"><img src="docs/logo.png" alt="Elixira logo" width="160"></p>

# Elixira

A World of Warcraft addon for **WoW Forever** that recommends the right consumables for your level, class, spec and professions, so you keep your stats as high as possible while you level.

## Features

- **One recommendation per slot.** You get the best health potion, mana potion, elixir of each kind, flask, food, bandage and weapon buff you can use right now.
- **Tooltips.** Item tooltips get one extra line: recommended, outclassed (and by what), not useful for your spec, or not usable. Nothing in the original tooltip is replaced.
- **Professions.** If one of your professions makes the recommended item, Elixira says so. When you know the recipe it also lists the materials missing from your bags. When you don't know it yet, it tells you the recipe is available for your skill.
- **Recipe vendors.** Every time you open a merchant window, Elixira remembers which recipes of its catalog that merchant sells, with its zone and coordinates. When a recommended item needs a recipe you don't know, the panel details show up to three merchants of your faction (or neutral) that sell it. The addon also ships the vendors other players shared.
- **Level-up notice.** When you level up, a chat message lists any new recommendations. Nothing is printed if there are none.
- **Panel and minimap icon.** The panel shows the full list with level, how many you carry and crafting status.
- **Spec-aware.** Your spec is detected from your talents, including dual spec. You can also set it by hand.
- **Localized.** English and Spanish (Spain and Latin America) for now. Other languages fall back to English.

## Usage

| Command | What it does |
|---|---|
| `/elixira` or `/elx` | Open or close the panel |
| `/elx list` | Print your recommendations in chat |
| `/elx config` | Open the settings |
| `/elx spec <name>` | Use a spec by hand, for example `/elx spec frost` |
| `/elx spec auto` | Detect your spec from your talents again |
| `/elx vendors` | Copy the recipe vendors you found, to share them |

### Sharing recipe vendors

Type `/elx vendors`, press Ctrl+C and paste the text in a new [Recipe vendors issue](https://github.com/ChristiansDev/Elixira/issues/new?template=recipe-vendors.yml). After review they ship in the next release for everyone. The text only has merchants and the recipes they sell.

Elixira can only read the recipes you know while a profession window is open. Open each crafting profession once so it can remember them. Recipe vendors are learned the same way: visit merchants and Elixira remembers the ones that sell recipes.

## Privacy and security

- The addon makes no network requests. It saves only its own settings and the recipes your character knows, in `ElixiraDB`, per character, and the recipe merchants you visited (NPC name, zone, coordinates and recipes sold), in `ElixiraVendors`, for the whole account. Nothing about other players is read or stored. Sharing vendors is always a manual copy and paste; the addon never sends them.
- Saved data is validated on load. A corrupted file falls back to the defaults instead of breaking the addon.
- Stat weights are curated by hand, using Wowhead's WoW Forever stat priority guides as a manual reference. Nothing is scraped from Wowhead.

## Development

Requirements: Lua 5.1, [busted](https://lunarmodules.github.io/busted/) and [luacheck](https://github.com/lunarmodules/luacheck). On Ubuntu: `sudo apt-get install lua5.1 lua-busted lua-check`.

```sh
busted
luacheck .
```

The code is split into `Domain/` (pure Lua, no game API), `Adapters/` (game API), `UI/` and `Data/`. See [CONTEXT.md](CONTEXT.md) for the domain language and conventions, and [docs/plan-mvp.md](docs/plan-mvp.md) for the MVP plan (in Spanish).

To try the addon in game without packaging, put LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and LibDBIcon-1.0 in `Libs/`. They are not committed. Without them the addon still works, just without the minimap icon. The in-game test list is in [docs/checklist-juego.md](docs/checklist-juego.md).

### Recipe vendor data

`Data/RecipeVendors.lua` is generated from `tools/generate-data/vendors.json`. To add the text of a Recipe vendors issue, save it to a file and run, from `tools/generate-data`:

```sh
npm run vendors -- --input export.txt
```

The text is validated strictly and only recipes of the catalog are kept. Review the diff before opening the pull request.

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

### Releasing

Pushing a tag like `v1.0.0` runs `.github/workflows/release.yml`. It lints and tests the addon, then packages it with the [BigWigsMods packager](https://github.com/BigWigsMods/packager) and creates a GitHub release. It also uploads to CurseForge when the `CF_API_KEY` repository secret and the `## X-Curse-Project-ID` line in `Elixira.toc` are set.

## Status

In development. The MVP is almost complete.

## License

[MIT](LICENSE)
