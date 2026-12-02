# GW2 UI: Vanilla 1.12.1 flavor (ClassicAPI)

This flavor runs GW2 UI on the original 1.12.1 client with the
[ClassicAPI](https://github.com/brues-code/ClassicAPI) dll. ClassicAPI reads `GW2_UI_ClassicAPI.toc` in
preference to `GW2_UI.toc`, so the Blizzard clients are unaffected.

## How it is put together

The flavor reuses the Classic Era code path (`Libs\Classic`, `Core`, `Games\ClassicShared`, `Games\Classic`)
and wraps it:

| File | Purpose |
|---|---|
| `Compat\api.lua` | Sets `GW.Vanilla`, defines the project constants, and implements the Era API functions that have a 1.12 equivalent. |
| `Compat\generated.lua` | Generated. Era GlobalStrings missing on 1.12, inert stubs for Era-only functions, namespaces and enum values. |
| `Compat\widgets.lua` | Adds missing widget methods (`IsForbidden`, `SetIgnoreParentAlpha`, `ClearNormalTexture`, ...) to the 1.12 widget types. |
| `Compat\textures.lua` | Rewrites `.png` / `.jpg` texture paths to the extension-less form, so the client loads the converted TGA. |
| `Compat\secure.lua`, `Compat\templates.xml` | `SecureHandler*` templates and snippets (`_onstate-*`, `_onclick`, `WrapScript`, frame refs), `HybridScrollFrame`. |
| `vanilla.lua` | Loaded last. Switches off modules 1.12 cannot support and isolates every module loader with `pcall`. |

Everything in `Compat` is defined only when it is still `nil`, so a newer ClassicAPI that adds the real
function always takes precedence.

## Textures

The 1.12 client reads BLP and uncompressed TGA only, power-of-two, at most 1024 px. Run

    python tools/vanilla_textures.py

after adding or changing PNG/JPG art. It writes a TGA next to every PNG/JPG (listed in
`Textures/.vanilla-generated.txt`) and re-saves RLE-compressed TGAs uncompressed. `--clean` removes the
generated files again.

Masks: ClassicAPI multiplies a masked texture by the mask's colour, so masks are written white (a texture the
code uses as a mask without "mask" in its name goes into `MASKS_BY_USE`). It has no `CLAMPTOWHITE` either; the
status bar ramps (`hud/barmask/ramp`) get a transparent last column and the bars clip with the ramp alone.

## XML texture colours

A `<Color>` inside a `<Texture file="...">` tints the texture on modern clients and is ignored by 1.12. After
changing XML run

    python tools/vanilla/xml_colors.py

