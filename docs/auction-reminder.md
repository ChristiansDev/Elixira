# Auction house reminder

Status: post-MVP. Requested by the project owner.

## Goal

When the player arrives in a city with an auction house, Elixira lists the recommended consumables they do not carry and suggests a visit to the auction house. The reminder can be skipped. After a visit, the player can mark the consumables they did not find so Elixira stops reminding them about those for a while.

## Requirements

| Id | Given / When / Then |
|---|---|
| AR1 | Given the reminder is enabled, when the player arrives in an auction map (`ZONE_CHANGED_NEW_AREA` or `PLAYER_ENTERING_WORLD`) coming from a map that is not one, then Elixira shows the reminder if at least one consumable is missing. Moving inside the same city never shows it again. |
| AR2 | Auction maps are the capital cities of the player's faction (Classic uiMap ids: Stormwind 1453, Ironforge 1455, Darnassus 1457, Orgrimmar 1454, Thunder Bluff 1456, Undercity 1458) plus every map where the player opened the auction house (`AUCTION_HOUSE_SHOW`). Learning covers neutral auction houses and any map id the client numbers differently. At most 20 learned maps are kept. |
| AR3 | A consumable is missing when it is the recommendation of its slot, the bags hold none of it, and it is not snoozed. The reminder lists at most 8, sorted by slot. |
| AR4 | The reminder is not shown more than once every 30 minutes, nor in combat. |
| AR5 | "Skip" closes the reminder and nothing else is asked during that visit. Opening the auction house closes the reminder too, but keeps the visit pending. |
| AR6 | When the player closes the auction house during a pending visit, and consumables are still missing, Elixira asks which ones they did not find. Every row has a checkbox, checked by default. "Don't remind me" snoozes the checked ones for 24 hours; "Close" snoozes nothing. Detection is manual because auction purchases arrive by mail, so the bags cannot tell what was found. |
| AR7 | A setting turns the reminder on or off. Turning it on again clears the snoozed consumables. |
| AR8 | Learned maps, snoozes and the last reminder time are stored per character in `ElixiraDB.auction` and validated on load: wrong types or ranges are dropped, and expired snoozes are removed. Nothing leaves the player's computer. |

## Data

```lua
ElixiraDB.auction = {
  enabled = true,
  maps = { [1446] = true },
  snoozed = { [929] = 1764460800 },
  remindedAt = 1764374400,
}
```

`snoozed` maps an item id to the time (`time()`) when the snooze ends.
