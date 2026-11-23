# Don't Be Fooled (WoW Forever)

<img src="art/export/logo-400.png" width="128" align="right" alt="Goblin in front of a gold coin">

A World of Warcraft Forever addon that shows what any gear enchant really costs, without the Enchanting profession:
every reagent priced listing by listing at the auction house, minus what your characters already own.

- Every gear enchant, sorted by slot, searchable by name or description (and by English name on other languages).
- Click an enchant to see its reagents, quantities, prices and total; the formula price is shown apart.
- Targeted auction house searches (no full scan) with a per-listing breakdown such as `5x 50c | 2x 55c | 3x 78c`.
- After a search, the reagents open one by one in the auction house's Buy screen with the quantity filled in
  (a bar with Next in the addon window); clicking a reagent row opens just that one. The Buy click stays yours.
- Stock in bags, bank and mail of all characters is subtracted: from TradeSkillMaster, or recorded by the addon
  itself per character (same realm and faction) when TSM is not installed.
- Price estimates from TradeSkillMaster, then Auctionator, then the addon's own record of its latest searches
  (shown with how old the price is), so it works with neither installed.
- "My list": one enchant per slot, searched all at once with reagents added together.
- Minimap button, 11 languages.

The player-facing description is in [docs/curseforge-description.md](docs/curseforge-description.md).

## Install

Download the release from CurseForge and unzip it into `World of Warcraft\_forever_\Interface\AddOns\`
(it contains a `DontBeFooled` folder). The repository itself is the addon folder plus dev files (`tools`, `tests`,
`art`, `docs`) that `.pkgmeta` leaves out of releases.
TradeSkillMaster or Auctionator are optional; with neither, prices come from your own searches in the addon.

Commands: `/dbf` (window), `/dbf minimap` (hide/show button), `/dbf price <TSM expression>`.

## Development

Requires Node.js. Lua code is tested with [fengari](https://github.com/fengari-lua/fengari) (no Lua install needed).

```powershell
cd tools; npm install; cd ..
node tools/runlua.js tests/run_all.lua        # Lua unit tests
node tools/runlua.js tests/parse_all.lua      # syntax check of every addon file
node --test tools/gen-enchants.test.js        # data generator tests
```

- `tools/gen-enchants.js <ForeverRecipes/Data/Recipes.lua> Data/Enchants.lua` regenerates the enchant list
  (build time only; ForeverRecipes is not a runtime dependency).
- `tools/export-art.js` renders `art/goblin-coin.svg` into the CurseForge PNGs and the in-game `Media/Logo.tga`.
- `tools/deploy.ps1` copies the addon into the local game folder (edit the path inside for your install).
- Price sources live in `Sources/`; adding one (e.g. Auctionator) means a new file there calling `ns.Sources.Register`.
- Texts: English in `Core/Init.lua`, other languages in `Locales/`.

## Releasing

Build the zip and upload it on the CurseForge project's Files tab:

```powershell
powershell -File tools\package.ps1 -Version 0.2.0   # -> dist\DontBeFooled-0.2.0.zip
git tag v0.2.0; git push origin v0.2.0              # optional: mark the release in git
```

The zip holds a single `DontBeFooled` folder with the addon files only; `@project-version@` in the .toc becomes the
version. `.pkgmeta` describes the same contents, in case CurseForge's tag packaging is turned on later.

Design notes: [docs/superpowers](docs/superpowers).

## Credits and license

The enchant list was built from the data of ForeverRecipes (GPL-3.0), which draws on the CMaNGOS Classic DB (GPL-3.0).
Released under the [GNU GPL v3](LICENSE).
