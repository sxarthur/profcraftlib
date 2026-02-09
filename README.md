# ProfCraftLib

ProfCraftLib is a retail-focused World of Warcraft addon library that snapshots profession and recipe knowledge per character and builds account-wide indexing for alt-aware lookups.

## Supported client target

- **Primary target:** Retail Midnight-generation clients (`Interface 120000` in TOC).
- **Compatibility floor:** Defensive fallback paths for older API variants (`X-Compat-MinInterface: 110000`).

## Files

- `ProfCraftLib/ProfCraftLib.toc`: addon metadata, saved variable declarations, file load order.
- `ProfCraftLib/ApiCompat.lua`: API feature-detection and guard wrappers.
- `ProfCraftLib/ProfCraftLib.lua`: entrypoint, events, throttled/debounced scanning, slash/debug commands.
- `ProfCraftLib/DataStore.lua`: schema management, migration, snapshots, aggregate and account index build.
- `ProfCraftLib/ProfessionScanner.lua`: profession and recipe enumeration logic.
- `ProfCraftLib/IdResolver.lua`: ID normalization for skill lines, recipes/spells, and source IDs.

## Data schema

`SavedVariables: ProfCraftLibDB`

- `schemaVersion`: currently `2`.
- `meta`: addon load metadata.
- `characters[guid]`: full snapshot per character.
- `aggregate[guid]`: compact per-character summary for quick alt overviews.
- `index.byRecipe[recipeID][guid]`: account-wide dedup map of which alts have a recipe.
- `index.byProfession[skillLineID][guid]`: account-wide map of profession ownership and rank.
- `index.meta`: last rebuild timestamp/version + character count.

`SavedVariablesPerCharacter: ProfCraftLibCharDB`

- `lastSnapshot`: latest local character snapshot.
- `lastScanAt`: local scan timestamp.
- `schemaVersion`: mirror of account schema version.

## Scan triggers and debounce/throttle behavior

Scans are requested on:

- `PLAYER_LOGIN`
- `PLAYER_ENTERING_WORLD`
- `SKILL_LINES_CHANGED`
- `TRADE_SKILL_LIST_UPDATE`
- `TRADE_SKILL_DATA_SOURCE_CHANGED`
- `TRADE_SKILL_SHOW`
- `CHAT_MSG_SKILL`

Behavior:

- Debounced with a `2s` gate.
- Queued through a short timer (`0.25s`) to absorb bursts.
- Snapshot fingerprinting skips redundant full writes when data has not changed.

## API compatibility strategy

`ApiCompat.lua` provides wrappers with feature detection:

- AddOn metadata: `C_AddOns.GetAddOnMetadata` with legacy fallback.
- Profession lines: modern `C_TradeSkillUI.GetAllProfessionTradeSkillLines` fallback to legacy `GetProfessions` APIs.
- Recipes: guarded modern calls (`GetFilteredRecipeIDs`, `GetRecipeInfo`), safe fallback behavior when unavailable.
- Scheduling: uses `C_Timer.After` if available, direct fallback otherwise.

## Slash/debug commands

- `/pcl scan` or `/pcl rescan`: force a scan.
- `/pcl dump`: print compact summary for current character.
- `/pcl export`: print full current snapshot in chunked serialized output.
- `/pcl debug on|off`: toggle debug messages.
- `/pcl prune`: prune stale account entries (default retention logic in datastore).

## Validation checklist (in-game)

1. Log into Character A, run `/pcl scan`, then `/reload`.
2. Run `/pcl dump` and verify professions/ranks still present.
3. Learn a recipe, confirm scan updates output and `index.byRecipe` changes.
4. Switch to Character B and run `/pcl scan`.
5. Confirm both characters appear in `aggregate` and `index.byProfession`.
6. Run `/pcl prune` after aging test data to confirm stale cleanup + index rebuild.

## What to do next

1. Add optional LibSerialize/LibDeflate export pipeline for machine-readable snapshots.
2. Add a tiny UI panel (or DataBroker feed) for account-wide profession/recipe query debugging.
3. Add automated regression checks using WoW API stubs (busted/luaunit) for migrations and fingerprint logic.
4. Extend source linkage extraction if Blizzard exposes richer source APIs for profession recipes in future builds.
