# Recipe vendors learned in game

Status: post-MVP, first improvement. Source: [specification](https://claude.ai/artifact/TzcM7S6dQxKYLvTZJ88a57), phase 3 "where to buy recipes".

## Goal

When the profession advisor shows a consumable whose recipe the player does not know yet, it tells them which merchant sells that recipe and where. The addon learns this by itself: every time the player opens a merchant window, it remembers which known recipes that merchant sells.

## Requirements

| Id | Given / When / Then |
|---|---|
| RV1 | Given a merchant that sells recipe items of the catalog, when the player opens its window (`MERCHANT_SHOW` or `MERCHANT_UPDATE`), then Elixira stores the NPC id, name, faction, map id, coordinates and those recipe items. |
| RV2 | Only recipe items used by `Data/Consumables.lua` are stored. A merchant that sells none of them is not stored. |
| RV3 | Only NPCs are stored (`Creature` GUIDs). Nothing about players is read or stored. |
| RV4 | A second visit merges the recipes and updates name, faction, map and coordinates. It never forgets a recipe, because limited stock can be sold out. |
| RV5 | Data is account wide (`ElixiraVendors`), because vendors are the same for every character. It is validated on load: wrong types or ranges are dropped, so a corrupt file never breaks the addon. |
| RV6 | In the panel details, under "Learned from <recipe>", Elixira lists up to 3 known sellers of that recipe, with zone and coordinates, only when the player does not know the recipe. Sellers of the opposite faction are hidden; neutral ones are shown. |
| RV7 | Nothing leaves the player's computer on its own. No addon messages, no network. Sharing is always a manual copy and paste. |
| RV8 | The addon ships curated vendors in `Data/RecipeVendors.lua`. The panel uses them merged with the learned ones: recipes add up and the learned location wins, because it is what the player saw. |
| RV9 | `/elx vendors` opens a window with the learned vendors as one line of text, selected and ready to copy. The text can't be edited. With no vendors it says so in chat. |
| RV10 | The curation tool (`npm run vendors -- --input export.txt` in `tools/generate-data`) treats the text as untrusted: size limit, strict format, ids and coordinates in range, names limited to letters, digits, spaces and `'.-`. It keeps only recipes of the catalog and writes `vendors.json` plus `Data/RecipeVendors.lua`. |

## Sharing flow

Chosen by Chris on 2026-11-29: export and ship with the addon.

1. A player types `/elx vendors`, copies the text and opens a **Recipe vendors** issue on GitHub (issue form in `.github/ISSUE_TEMPLATE`).
2. A maintainer saves the text to a file and runs `npm run vendors -- --input that-file.txt` in `tools/generate-data`.
3. The diff of `Data/RecipeVendors.lua` is reviewed in a pull request and ships with the next release.

Export format: `ELXV1:` followed by entries separated by `;`, each `npcId,faction,mapId,x,y,recipe+recipe,name`, where faction is `A`, `H` or `N` and empty fields mean unknown. The name goes last and has `,;:|` and control characters removed.

## Data

```lua
ElixiraVendors = {
  version = 1,
  vendors = {
    [1234] = { name = "Example Merchant", faction = "Neutral", mapId = 1439, x = 50.6, y = 18.2, recipes = { [3396] = true } },
  },
}
```

Coordinates are percentages of the zone map with one decimal, taken from the player's position while the merchant window is open.
