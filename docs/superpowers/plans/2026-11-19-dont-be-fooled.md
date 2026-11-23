# Don't Be Fooled Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Addon de WoW Forever que lista todos os encantamentos (sem ter a profissão), pesquisa os reagentes no leilão e mostra o custo anúncio a anúncio, descontando o que a conta já tem.

**Architecture:** Lista mínima embutida (`spellID → fórmula + espaço`) gerada uma vez fora do jogo; nome, descrição e reagentes vêm do jogo via `C_TradeSkillUI.GetRecipeSchematic`. Preço e estoque vêm de fontes plugáveis (TSM primeiro). O detalhamento por anúncio vem de pesquisas pontuais em `C_AuctionHouse`. Lógica pura (custo, busca, lista, dinheiro) fica em módulos sem API do jogo, testados fora do jogo.

**Tech Stack:** Lua 5.1 (WoW, Interface 16001), XML-free (frames criados em Lua), Node.js para o gerador de dados e para rodar testes Lua via `fengari`.

**Spec:** `docs/superpowers/specs/2026-11-19-enchant-pricer-design.md`

## Global Constraints

- Nome exibido: `Don't Be Fooled`; pasta e prefixo: `DontBeFooled`; comando `/dbf`; SavedVariables `DontBeFooledDB` (conta).
- `## Interface: 16001`; `## OptionalDeps: TradeSkillMaster`; nenhuma outra dependência, nem ForeverRecipes nem AtlasLoot.
- Licença GPL-3.0 (arquivo `LICENSE`).
- Todo arquivo começa com `local ADDON, ns = ...` e só publica coisas em `ns` (nenhuma global além de `DontBeFooledDB` e `SLASH_DONTBEFOOLED1`).
- Código compatível com Lua 5.1: sem `//`, sem `goto`, sem `table.unpack` (usar `unpack`), sem `utf8.*`.
- Módulos de lógica pura (`Core/Money.lua`, `Core/Search.lua`, `Core/Cost.lua`, `Core/List.lua`, `Sources/Sources.lua`) não chamam nenhuma API do jogo.
- A fórmula nunca entra em reagentes, pesquisa ou total.
- Lista = um char: no máximo um encantamento por **grupo de espaço**. Grupos: `MAINHAND` = INVTYPE_WEAPON + INVTYPE_2HWEAPON; `OFFHAND` = INVTYPE_SHIELD + INVTYPE_HOLDABLE; demais = o próprio tipo (WRIST, HAND, CLOAK, CHEST, FEET, NECK).
- Adicionar num grupo ocupado substitui e avisa no chat qual saiu.
- Janela ~380 px de largura, abas "Encantamentos" e "Minha lista (N)", conforme as telas do spec.
- Textos da interface em pt-BR e en-US conforme `GetLocale()`; categorias com rótulos próprios (Braçadeiras, Luvas, Capa, Peito, Botas, Arma, Arma de duas mãos, Escudo, Mão secundária, Pescoço).
- O projeto não é repositório git: os passos de commit foram omitidos (o usuário commita quando quiser).

## Review Focus

1. Item ainda não em cache do cliente (nome/link `nil` na primeira chamada) → a linha aparece com "..." e se completa sozinha quando o item carrega, sem erro Lua. (Task 7)
2. Fechar a Casa de Leilões no meio de uma pesquisa de lista → a fila para, o que já foi pesquisado fica, o resto continua como estimativa do TSM; reabrir e pesquisar recomeça do zero sem duplicar. (Task 8)
3. TSM desativado ou sem dados para um item → a linha mostra "sem preço" e o total fica "incompleto", nunca `0c`. (Tasks 4 e 6)
4. Reagente que é item comum (não commodity) no leilão → pesquisa por item e soma anúncios do mesmo jeito. (Task 8)
5. `DontBeFooledDB` antigo/corrompido ou contendo spellID que não existe mais em `Data/Enchants.lua` → entrada descartada ao carregar, sem erro. (Task 5)

---

### Task 1: Esqueleto do addon e executor de testes

**Files:**
- Create: `DontBeFooled/DontBeFooled.toc`, `DontBeFooled/LICENSE`, `DontBeFooled/Core/Init.lua`, `DontBeFooled/Core/Money.lua`
- Create: `tools/package.json`, `tools/runlua.js`, `tests/bootstrap.lua`, `tests/run_all.lua`
- Test: `tests/test_money.lua`

