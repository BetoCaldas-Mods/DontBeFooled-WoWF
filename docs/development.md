# Development

The repository is the addon folder itself plus dev files (`tools`, `tests`, `art`, `docs`) that are left out of
releases.

## Install from source

Copy the repository into `World of Warcraft\_forever_\Interface\AddOns\DontBeFooled` (or use `tools/deploy.ps1`).
TradeSkillMaster or Auctionator are optional; with neither, prices come from your own searches in the addon.

## Tests

Requires Node.js. Lua code is tested with [fengari](https://github.com/fengari-lua/fengari) (no Lua install needed).

```powershell
cd tools; npm install; cd ..
node tools/runlua.js tests/run_all.lua         # Lua unit tests
node tools/runlua.js tests/parse_all.lua       # syntax check of every addon file
node --test tools/gen-recipes.test.js tools/gen-orders.test.js   # data generator tests
```

## Tools and layout

- `tools/gen-recipes.js <ForeverRecipes/Data/Recipes.lua> Data/Recipes` regenerates the recipe data of every profession
  (build time only; ForeverRecipes is not a runtime dependency).
- Craftsman's Writs and Waylaid Crates come from MIT-licensed files vendored in `tools/data/sources` (AllTheThings for
  the writs and map constants, Waylaid Value for the crates; their README names the commits). To refresh, replace those
  files with newer copies, then run `node tools/import-orders.js tools/data/sources tools/data/orders.json` and
  `node tools/gen-orders.js tools/data/orders.json Data/Orders.lua`. Keep `THIRD_PARTY_LICENSES.txt` in step.
- `tools/export-art.js` renders `art/goblin-coin.svg` into the CurseForge PNGs and the in-game `Media/Logo.tga`.
- `tools/deploy.ps1` copies the addon into the local game folder (edit the path inside for your install).
- Price sources live in `Sources/`; adding one means a new file there calling `ns.Sources.Register`.
- Texts: English in `Core/Init.lua`, other languages in `Locales/`.

## Releasing

Build the zip and upload it on the CurseForge project's Files tab:

```powershell
powershell -File tools\package.ps1 -Version 0.2.0   # -> dist\DontBeFooled-0.2.0.zip
git tag v0.2.0; git push origin v0.2.0              # optional: mark the release in git
```

The zip holds a single `DontBeFooled` folder with the addon files only; `@project-version@` in the .toc becomes the
version. `.pkgmeta` describes the same contents, in case CurseForge's tag packaging is turned on later.

The CurseForge description is [curseforge-description.md](curseforge-description.md); the repository README uses
the same text. Design notes: [superpowers](superpowers).