It writes `Compat\xmlcolors.lua` (per template and per named frame: the texture's parentKey path and colour);
`Compat\frames.lua` applies it after `CreateFrame` with such a template and, for the frames the XML creates,
when GW2 UI has loaded.

## Sizes

On 1.12 `GetWidth`/`GetHeight` of a frame sized by its anchors come multiplied by its effective scale, and a
frame with a template size that its anchors override returns the template size. Layout code uses
`GW.GetUnscaledSize/Width/Height` (`Core\API\utils.lua`), which reads the laid out edges on Vanilla.

## In game

`/gw2vanilla` prints the ClassicAPI version, every module that failed to start (with the error), and the
modules that are switched off on this client.

Not available on 1.12: player aura bar (needs `SecureAuraHeaderTemplate`), raid/group grid frames (needs
`SecureGroupHeaderTemplate`), totem multi-cast bar, edit mode, world event timers, and the skins for frames
that do not exist in the 1.12 interface.

## Load order and file paths

1.12 cannot load `<Script file="..\x.lua"/>` from an XML file (ClassicAPI joins the value onto the XML's folder
but does not collapse the `..`), and it does not accept `/` as a path separator. `GW2_UI_ClassicAPI.toc`
therefore lists the shared Load.xml files that use such paths flattened into plain TOC lines. That list is
generated; after merging upstream changes run

    python tools/vanilla/build_toc.py      # rewrite the file list of GW2_UI_ClassicAPI.toc
    python tools/vanilla/paths.py          # report any path on the load path 1.12 cannot resolve
    python tools/vanilla/fix_xml_paths.py  # turn "/" into "\" in the XML file="" attributes (textures)

1.12 does not accept `/` in a texture or font path either; a texture with one is drawn solid green.
`Compat\widgets.lua` fixes the paths passed to texture, font and backdrop setters at run time.

The client writes load failures to `Logs\FrameXML.log` ("Error loading ...", "Couldn't open ...").

## Regenerating `generated.lua`

`tools/vanilla` holds the static analysis used for the port. It needs reference checkouts in
`tools/vanilla/work` (or `GW2_VANILLA_WORK`): `capi-src` (ClassicAPI), `twui` (a 1.12 FrameXML export) and
`gs/classic_era_Resources_GlobalStrings_enUS.lua`.

    python tools/vanilla/provided.py                      # what 1.12 + ClassicAPI provide
    python tools/vanilla/classify.py GW2_UI.toc           # what the Era code path uses and is missing
    python tools/vanilla/gen.py GW2_UI.toc Games/Vanilla/Compat/generated.lua
    python tools/vanilla/scan2.py GW2_UI_ClassicAPI.toc summary

## Offline smoke test

`tools/vanilla/harness.py` loads the stock 1.12 FrameXML, ClassicAPI's Lua layer and this addon into a Lua 5.1
runtime (`pip install lupa`) on top of a small UI emulator (`wow.lua`, `world.lua`), fires the login events and
prints every error plus the modules the safe loader skipped. It uses the same reference checkouts as the
generator. It is an emulator, not the client: errors inside ClassicAPI's own ScrollBox/Menu code are artifacts.

    python tools/vanilla/harness.py --max 20 --tb 4

## Bag search

1.12 has no `SetItemSearch`, `info.isFiltered` or `INVENTORY_SEARCH_UPDATE`. `Compat/api.lua` defines
`SetItemSearch` (keeps a lower-case query and refreshes the GW bag and bank containers) and wraps
`C_Container.GetContainerItemInfo` to set `isFiltered` from the item name. `isFiltered` is written on every
call, because ClassicAPI may return a reused table. `BagSearchBoxTemplate` (`Compat/templates.xml`) calls
`GW2_UI_VanillaBagSearch` from `OnTextChanged`, which 1.12 fires on the next frame rather than inside
`SetText`. The bridged `searchOverlay` on item buttons is a black 0.8 alpha layer (`Compat/frames.lua`).

## Stubs that hide a 1.12 function

`generated.lua` fills every API member ClassicAPI lacks with a no-op. Shared code often reads
`C_X and C_X.Name or LegacyName` once at load, so a stubbed `C_X.Name` hides a working 1.12 global without
any error. `Compat/api.lua` (loaded before `generated.lua`) sets these to the 1.12 functions:
`C_Reputation.SetWatchedFactionByIndex/ExpandAllFactionHeaders/ToggleFactionAtWar`,
`C_PaperDollInfo.GetInventorySlotInfo`, and `C_QuestLog.GetQuestObjectives/IsComplete/GetRequiredMoney/
GetNumQuestLogEntries/GetNumQuestWatches/GetSelectedQuest/ShouldShowQuestRewards/GetQuestTagInfo`.
To find more, compare every member listed in `generated.lua`'s `NS(...)` calls with the shared no-op in game.

Related 1.12 gaps in the same file:
- `GetQuestLogTitle` gets the Era 8th value (quest id) from `C_QuestLog.GetQuestIDForLogIndex`.
- `GetCVar/SetCVar("autoQuestWatch")` read the 1.12 UI variable `AUTO_QUEST_WATCH`. Without it the quest
  tracker showed no quest at all.
- `GetQuestLogRequiredMoney(index)` selects the quest for the read (1.12 ignores the index).
- `C_Reputation.GetFactionDataByIndex` takes the header flags from `GetFactionInfo` (ClassicAPI reports
  no headers and nothing for "Other").