**Interfaces:**
- Produces: `ns.Money.Format(copper:number) -> string` (sem cor), `ns.Money.FormatColored(copper) -> string` (códigos de cor do jogo); `ns.L` (tabela de textos); `ns.db` (preenchido no `ADDON_LOADED`).
- Produces (testes): `tests/bootstrap.lua` define `T.load(relPath, ns)`, `T.eq(a, b, msg)`, `T.test(name, fn)`; `node tools/runlua.js tests/run_all.lua` roda todos os `tests/test_*.lua` e sai com código ≠ 0 se algum falhar.

- [ ] **Step 1:** `tools/package.json` com devDependency `fengari@0.1.4`; `npm install --prefix tools`. `tools/runlua.js` carrega o arquivo Lua passado com `lauxlib.luaL_loadfile` + `lualib.luaL_openlibs` e define `unpack = table.unpack` antes de rodar.
- [ ] **Step 2: Write the failing test** `tests/test_money.lua`:
```lua
T.eq(ns.Money.Format(594), "5s 94c")
T.eq(ns.Money.Format(50), "50c")
T.eq(ns.Money.Format(900), "9s")
T.eq(ns.Money.Format(112400 + 40), "11g 24s 40c")
T.eq(ns.Money.Format(10000), "1g")
T.eq(ns.Money.Format(0), "0c")
```
- [ ] **Step 3:** Run `node tools/runlua.js tests/run_all.lua` → FAIL (`ns.Money` nil).
- [ ] **Step 4:** Implement `Money.Format` (omite unidades zeradas; `0` → `"0c"`) e `FormatColored` (ouro `ffd700`, prata `c7c7cf`, cobre `eda55f`). `.toc` lista os arquivos na ordem: Core/Init, Core/Money, Core/Search, Core/Cost, Core/List, Data/Enchants, Sources/Sources, Sources/TSM, Core/Recipes, Core/AuctionSearch, UI/Widgets, UI/EnchantsTab, UI/ListTab, UI/MainWindow. `Init.lua` registra `ADDON_LOADED` e cria `DontBeFooledDB = DontBeFooledDB or { list = {}, priceString = "first(DBMinBuyout, DBMarket)" }`.
- [ ] **Step 5:** Run tests → PASS.

### Task 2: Gerador de `Data/Enchants.lua`

**Files:**
- Create: `tools/gen-enchants.js`, `tools/gen-enchants.test.js`, `tools/fixtures/Recipes.sample.lua`
- Create (gerado): `DontBeFooled/Data/Enchants.lua`

**Interfaces:**
- Produces: `ns.Enchants = { [spellID] = { f = formulaItemID|false, t = "INVTYPE_WRIST" } }` — `t` é o tipo principal: o primeiro de `targetInventoryTypes`, exceto `{"INVTYPE_WEAPON","INVTYPE_2HWEAPON"}` → `"INVTYPE_WEAPON"` e `{"INVTYPE_CHEST","INVTYPE_ROBE"}` → `"INVTYPE_CHEST"`.

Fonte: `K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns\ForeverRecipes\Data\Recipes.lua`. Em `ns.Recipes`, linha `[id]={333,{...},{reagentes},output,formula,cat}`; entra só se o 1º campo é `333`, `output` é `false` e `ns.RecipeMeta[id]` tem `targetInventoryTypes`. `formula` = 5º campo.

- [ ] **Step 1: Write the failing test** (`node --test tools/`): fixture com 4 linhas — `7418` (wrist, sem fórmula), `13868` (hand, fórmula 11205), `7421` (output `{6218,1.0}` → excluído), um spell de outra profissão (`165`) → excluído; meta de `7418` com `{"INVTYPE_WRIST"}`, de um spell arma com `{"INVTYPE_WEAPON","INVTYPE_2HWEAPON"}`. Asserções: gera exatamente `[7418]={f=false,t="INVTYPE_WRIST"}`, `[13868]={f=11205,t="INVTYPE_HAND"}`, o de arma com `t="INVTYPE_WEAPON"`, e não contém `7421` nem o spell `165`.
- [ ] **Step 2:** Run `node --test tools/` → FAIL.
- [ ] **Step 3:** Implement `generate(luaText) -> string` em `gen-enchants.js` (parse por regex das seções `ns.Recipes` e `ns.RecipeMeta`, saída ordenada por spellID com cabeçalho dizendo origem, build `1.60.1.70938` e licença GPL-3.0) e CLI `node tools/gen-enchants.js <Recipes.lua> <saida>`.
- [ ] **Step 4:** Run `node --test tools/` → PASS.
- [ ] **Step 5:** Gere o arquivo real. Esperado: 170 entradas (35 WRIST, 24 WEAPON, 24 HAND, 19 CLOAK, 19 CHEST, 16 2HWEAPON, 13 SHIELD, 12 FEET, 5 NECK, 3 HOLDABLE).

