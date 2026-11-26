# Changelog

## 1.1.0 (2026-11-26)

Every profession, not just Enchanting.

### New
- **Ten professions**, one tab each, picked from a menu: Enchanting, Alchemy, Blacksmithing, Leatherworking, Tailoring, Engineering, Cooking, First Aid, Poisons and Smelting. You don't need to know any of them.
- **Quantity** on each recipe: type 20 and every reagent and total follows. Recipes that make several items at once are counted correctly.
- **Materials | Ready-made | Both** switch: compare buying the reagents with buying the finished item at the auction house. Ready-made counts the full quantity you typed, whatever you already own. Bind-on-pickup items don't offer ready-made.
- **My list by profession**: one block per profession, each with its own total, search and Materials/Ready-made default, plus a grand total. You can choose materials or ready-made for each recipe. Stock and auction listings are never counted twice across blocks, and the whole list is bought in a single run.
- **Settings panel** behind the gear button: search in English, search all professions or only the current one, preferred price source, count other characters' stock, minimap button, restore window.
- **Resizable window**, with a grip in the corner. Size and position are remembered.
- **Chat link** icon next to each recipe: links the enchant or the finished item in chat.
- The formula is the **first line of an expanded recipe**, with its own price, kept out of the total.

### Changed
- Recipes are grouped by what they make (potion, elixir, boots, bags...), using the names your game client gives them.
- The old list from 1.0.x carries over as the Enchanting block.

### Fixed
- Enchant names written with a different dash or a non-breaking space are now shortened like the others.

## 1.0.1 (2026-11-23)

### New
- Auctionator as a price source. Sources are tried in order: TSM, Auctionator, then the addon's own record.
- Own price record from the addon's auction house searches, shown with the price's age.
- Own stock record per character (bags, bank, mail) when TSM is not installed, with a one-time notice.
- After a search, each reagent opens in the auction house Buy screen with the quantity filled in, and a **Next** bar moves to the following one.
- New texts in all 11 languages.

## 1.0.0 (2026-11-23)

First release.

- Searchable list of every gear enchant in WoW Forever, grouped by slot, with optional English-name search.
- Reagent prices from TSM estimates and from targeted auction house searches, listing by listing.
- Account stock subtracted from what you need to buy.
- My list, one enchant per slot, searched all at once.
- Minimap button and texts in 11 languages.
