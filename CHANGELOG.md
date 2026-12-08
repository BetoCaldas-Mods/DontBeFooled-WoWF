# Changelog

## 1.4.0 (2026-12-07)

Vendor, auction house or disenchant? Open the window and Don't Be Fooled shows which of your bag items belong there, and lets you sell them from the bar.

### Added
- A bar of item icons opens beside the vendor ("Sell to the vendor"), the auction house ("Sell at the auction house") and the Enchanting window ("Disenchant"). Hover an icon for the usual tooltip and its verdict. Drag the bar anywhere; each bar remembers its place.
- Right click an icon to do what right clicking the item in your bag does: at the vendor it sells it, at the auction house it opens it in the Sell tab with the lowest current price filled in, ready for you to post. A left click does nothing, and the Disenchant bar only shows.
- Each item appears only in the bar of its best destination. The auction house and disenchanting only beat the vendor by your minimum profit; between them the higher value wins.
- Disenchanting counts when someone can do it: this character, or another character of yours on the same realm and faction with enough Enchanting for the item's level (bound items: this character only). Other characters count after logging in once with this version. Without anyone to disenchant it, the item goes to the vendor or the auction house as before.
- The disenchant value comes from TradeSkillMaster ("Destroy") or Auctionator, minus the 5% auction house cut the materials still pay.
- Ignore list: Shift + right click an icon to keep that item out of every bar. The "Ignored" button shows ignored items in grey (it reads "Back" while they are shown); Shift + right click brings one back.
- The bar closes when combat starts and comes back when it ends, if the vendor, auction house or Enchanting window is still open.
- A setting turns the bars off.
- New texts in all 10 languages.

## 1.3.0 (2026-12-04)

Auction house or vendor? Hover an item and Don't Be Fooled tells you where to sell it.

### Added
- Item tooltips show where to sell: "Don't Be Fooled, better to sell at the auction house, 2 h listing" in green, or "better to sell to the vendor" in orange. A second line explains why: the expected auction house income, how much more or less it is than the vendor price, and how often listings sell.
- With TradeSkillMaster, the expected income counts the 5% auction house cut, the deposit for the listing length (5%, 20% or 60% of the vendor price for 2, 8 or 24 hours) and the deposits lost on listings that don't sell. The listing length follows how often the item sells in the region: 2 or more a day, 2 hours; 1 or more, 8 hours; less, 24 hours. 2-hour listings are only suggested from 11:00 to 13:00 and 17:00 to 23:00 server time, when sales are busy; outside those hours fast sellers get 8 hours.
- Without TradeSkillMaster, only the 5% cut counts and the tooltip says the sale chance is unknown.
- The auction house only wins when it beats the vendor by your minimum profit. Type it in the settings (10% to start, digits only). The settings also turn the tooltip lines off.
- No line for items that can't go to the auction house (bound, quest or account-bound), items without a vendor price or without an auction house price.

## 1.2.2 (2026-11-28)

### Fixed
- Works again without other addons filling in old item functions the WoW Forever client no longer has (GetItemInfo, GetItemInfoInstant). Every profession except Enchanting showed all its recipes in a single "..." group, and the Craftsman's Writs and Waylaid Crates pages were empty.
- The Craftsman's Writs and Waylaid Crates tables draw every row again: no more rows without names, or crates left over on the writs page.
- Opening an item in the auction house's Buy screen works when the search with the name in quotes finds nothing: it searches again without quotes.

## 1.2.1 (2026-11-27)

### Fixed
- Item names no longer turn into "..." while the window is open. The game can drop item data it already loaded, and the addon now keeps every name it has seen.

### Changed
- The description now says clearly that only complete writs are listed: the writ on sale and its item on sale or made by your characters.

## 1.2.0 (2026-11-26)

Orders: the trade factions' reputation and Merchant's Favor, priced.

### New
- **Orders** group in the profession menu, for your faction's trade company (Azeroth Commerce Authority or Durotar Supply & Logistics).
- **Craftsman's Writs**: every writ grouped by the zone you hand it in, with the writ, the item it asks for, the total and the price per point of reputation, cheapest first. Writs that can't be bought (the writ or its item missing at the auction house) are left out, and the page says how many.
- The item a writ asks for is priced the cheaper way: bought ready-made, or made from materials when you or an alt of your faction knows the recipe. Then a **Craft** button puts the missing materials on my list.
- **Waylaid Crates**: every crate by tier with the cheapest way to fill it, the Merchant's Favor it gives and the price per Favor. A quantity multiplies crates, items and totals.
- Search and list buttons on each writ and crate: search the auction house for the writ or crate and then, with **Next**, its item; or put it on **my list**, which gets an **Orders** block of its own.
- The orders pages widen the window to show every name whole. Resize the window yourself and it keeps your size, with long names shortened in the middle.
- The addon remembers which recipes each of your characters knows (at login, and from the profession window).
- At the neutral (goblin) auction house a red warning says the addon doesn't work there: price sources hold your faction's auction house.
- Writ data from **AllTheThings**, crate data from **Waylaid Value** (both MIT). Thank you!
- New texts in all 11 languages.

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