### Task 3: Busca e nome curto

**Files:**
- Create: `DontBeFooled/Core/Search.lua`
- Test: `tests/test_search.lua`

**Interfaces:**
- Produces: `ns.Search.Normalize(s) -> string`; `ns.Search.Matches(query, name, desc) -> boolean` (todas as palavras da busca precisam aparecer em nome ou descrição; busca vazia = true); `ns.Search.ShortName(fullName) -> string`.

- [ ] **Step 1: Write the failing test:**
```lua
T.eq(ns.Search.Normalize("Braçadeiras ÁÉÍÓÚÃÕÂÊÔ"), "bracadeiras aeiouaoaeo")
T.eq(ns.Search.Matches("vigor braç", "Encantamento de Vigor - Braçadeiras", ""), true)
T.eq(ns.Search.Matches("agilidade", "Encantamento de Vigor - Braçadeiras", "Aumenta o Vigor em 1."), false)
T.eq(ns.Search.Matches("aumenta", "X", "Aumenta o Vigor em 1."), true)
T.eq(ns.Search.Matches("", "X", ""), true)
T.eq(ns.Search.ShortName("Encantamento Reduzido de Vigor - Braçadeiras"), "Reduzido de Vigor")
T.eq(ns.Search.ShortName("Encantamento de Vigor - Braçadeiras"), "Vigor")
T.eq(ns.Search.ShortName("Enchant Bracer - Minor Stamina"), "Minor Stamina")
T.eq(ns.Search.ShortName("Sem traço"), "Sem traço")
```
- [ ] **Step 2:** Run tests → FAIL.
- [ ] **Step 3:** Implement. `Normalize`: `string.lower` + tabela de substituição UTF-8 para à á â ã ä ç é ê è í ó ô õ ö ú ü (maiúsculas e minúsculas). `ShortName`: separa no primeiro `" - "`; se a parte esquerda começa com `"Enchant "` devolve a direita; senão devolve a esquerda sem o prefixo `"Encantamento de "` ou `"Encantamento "`.
- [ ] **Step 4:** Run tests → PASS.

### Task 4: Custo anúncio a anúncio

**Files:**
- Create: `DontBeFooled/Core/Cost.lua`
- Test: `tests/test_cost.lua`

**Interfaces:**
- Produces: `ns.Cost.ToBuy(need, owned) -> number` (mínimo 0, `owned` nil = 0);
  `ns.Cost.Plan(listings, qty) -> { parts = {{qty=,price=}...}, total = number, missing = number }` onde `listings = {{price=, qty=}...}` em qualquer ordem;
  `ns.Cost.Breakdown(plan) -> string` (sem o total);
  `ns.Cost.Estimate(unitPrice|nil, qty) -> { total = number|nil, complete = boolean }`.

- [ ] **Step 1: Write the failing test:**
```lua
local L = {{price=78,qty=3},{price=50,qty=5},{price=90,qty=10},{price=55,qty=2}}
local p = ns.Cost.Plan(L, 10)
T.eq(p.total, 594); T.eq(p.missing, 0)
T.eq(ns.Cost.Breakdown(p), "5x 50c | 2x 55c | 3x 78c")
T.eq(ns.Cost.Plan(L, 6).total, 305)
T.eq(ns.Cost.Breakdown(ns.Cost.Plan({{price=50,qty=2},{price=50,qty=3}}, 4)), "4x 50c")
local short = ns.Cost.Plan({{price=4810,qty=1}}, 2)
T.eq(short.missing, 1); T.eq(ns.Cost.Breakdown(short), "1x 48s 10c | faltam 1")
T.eq(ns.Cost.Plan({}, 0).total, 0); T.eq(#ns.Cost.Plan({}, 0).parts, 0)
T.eq(ns.Cost.ToBuy(3, 1), 2); T.eq(ns.Cost.ToBuy(4, 9), 0); T.eq(ns.Cost.ToBuy(4, nil), 4)
T.eq(ns.Cost.Estimate(nil, 3).complete, false)
T.eq(ns.Cost.Estimate(45, 2).total, 90)
T.eq(ns.Cost.Estimate(nil, 0).complete, true)
```
- [ ] **Step 2:** Run tests → FAIL.
- [ ] **Step 3:** Implement: ordena por preço, consome até `qty`, junta partes de mesmo preço; "faltam" usa `ns.L.MISSING` (pt "faltam", en "short").
- [ ] **Step 4:** Run tests → PASS.

