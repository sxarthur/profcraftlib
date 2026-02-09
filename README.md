# ProfCraftLib

ProfCraftLib is a retail-focused World of Warcraft addon library that snapshots profession and recipe knowledge for each character, then builds an account-wide alt index.

## Supported client target

- **Primary target**: Retail Midnight-generation clients (`Interface 120000` in TOC).
- **Compat floor**: Defensive fallback paths for late Dragonflight/War Within API variations (`X-Compat-MinInterface: 110000`).

## Files

- `ProfCraftLib/ProfCraftLib.toc`: addon metadata, saved variable declarations, and load order.
- `ProfCraftLib/ProfCraftLib.lua`: entrypoint, event registration, scan debouncing, slash commands.
- `ProfCraftLib/DataStore.lua`: schema init, migrations, per-character snapshots, account aggregate index.
- `ProfCraftLib/ProfessionScanner.lua`: profession and recipe enumeration via modern + fallback APIs.
- `ProfCraftLib/IdResolver.lua`: normalization for skill line IDs, recipe IDs, spell IDs, and source linkage IDs.

## Data schema

Top-level account database (`SavedVariables: ProfCraftLibDB`):

```lua
ProfCraftLibDB = {
  schemaVersion = 1,
  meta = {
    lastLoadedVersion = "0.1.0",
    lastLoadedAt = <unixTime>,
  },
  characters = {
    [guid] = {
      identity = { guid, name, realm, faction, class, level },
      lastScanAt = <unixTime>,
      lastSeenAt = <unixTime>,
      version = "0.1.0",
      professions = {
        [skillLineID] = {
          skillLineID, professionName, rank, maxRank,
          recipes = {
            {
              recipeID, spellID,
              recipeName,
              categoryID, categoryName, groupID,
              learned,
              source = {
                sourceType, trainerID, discoveryID, itemID, questID, unlockID,
              },
            },
          },
        },
      },
    },
  },
  aggregate = {
    [guid] = {
      identity = {...},
      lastSeenAt,
      lastScanAt,
      version,
      professions = {
        [skillLineID] = {
          professionName,
          rank,
          maxRank,
          knownRecipeCount,
          recipeIDs = { ...deduped... },
        },
      },
    },
  },
}
```

Per-character cache (`SavedVariablesPerCharacter: ProfCraftLibCharDB`) stores only the most recent local snapshot for quick debug checks.

## Scan triggers and debounce

Scans are requested from:

- `PLAYER_LOGIN`
- `PLAYER_ENTERING_WORLD`
- `SKILL_LINES_CHANGED`
- `TRADE_SKILL_LIST_UPDATE`
- `TRADE_SKILL_DATA_SOURCE_CHANGED`
- `TRADE_SKILL_SHOW`
- `CHAT_MSG_SKILL`

Requests are debounced (`2s` gate + `C_Timer.After`) to avoid redundant writes while profession data updates in bursts.

## API compatibility strategy

- Uses `C_TradeSkillUI.GetAllProfessionTradeSkillLines()` and `C_TradeSkillUI.GetFilteredRecipeIDs()` when present.
- Falls back to legacy `GetProfessions()` / `GetProfessionInfo()` where modern APIs are missing.
- Access to optional recipe fields is guarded and normalized through `IdResolver`.

## Slash/debug commands

- `/pcl scan` or `/pcl rescan`: force snapshot scan.
- `/pcl dump`: print compact summary for current character.
- `/pcl export`: emit serialized snapshot to chat in chunks.

## Validation checklist (in-game)

Run this sequence to validate persistence and alt aggregation:

1. Log in on a primary crafter, run `/pcl scan`, then `/reload`.
2. Confirm `/pcl dump` still reports expected profession count/levels.
3. Learn or unlearn a recipe and verify event-driven auto-rescan updates data.
4. Log out and switch to an alt with different professions.
5. Run `/pcl scan` and confirm both GUID entries exist in `ProfCraftLibDB.aggregate`.
6. Verify `lastSeenAt` changes on active characters and stale entries can be pruned later.

> Note: fully verifying source linkage fields (trainer/discovery/item/quest/unlock) depends on which values Blizzard exposes per-recipe on your client build.
