# Don't Be Fooled — todas as profissões · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Levar o Don't Be Fooled do Encantamento para todas as profissões do WoW Forever: uma aba por profissão (menu),
quantidade, preço do item pronto com a chave Materiais | Pronto | Ambos, Minha lista em blocos por profissão, janela
redimensionável e painel de configurações.

**Architecture:** Abordagem A do spec: um molde único. O gerador produz um arquivo de dados por profissão em
`ns.RecipeData[key]`; `Core/Recipes.lua` monta qualquer receita a partir do jogo. O comportamento sai da própria receita:
receita **sem item produzido** (encantamento de equipamento) = sem quantidade, sem pronto, um por espaço; receita
**com item produzido** = quantidade, pronto, Materiais|Pronto. A lógica pura (lista, vezes de fabricar, preço com estoque
e anúncios consumidos de cima para baixo, fila de compra) fica em módulos sem API do jogo, testados com fengari.

**Tech Stack:** Lua 5.1 (Interface 16001), frames criados em Lua; Node.js para o gerador (`node --test`) e para os
testes Lua (`node tools/runlua.js tests/run_all.lua`).

**Spec:** `docs/superpowers/specs/2026-11-24-all-professions-design.md` (e o anterior,
`docs/superpowers/specs/2026-11-19-enchant-pricer-design.md`, onde este não muda nada).

## Global Constraints

- Nome `Don't Be Fooled`, pasta `DontBeFooled`, comando `/dbf`, SavedVariables `DontBeFooledDB`; `## Interface: 16001`; `## OptionalDeps: TradeSkillMaster, Auctionator`. Nenhuma dependência nova; ForeverRecipes só no gerador.
- Todo arquivo começa com `local ADDON, ns = ...`; nenhuma global nova. Lua 5.1 (sem `//`, `goto`, `table.unpack`, `utf8`).
- Módulos puros (sem API do jogo): `Core/Money, Search, Cost, Crafts, List, Pricing, BuyQueue, Stock`, `Sources/Sources`.
- Todo texto novo vai para `L` em `Core/Init.lua` **e** para os 10 arquivos de `Locales/` na mesma task; `tests/test_locales.lua` exige isso.
- Profissões, nesta ordem fixa (menu e ordem dos blocos da lista): `enchanting` 333, `alchemy` 171, `blacksmithing` 164, `leatherworking` 165, `tailoring` 197, `engineering` 202, `cooking` 185, `firstaid` 129, `poisons` 40, `smelting` 186. Skill lines 182/356/393 ficam de fora.
- Receitas (plano, padrão, fórmula) nunca entram em reagentes, pesquisa ou total.
- Item pronto **não desconta** o que a pessoa já tem; reagentes **descontam**.
- Quantidade = itens desejados; vezes de fabricar = `ceil(qty / yield)`; reagentes × vezes.
- Lista: estoque **e** anúncios consumidos pelos blocos de cima para baixo; a soma dos blocos é igual ao total geral.
- Uma fila de compra só para a lista toda. Item "pronto" na fila com a quantidade pedida.
- Itens vinculados ao pegar (bindType 1) não oferecem "Pronto".
- Encantamento de equipamento mantém a regra de um por grupo de espaço (`MAINHAND` = WEAPON+2HWEAPON, `OFFHAND` = SHIELD+HOLDABLE).
- Antes de rodar `tools/deploy.ps1`, perguntar ao usuário (ele joga com a cópia do CurseForge).

## Review Focus

1. Quantidade digitada inválida (vazio, 0, letras, 100000) → vira 1 ou o limite 9999, nunca erro. Teste na Task 4.
2. Rendimento fracionário ou grande (1.5; munição 200) → `ceil` correto (10 com 1.5 = 7 vezes; 1 com 200 = 1 vez). Teste na Task 3.
3. Lista salva da versão 1.0.1 (`db.list` = `{spellID,...}`, com IDs que não existem mais) → vira o bloco Encantamento uma vez, sem perder nada válido, e não roda de novo. Teste na Task 4.
4. Leilão cobre só parte do que dois blocos pedem → o primeiro bloco fica completo, o segundo mostra "faltam N", e o total geral é a soma dos blocos. Teste na Task 5.
5. Item, receita ou vínculo ainda fora do cache do cliente → a linha mostra "..." e "Pronto" continua oferecido até o vínculo ser conhecido; nenhum erro Lua. Teste de `Crafts.CanBuyReady` na Task 3.