### Task 5: Lista (um por espaço) e soma de reagentes

**Files:**
- Create: `DontBeFooled/Core/List.lua`
- Test: `tests/test_list.lua`

**Interfaces:**
- Consumes: `ns.Enchants` (Task 2).
- Produces: `ns.List.SlotGroup(invType) -> string`;
  `ns.List.Add(list, spellID) -> replacedSpellID|nil` (`list` é array de spellIDs; não duplica);
  `ns.List.Remove(list, spellID)`; `ns.List.Has(list, spellID) -> boolean`;
  `ns.List.Sanitize(list) -> list` (remove ids que não estão em `ns.Enchants` ou duplicados);
  `ns.List.Aggregate(list, getReagents) -> { [itemID] = qty }` onde `getReagents(spellID) -> {{itemID=,qty=}...}|nil`.

- [ ] **Step 1: Write the failing test** (com `ns.Enchants` falso: 1=WRIST, 2=WRIST, 3=WEAPON, 4=2HWEAPON, 5=SHIELD, 6=HOLDABLE):
```lua
local l = {}
T.eq(ns.List.Add(l, 1), nil); T.eq(ns.List.Add(l, 1), nil); T.eq(#l, 1)
T.eq(ns.List.Add(l, 2), 1); T.eq(ns.List.Has(l, 1), false)
ns.List.Add(l, 3); T.eq(ns.List.Add(l, 4), 3)
ns.List.Add(l, 5); T.eq(ns.List.Add(l, 6), 5)
T.eq(#l, 3)
T.eq(#ns.List.Sanitize({2, 999, 2, "x"}), 1)
local agg = ns.List.Aggregate({1, 3}, function(id)
  if id == 1 then return {{itemID=10,qty=2},{itemID=11,qty=1}} end
  return {{itemID=10,qty=3}}
end)
T.eq(agg[10], 5); T.eq(agg[11], 1)
```
- [ ] **Step 2:** Run tests → FAIL.
- [ ] **Step 3:** Implement. `Init.lua` passa `DontBeFooledDB.list = ns.List.Sanitize(DontBeFooledDB.list or {})` no `PLAYER_LOGIN` (se `list` não for tabela, vira `{}`). `Aggregate` ignora encantamentos cujo `getReagents` devolve nil.
- [ ] **Step 4:** Run tests → PASS.

### Task 6: Fontes plugáveis e fonte TSM

**Files:**
- Create: `DontBeFooled/Sources/Sources.lua`, `DontBeFooled/Sources/TSM.lua`
- Test: `tests/test_sources.lua`

**Interfaces:**
- Produces: `ns.Sources.Register(kind, source)` com `kind` = `"price"` ou `"inventory"`; `source = { name=string, priority=number, IsAvailable=function()->bool, GetUnitPrice=function(itemID)->copper|nil }` ou `{ ..., GetOwned=function(itemID)->(total:number, player:number, alts:number) }`.
  `ns.Sources.Get(kind) -> source|nil` (maior `priority` entre os disponíveis, avaliado a cada chamada).
  `ns.Sources.UnitPrice(itemID) -> copper|nil`; `ns.Sources.Owned(itemID) -> total, player, alts` (0,0,0 sem fonte).
- Adicionar Auctionator depois = novo arquivo em `Sources/` que chama `Register`; nada mais muda.

- [ ] **Step 1: Write the failing test:** registra `A` (priority 10, indisponível) e `B` (priority 5, disponível, preço 42) como `"price"`; `T.eq(ns.Sources.Get("price").name, "B")`; `T.eq(ns.Sources.UnitPrice(1), 42)`; com `A` disponível → `Get` devolve `A`. Sem fonte `"inventory"`: `T.eq(select(1, ns.Sources.Owned(1)), 0)`.
- [ ] **Step 2:** Run tests → FAIL.
- [ ] **Step 3:** Implement `Sources.lua`. `TSM.lua` (priority 100, ambos os tipos): `IsAvailable` = `TSM_API ~= nil`; preço = `TSM_API.GetCustomPriceValue(DontBeFooledDB.priceString, "i:"..itemID)` protegido por `pcall`; estoque = `numPlayer + numAlts` de `TSM_API.GetPlayerTotals("i:"..itemID)` (auções não contam).
- [ ] **Step 4:** Run tests → PASS.
- [ ] **Step 5 (in-game, após Task 11):** `/dbf debug price 2318` imprime o preço do TSM do Couro Leve; `/dbf debug owned 2318` imprime `total player alts`.

> Nota para o spec: o `TSM_API` não lista os chars, então o tooltip de "tem N" mostra **"Este char: X · Outros chars: Y"**, não char por char.

### Task 7: Encantamentos a partir do jogo

**Files:**
- Create: `DontBeFooled/Core/Recipes.lua`

**Interfaces:**
- Consumes: `ns.Enchants`, `ns.Search.ShortName`.
- Produces: `ns.Recipes.Get(spellID) -> { spellID, name, short, desc, invType, formula, reagents = {{itemID=,qty=}...} }|nil` (cacheado);
  `ns.Recipes.All() -> array` (só os que o jogo devolveu, ordem por `short`);
  `ns.Recipes.OnUpdate(callback)` — chamado quando nomes/descrições/itens terminam de carregar.

- [ ] **Step 1:** Implement. `GetRecipeSchematic(spellID, false)`: `name` e `reagentSlotSchematics[i].reagents[1].itemID` + `quantityRequired`. Descrição: `Spell:CreateFromSpellID(id):ContinueOnSpellLoad(...)` + `GetSpellDescription()`. Itens de reagente e fórmula: `Item:CreateFromItemID(id):ContinueOnItemLoad(...)`; ao terminar, dispara `OnUpdate` com debounce de 0,2 s (`C_Timer.After`). Spell sem schematic → ignorado e contado em `ns.Recipes.missing`.
- [ ] **Step 2 (in-game):** `/dbf debug recipe 7418` imprime `Encantamento Reduzido de Vigor - Braçadeiras`, `short=Reduzido de Vigor`, reagente `247786 x1` e a descrição. `/dbf debug count` imprime `170 encantamentos, 0 sem dados`.

### Task 8: Pesquisa no leilão

**Files:**
- Create: `DontBeFooled/Core/AuctionSearch.lua`

**Interfaces:**
- Produces: `ns.AuctionSearch.IsOpen() -> boolean`;
  `ns.AuctionSearch.Queue(itemIDs, onItemDone, onAllDone)` (substitui fila anterior; ignora repetidos);
  `ns.AuctionSearch.Get(itemID) -> { listings = {{price=,qty=}...}, time = number }|nil`;
  `ns.AuctionSearch.Cancel()`.

- [ ] **Step 1:** Implement. Abre/fecha via `AUCTION_HOUSE_SHOW`/`AUCTION_HOUSE_CLOSED` (fechar = `Cancel`, resultados guardados ficam). Um item por vez: espera `C_AuctionHouse.IsThrottledMessageSystemReady()` (evento `AUCTION_HOUSE_THROTTLED_SYSTEM_READY`), `itemKey = C_AuctionHouse.MakeItemKey(itemID)`, `C_AuctionHouse.SendSearchQuery(itemKey, {{sortOrder=Enum.AuctionHouseSortOrder.Price, reverseSort=false}}, false)`. Commodity (`GetItemKeyInfo(itemKey).isCommodity`): lê `GetCommoditySearchResultInfo` em `COMMODITY_SEARCH_RESULTS_UPDATED`, pedindo `RequestMoreCommoditySearchResults` até ter quantidade ≥ necessária ou `HasFullCommoditySearchResults`. Não-commodity: `GetItemSearchResultInfo` em `ITEM_SEARCH_RESULTS_UPDATED`, `buyoutAmount / quantity` como preço. Tempo limite de 10 s por item → item marcado sem anúncios e segue.
- [ ] **Step 2 (in-game):** com o leilão aberto, `/dbf debug ah 2318` imprime os 5 primeiros anúncios `qtd x preço`. Fechar o leilão durante `/dbf debug ah 2318 2589 2592` para a fila sem erro.

### Task 9: Componentes visuais e aba Encantamentos