---

### Task 1: Verificação no jogo (porta de entrada)

Antes de construir, confirmar no cliente o que o spec deixou para testar.

**Files:**
- Modify: `Core/Debug.lua` (novo subcomando `probe`)

**Interfaces:**
- Produces: `/dbf debug probe <spellID> <categoryID> <itemID>`, que imprime: nome e reagentes de `C_TradeSkillUI.GetRecipeSchematic(spellID, false)`; o resultado de `C_TradeSkillUI.GetCategoryInfo(categoryID)` (nome ou nil); e `select(14, GetItemInfo(itemID))` (bindType).

- [ ] **Step 1:** Implementar `probe` em `Core/Debug.lua` com `pcall` em cada chamada, imprimindo `nil` ou o erro.
- [ ] **Step 2:** Perguntar ao usuário se pode fazer o deploy (`tools/deploy.ps1`) e pedir que ele rode no jogo, **sem ter as profissões**:
  - `/dbf debug probe 2329 2450 2454` (Alquimia: Elixir of Lion's Strength)
  - `/dbf debug probe 2149 2560 2302` (Couraria: Handstitched Leather Boots)
  - `/dbf debug probe 3920 0 8067` (Engenharia, rende 200)
- [ ] **Step 3:** Registrar o resultado em `.superpowers/sdd/2026-11-24-all-professions/probe.md`. Se `GetRecipeSchematic` falhar fora do Encantamento, **parar** e voltar ao usuário: o spec inteiro depende disso. Se `GetCategoryInfo` devolver nome, a Task 3 usa o caminho "categoria do jogo"; senão, o caminho "tipo do item".
- [ ] **Step 4:** Commit `chore: add /dbf debug probe for other professions`.

### Task 2: Gerador de todas as profissões

**Files:**
- Rename: `tools/gen-enchants.js` → `tools/gen-recipes.js`; `tools/gen-enchants.test.js` → `tools/gen-recipes.test.js`
- Modify: `tools/fixtures/Recipes.sample.lua` (acrescentar uma receita de Alquimia com rendimento 2.0, uma de Engenharia com 200.0, uma de Encantamento que fabrica item e uma de skill line 182)
- Create: `Data/Professions.lua` (escrito à mão), `Data/Recipes/<Key>.lua` × 10 (gerados)
- Delete: `Data/Enchants.lua`
- Modify: `DontBeFooled.toc`, `docs/development.md` (comando novo)

**Interfaces:**
- Produces `ns.PROFESSIONS = { {key="enchanting", skill=333}, {key="alchemy", skill=171}, ... }` na ordem das Global Constraints, e `ns.RecipeData[key][spellID] = { f = formula|false, t = invType|nil, o = itemID|nil, y = yield|nil, c = categoryID, en = "English name"|nil }`. Encantamento de equipamento: `t` e sem `o`; demais: `o` e `y`, sem `t`.
- CLI: `node tools/gen-recipes.js <ForeverRecipes/Data/Recipes.lua> <Data/Recipes>`; imprime a contagem por profissão.

- [ ] **Step 1: Testes que falham** em `tools/gen-recipes.test.js`:
  - `parse(sample)` agrupa por chave: `enchanting` tem os encantamentos de equipamento **e** a receita que fabrica item; `alchemy` tem 2329 com `{o:2454, y:1}`; a de rendimento 2.0 tem `y:2`; a de Engenharia tem `y:200`; nada de skill 182.
  - `generate(sample).alchemy` casa com `/\[2329\] = \{ f = false, o = 2454, y = 1, c = 2450, en = "[^"]+" \},/`.
  - O Encantamento de equipamento continua `[7418] = { f = false, t = "INVTYPE_WRIST", c = 2496, en = "Enchant Bracer - Inferior Stamina" }`.
  - Cada arquivo começa com `local ADDON, ns = ...\nns.RecipeData = ns.RecipeData or {}\nns.RecipeData.<key> = {\n`.
- [ ] **Step 2:** `node --test tools/gen-recipes.test.js` → FAIL.
- [ ] **Step 3:** Implementar `parse(text) -> { [key]: [{id, f, t?, o?, y?, c, en?}] }` e `generate(text) -> { [key]: luaSource }`. O mapa skill→chave fica no gerador. Regra de `t`: a mesma `mainType` de hoje, só para Encantamento sem item produzido. Os nomes em inglês saem de `ns.RecipeNames`.
- [ ] **Step 4:** `node --test tools/gen-recipes.test.js` → PASS.
- [ ] **Step 5:** Gerar `Data/Recipes/*.lua` a partir do ForeverRecipes instalado (`K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns\ForeverRecipes\Data\Recipes.lua`). Contagem esperada próxima de: enchanting ≥ 170, alchemy 181, blacksmithing 441, leatherworking 512, tailoring 417, engineering 247, cooking 126, firstaid 31, poisons 21, smelting 17.
- [ ] **Step 6:** Escrever `Data/Professions.lua`; no `.toc`, trocar `Data\Enchants.lua` por `Data\Professions.lua` + os 10 arquivos. Nesta task, `ns.Enchants` passa a ser só um alias (`ns.Enchants = ns.RecipeData.enchanting`, filtrado para entradas com `t`), definido no fim de `Data/Professions.lua`, para o addon continuar funcionando até a Task 3.
- [ ] **Step 7:** `node tools/runlua.js tests/run_all.lua` → tudo passa. Commit `feat: generate recipe data for every profession`.

### Task 3: Receitas genéricas, vezes de fabricar e categorias

**Files:**
- Create: `Core/Crafts.lua`, `tests/test_crafts.lua`
- Modify: `Core/Recipes.lua`, `tests/run_all.lua` (adicionar `test_crafts`), `DontBeFooled.toc` (Crafts antes de Recipes), `Data/Professions.lua` (remover o alias da Task 2), `Core/Init.lua` + `Locales/*` (`CAT_CRAFTED`)
- Modify: tudo que lê `ns.Enchants` (`Core/List.lua`, `UI/EnchantsTab.lua`, `UI/ListTab.lua`) passa a usar `ns.Recipes.Entry(spellID)`

**Interfaces:**
- Produces (puro) `ns.Crafts.Times(qty, yield) -> integer` (`yield` nil ou ≤ 0 conta como 1) e `ns.Crafts.Scale(reagents, times) -> {{itemID, qty}}`.
- Produces `ns.Recipes.Entry(spellID) -> dataEntry, professionKey | nil`; `ns.Recipes.Get(spellID)` passa a devolver também `profession`, `output` (itemID|nil), `yield`, `category` (rótulo já resolvido) e `isGear` (= sem `output`); `ns.Recipes.ForProfession(key) -> sorted list`; `ns.Recipes.All()` continua existindo (todas as profissões).
- Produces (puro) `ns.Crafts.CanBuyReady(isGear, bindType) -> bool`: `false` se `isGear` ou `bindType == 1`; `true` quando `bindType` é nil (item ainda não carregou) ou outro valor. `ns.Recipes.CanBuyReady(recipe)` só lê o bindType (`select(14, GetItemInfo(output))`) e chama essa função.
- Rótulo de categoria: encantamento de equipamento = `UI.CategoryLabel(t)` como hoje (mais uma categoria `CAT_CRAFTED` para os itens que o Encantamento fabrica). Demais: conforme o resultado da Task 1 — nome de `C_TradeSkillUI.GetCategoryInfo(c)`, ou o nome localizado da subclasse do item (`GetItemInfoInstant` → `GetItemSubClassInfo`). Enquanto o nome não está disponível: `"..."`, e o `OnUpdate` existente redesenha a tela.

- [ ] **Step 1: Testes que falham** em `tests/test_crafts.lua`: `Times(10,1)=10`, `Times(10,2)=5`, `Times(11,2)=6`, `Times(10,1.5)=7`, `Times(1,200)=1`, `Times(5,nil)=5`, `Times(5,0)=5`; `Scale({{itemID=1,qty=2},{itemID=2,qty=1}}, 3)` = `{{1,6},{2,3}}`; `Scale({}, 4)` = `{}`; `CanBuyReady(true, nil)=false`, `CanBuyReady(false, 1)=false`, `CanBuyReady(false, nil)=true`, `CanBuyReady(false, 2)=true`.
- [ ] **Step 2:** `node tools/runlua.js tests/run_all.lua` → FAIL em `test_crafts`.
- [ ] **Step 3:** Implementar `Core/Crafts.lua`; generalizar `Core/Recipes.lua` (índice `spellID → key` montado uma vez a partir de `ns.RecipeData`); `CAT_CRAFTED` em `L` e nos 10 idiomas.
- [ ] **Step 4:** Testes → PASS. No jogo (com permissão para deploy): `/dbf debug count` mostra a contagem por profissão e a aba de Encantamento continua igual.
- [ ] **Step 5:** Commit `feat: recipes for every profession with crafts and categories`.

### Task 4: Minha lista por profissão

**Files:**
- Modify: `Core/List.lua`, `tests/test_list.lua`, `Core/Init.lua` (migração no login)

**Interfaces:**
- Consumes: `ns.Recipes.Entry(spellID)`.
- Formato salvo: `db.lists = { [key] = { default = "mat"|"ready", items = { {id=spellID, qty=n, mode="mat"|"ready"} } } }`. Encantamento de equipamento: `qty = 1`, `mode = "mat"` sempre.
- Produces (puro):
  - `List.Add(lists, spellID, qty) -> replacedSpellID|nil`: entra com `qty` normalizada e com o `default` do bloco; se já existe, só troca a quantidade; equipamento substitui o do mesmo grupo de espaço.
  - `List.Remove(lists, spellID)`, `List.Has(lists, spellID) -> bool`, `List.Count(lists) -> n`, `List.Clear(lists)`.
  - `List.SetMode(lists, spellID, mode)` (ignorado para equipamento); `List.SetBlockMode(lists, key, mode)` muda todos do bloco e o `default`.
  - `List.Blocks(lists) -> { {key, items} }` na ordem de `ns.PROFESSIONS`, só os blocos com itens.
  - `List.NormalizeQty(v) -> 1..9999` (não número ou < 1 → 1; > 9999 → 9999; fração → arredonda para baixo, mínimo 1).
  - `List.Migrate(db)`: se `db.list` é array e `db.lists` não existe, cria `db.lists.enchanting` com os IDs válidos e apaga `db.list`. Roda uma vez só.
  - `List.Sanitize(lists) -> lists` limpo (IDs desconhecidos fora, um por grupo de espaço, modos válidos).
- `SlotGroup` continua como está.

- [ ] **Step 1: Testes que falham** (reescrever `tests/test_list.lua` com um `ns.RecipeData` falso de 2 profissões):
  - os testes atuais de um por espaço, agora via `List.Add(lists, id, 1)`;
  - `Add` de poção com 10, depois com 3 → um item com `qty = 3`;
  - `SetBlockMode(lists, "alchemy", "ready")` → todos "ready" e o próximo `Add` já entra "ready";
  - `SetMode` num encantamento de equipamento não muda nada;
  - `NormalizeQty`: `nil→1`, `"abc"→1`, `0→1`, `-3→1`, `2.7→2`, `100000→9999`;
  - `Migrate({list={7418, 999999}})` → `lists.enchanting.items` = `{ {id=7418, qty=1, mode="mat"} }`, `db.list == nil`; rodar de novo não muda nada;
  - `Blocks` devolve Encantamento antes de Alquimia, mesmo adicionando Alquimia primeiro.
- [ ] **Step 2:** Testes → FAIL.
- [ ] **Step 3:** Implementar. Em `Core/Init.lua`: `List.Migrate(db)`, depois `db.lists = List.Sanitize(db.lists)`. Os pontos da UI que usam `db.list` passam a usar `db.lists` e as funções novas, com a aba e a lista atuais mostrando só o bloco de Encantamento (a UI nova vem nas Tasks 9 e 10).
- [ ] **Step 4:** Testes → PASS. Commit `feat: my list split by profession with quantity and mode`.

### Task 5: Preço do item pronto e preço da lista sem uso duplo

**Files:**
- Modify: `Core/Cost.lua`, `Core/Pricing.lua`, `tests/test_cost.lua`, `tests/test_pricing.lua`

**Interfaces:**
- Produces `Cost.Consume(listings, plan) -> remainingListings` (puro: tira do mais barato o que o plano usou).
- Produces `Pricing.Ready(itemID, qty, deps) -> row`: igual a uma linha de `Pricing.Reagents`, mas `owned` é ignorado (`toBuy = qty`), e `row.ready = true`.
- Produces `Pricing.Blocks(blocks, deps) -> { blocks = { {key, priced} }, total, complete, searchedAt }`, onde a entrada é `{ {key, reagents = {[itemID]=qty}, ready = {{itemID, qty}}} }`, já na ordem dos blocos. Um "pool" interno guarda o estoque restante por item (começa em `deps.owned`) e os anúncios restantes por item (começam em `deps.search`): cada bloco desconta o estoque só das linhas de reagente e consome anúncios de todas as linhas, nessa ordem. Sem pesquisa, usa a estimativa (`unit × toBuy`), como hoje. Cada linha de reagente traz também `usedBefore` = estoque que blocos anteriores já consumiram (para o tooltip da Task 10).
- `Pricing.Reagents` não muda (a aba de profissão continua usando).

- [ ] **Step 1: Testes que falham:**
  - `Cost.Consume({{price=50,qty=5},{price=60,qty=5}}, plan de 7)` → `{{price=60,qty=3}}`.
  - `Pricing.Ready(1, 10, deps com owned=3)` → `toBuy = 10`.
  - Dois blocos pedem 5 do item 1, com `owned = 3` e anúncios `5x 50c | 5x 70c`: bloco A compra 2 por `1s`, bloco B compra 5 (`3x 50c | 2x 70c`) por `2s 90c`; total `3s 90c` = soma dos blocos; a linha de B tem `usedBefore = 3`.
  - Review Focus 4: anúncios só `4x 50c`, A pede 3 e B pede 3, sem estoque → A completo (`1s 50c`), B `1x 50c | faltam 2`, `complete = false`, total `2s`.
  - Item 1 pronto no bloco A (10) e reagente no bloco B (10), `owned = 4`: A compra 10 (ignora o estoque), B compra 6.
- [ ] **Step 2:** Testes → FAIL.
- [ ] **Step 3:** Implementar.
- [ ] **Step 4:** Testes → PASS. Commit `feat: ready-made pricing and list blocks without double counting`.

### Task 6: Fila de compra única com itens prontos

**Files:**
- Modify: `Core/BuyQueue.lua`, `tests/test_buyqueue.lua`, `UI/Buy.lua` (`Buy.Start` passa `owned` para `New`)

**Interfaces:**
- `BuyQueue.New(items, owned)`: `items = {{itemID, need, ready}}` (`ready` = quantidade pronta, padrão 0); guarda `startOwned` de cada item no início.
- `BuyQueue.Next(q, owned)`: comprar = `max(0, ready + ToBuy(need, startOwned) - (ownedNow - startOwned))`. Com `ready = 0` o resultado é igual ao de hoje.
- Produces `BuyQueue.FromBlocks(blocks) -> items`: soma `need` (reagentes) e `ready` de todos os blocos por item, um passo por item, na ordem em que o item aparece pela primeira vez.

- [ ] **Step 1: Testes que falham:** os dois testes atuais adaptados (`New(items, owned)`); um item com `ready = 10`, `need = 0` e `owned = 4` → comprar 10; após comprar 6 (`owned = 10`) → falta 4; item com `ready = 5`, `need = 3` e `owned = 1` → comprar 7; `FromBlocks` junta o mesmo item de dois blocos num passo só.
- [ ] **Step 2:** FAIL → **Step 3:** implementar → **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat: one buy queue for the whole list, ready-made items included`.

### Task 7: Fontes — preferida e estoque dos alts

**Files:**
- Modify: `Sources/Sources.lua`, `tests/test_sources.lua`, `Core/Init.lua` (padrões no login)

**Interfaces:**
- `Sources.SetPreferred(kind, name|nil)`: a fonte com esse `name` é perguntada primeiro; as outras seguem por prioridade. Os nomes existentes são os `name` já registrados em `Sources/TSM.lua`, `Auctionator.lua` e `History.lua` (o de History é `"DBF"`).
- `Sources.SetCountAlts(bool)`: com `false`, `Sources.Owned` devolve `player, player, 0`.
- `db.settings = { searchAll = false, priceSource = nil, countAlts = true }`, aplicados no login; `db.searchEnglish` continua onde está.

- [ ] **Step 1: Testes que falham:** com TSM (100) e Auctionator (50) disponíveis e `SetPreferred("price", "Auctionator")` → o preço vem do Auctionator; se o Auctionator não sabe o item → cai no TSM; `SetCountAlts(false)` com `GetOwned → 7, 2, 5` → `2, 2, 0`.
- [ ] **Step 2:** FAIL → **Step 3:** implementar → **Step 4:** PASS. Commit `feat: preferred price source and alt stock setting`.

### Task 8: Janela redimensionável, menu de profissão e lista virtualizada

**Files:**
- Modify: `UI/MainWindow.lua`, `UI/Widgets.lua`, `Core/Init.lua` + `Locales/*` (nomes das profissões `PROF_<KEY>`, `SETTINGS`)

**Interfaces:**
- `UI.WIDTH` deixa de ser fixo: a largura das linhas segue a do `scroll` (`OnSizeChanged` refaz o `Render`).
- `UI.CreateScrollList(parent)`: `Render(descriptors)` cria frames só para as linhas visíveis mais uma margem; ao rolar, reusa o pool. A API dos descriptors não muda.
- Janela: `SetResizable(true)`, limites mínimos 380 × 300; marca no canto inferior direito com as texturas `Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up/-Down/-Highlight`; `db.window = { w, h, point, x, y }` salvo em `OnDragStop`/fim do redimensionamento.
- Cabeçalho: botão `[<Profissão> ▾]`, que abre um menu (frame próprio com um botão por profissão, na ordem de `ns.PROFESSIONS`), e a aba `Minha lista (N)` ao lado. `db.lastProfession` lembra a escolha. No lugar da caixa "Search in English", uma engrenagem (`Interface\Buttons\UI-OptionsButton`) que chama `UI.ToggleSettings()` (Task 11; até lá, sem ação).
- `UI.ShowProfession(key)` e `UI.ShowTab("list")` substituem `setTab("enchants")`.

- [ ] **Step 1:** Implementar a lista virtualizada e conferir no jogo (com permissão para deploy): na aba de Encantamento com todas as categorias abertas, a rolagem fica lisa e `/dump DontBeFooledFrame` não mostra centenas de linhas criadas.
- [ ] **Step 2:** Implementar o redimensionamento e conferir no jogo: arrastar a marca muda o tamanho, `/reload` mantém tamanho e posição, e abaixo de 380 × 300 não encolhe.
- [ ] **Step 3:** Implementar o menu de profissão e a engrenagem. `node tools/runlua.js tests/run_all.lua` → PASS (locales completos).
- [ ] **Step 4:** Commit `feat: resizable window with profession menu`.

### Task 9: Aba de profissão

**Files:**
- Rename: `UI/EnchantsTab.lua` → `UI/ProfessionTab.lua` (o `.toc` acompanha)
- Modify: `UI/Widgets.lua` (descriptor ganha `qty = { value, onChange }` e `segment = { options, selected, onSelect }`), `Core/Init.lua` + `Locales/*` (`VIEW_MAT`, `VIEW_READY`, `VIEW_BOTH`, `QTY`, `READY_TOTAL`, `MAT_TOTAL`, `RECIPE`, `SEARCH_THIS` passa a dizer "receita")

**Interfaces:**
- Consumes: `Recipes.ForProfession`, `Recipes.CanBuyReady`, `Crafts.Times/Scale`, `Pricing.Reagents`, `Pricing.Ready`, `List.Add/Has/Remove`.
- `Tab.Show(key)`: a mesma aba serve todas as profissões. Agrupa por `recipe.category`; no Encantamento, na ordem de `ns.CATEGORY_ORDER`, com `CAT_CRAFTED` por último; nas demais, por ordem alfabética do rótulo.
- Chave `(Materiais|Pronto|Ambos)` ao lado da busca, só se a profissão tem alguma receita com `output`; `db.view[key]`, padrão `"mat"`. Receita sem `CanBuyReady` mostra só materiais.
- Linha de receita com `output`: campo de quantidade (EditBox numérico; `List.NormalizeQty` ao sair do campo; guardado em `qtyByRecipe[spellID]` da sessão, padrão 1). Lupa = pesquisa o que a chave mostra (reagentes escalados, item pronto ou os dois). `+` = `List.Add(lists, spellID, qty)`.
- Receita (fórmula/plano) à direita, como `UI.FormulaText` hoje, com o rótulo `RECIPE` fora do Encantamento.
- Busca com `db.settings.searchAll = true` e texto preenchido: resultados de todas as profissões, agrupados por profissão (cabeçalho `PROF_<KEY>`) e depois por categoria.

- [ ] **Step 1:** Implementar e conferir no jogo, sem ter a profissão, em Alquimia: quantidade 10 numa receita que rende 1 → reagentes ×10; em "Pronto", a lupa pesquisa o item e mostra `Nx preço | …` para 10, mesmo tendo algumas na bolsa; "Ambos" mostra as duas partes; o Encantamento continua igual ao de hoje.
- [ ] **Step 2:** `node tools/runlua.js tests/run_all.lua` → PASS. Commit `feat: one tab per profession with quantity and ready-made view`.

### Task 10: Minha lista em blocos

**Files:**
- Modify: `UI/ListTab.lua`, `UI/ProfessionTab.lua` (`UI.SearchReagents` vira `UI.SearchItems(items, onDone)`, usado pelas duas abas), `UI/Buy.lua` (`Buy.Start` aceita itens com `ready`), `Core/Init.lua` + `Locales/*` (`SEARCH_ALL`, `GRAND_TOTAL`, `RECIPES_FOOTER` no lugar de `FORMULAS_FOOTER`)

**Interfaces:**
- Consumes: `List.Blocks`, `List.SetMode/SetBlockMode/Remove/Clear/Count`, `Pricing.Blocks`, `BuyQueue.FromBlocks`.
- Cada bloco: cabeçalho com nome da profissão, `(Materiais|Pronto)` (se o bloco tem receita com `output`), lupa (pesquisa só os itens do bloco), total do bloco. Receitas: nome, quantidade editável, `(Materiais|Pronto)`, `x`. Reagentes somados do bloco abaixo das receitas; receitas em "Pronto" com seus anúncios.
- Rodapé: `Total geral`, `Pesquisar tudo` (pesquisa todos os itens da lista, sem repetir, e então `Buy.Start(BuyQueue.FromBlocks(...))`), e a soma das receitas que não estão aprendidas fora do total.
- O tooltip de "tem N" mostra quanto um bloco anterior já usou.

- [ ] **Step 1:** Implementar e conferir no jogo: um encantamento + 10 poções em "Materiais" + 1 bolsa em "Pronto"; a soma dos totais dos blocos é igual ao total geral; um reagente comum a dois blocos só é descontado do estoque uma vez; "Pesquisar tudo" abre a compra item por item, uma vez por item; a lista antiga da 1.0.1 aparece como bloco Encantamento.
- [ ] **Step 2:** Testes → PASS. Commit `feat: my list in profession blocks with grand total`.

### Task 11: Painel de configurações

**Files:**
- Create: `UI/Settings.lua` (no `.toc` depois de `MainWindow.lua`)
- Modify: `Core/Init.lua` + `Locales/*` (`SET_ENGLISH`, `SET_SEARCH_ALL`, `SET_PRICE_SOURCE`, `SET_SOURCE_AUTO`, `SET_COUNT_ALTS`, `SET_MINIMAP`, `SET_RESET_WINDOW`)

**Interfaces:**
- `UI.ToggleSettings()`: painel preso ao lado direito da janela, com as 6 opções do spec, nesta ordem: Search in English (`db.searchEnglish`); buscar em todas as profissões (`db.settings.searchAll`); fonte de preço (Automática / TSM / Auctionator / Don't Be Fooled → `Sources.SetPreferred`); contar estoque dos outros personagens (`Sources.SetCountAlts`); mostrar botão do minimapa (`UI.ToggleMinimapButton`); botão Restaurar janela (apaga `db.window` e centraliza em 380 × 500).
- O texto "Search in English" continua igual em todos os idiomas, como hoje.

- [ ] **Step 1:** Implementar e conferir no jogo: cada opção muda a tela na hora e sobrevive a `/reload`.
- [ ] **Step 2:** Testes → PASS. Commit `feat: settings panel behind the gear button`.

### Task 12: Textos para jogadores e versão

**Files:**
- Modify: `DontBeFooled.toc` (`## Notes` e as 10 `Notes-xx`: "todas as profissões"), `docs/curseforge-description.md` (mesma voz de goblin, sem nomes de NPCs existentes), `README.md` (é a mesma descrição), `docs/development.md` (gerador novo)

- [ ] **Step 1:** Atualizar os textos.
- [ ] **Step 2:** `node --test tools/gen-recipes.test.js` e `node tools/runlua.js tests/run_all.lua` → PASS.
- [ ] **Step 3:** Commit `docs: describe every profession`. A versão (`tools/package.ps1 -Version 1.1.0`) e o upload ficam com o usuário.