**Files:**
- Create: `DontBeFooled/UI/Widgets.lua`, `DontBeFooled/UI/EnchantsTab.lua`, `DontBeFooled/UI/MainWindow.lua`

**Interfaces:**
- Consumes: `ns.Recipes`, `ns.Search`, `ns.Cost`, `ns.Sources`, `ns.AuctionSearch`, `ns.List`, `ns.Money.FormatColored`.
- Produces: `ns.UI.Toggle()`, `ns.UI.ShowTab("enchants"|"list")`, `ns.UI.Refresh()`; `ns.UI.ReagentRows(parent, reagents, owned)` (renderiza reagente em duas linhas + Total; reutilizado pela Task 10).

- [ ] **Step 1:** `MainWindow`: frame 380 px, móvel, título "Don't Be Fooled", botão fechar, duas abas, `/dbf` alterna. Fecha com Esc (`UISpecialFrames`).
- [ ] **Step 2:** `EnchantsTab`: caixa de busca (filtra a cada tecla via `Search.Matches`), lista rolável (`ScrollBox` + `DataProvider` em árvore, ou `FauxScrollFrame` se o primeiro não existir no Forever) com categorias e encantamentos com seta, contagem por categoria, categorias fechadas por padrão e abertas quando há busca. Linha do encantamento: seta, `short`, "Fórmula" + preço da fórmula pela fonte de preço (`—` se nil), lupa, `+`/✓. Tooltip do nome: nome completo + descrição.
- [ ] **Step 3:** Sublista: `Recipes.Get(id).reagents`, `ToBuy(qty, Sources.Owned)`, valor = `AuctionSearch.Get` → `Cost.Plan` (normal) ou `Cost.Estimate` (cinza, "estimativa"); "já tem" verde; "faltam N" vermelho; Total com "há N min" ou "incompleto". Tooltip de "tem N": "Este char: X · Outros chars: Y".
- [ ] **Step 4:** Lupa: com leilão aberto → `AuctionSearch.Queue` dos reagentes (nunca a fórmula) e `Refresh` a cada item; fechado → tooltip "Abra a Casa de Leilões".
- [ ] **Step 5 (in-game):** busca "vigor" mostra só categorias com resultado, abertas; "aumenta" acha pela descrição; seta abre/fecha; `+` vira ✓; lupa no leilão preenche `5x 50c | ...`.

### Task 10: Aba Minha lista e botão no leilão

**Files:**
- Create: `DontBeFooled/UI/ListTab.lua`
- Modify: `DontBeFooled/UI/MainWindow.lua`

**Interfaces:**
- Consumes: `ns.List.Add/Remove/Aggregate`, `ns.UI.ReagentRows`, `DontBeFooledDB.list`.

- [ ] **Step 1:** Barra: "Pesquisar lista" + "há N min" + "Limpar". Seção Encantamentos: espaço (rótulo da categoria), `short`, preço da fórmula, `x`. Seção Reagentes: `Aggregate` → `ReagentRows`. Total geral ("incompleto" quando cabe). Rodapé: "Fórmulas não entram no total · <soma> se for comprar". Aba mostra "Minha lista (N)".
- [ ] **Step 2:** `+` com grupo ocupado: substitui e imprime no chat `Don't Be Fooled: <nome antigo> saiu da lista (<espaço>).`
- [ ] **Step 3:** Botão "Don't Be Fooled" ancorado no canto superior direito do `AuctionHouseFrame` (criado em `AUCTION_HOUSE_SHOW`) que abre a janela.
- [ ] **Step 4 (in-game):** adicionar Vigor e depois outro de braçadeiras → troca e mensagem; arma 1M e depois 2M → troca; `/reload` mantém a lista; "Pesquisar lista" pesquisa cada reagente uma vez.

### Task 11: Instalar e conferir no jogo

**Files:**
- Create: `tools/deploy.ps1`

- [ ] **Step 1:** `deploy.ps1` copia `DontBeFooled\` para `K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns\DontBeFooled\` com `robocopy /MIR` (só essa pasta).
- [ ] **Step 2:** Rodar todos os testes: `node tools/runlua.js tests/run_all.lua` e `node --test tools/` → PASS.
- [ ] **Step 3 (in-game, com o usuário):** passar pelos passos in-game das Tasks 6–10 e pelos 5 itens da Review Focus; nenhum erro Lua (`/console scriptErrors 1`).
