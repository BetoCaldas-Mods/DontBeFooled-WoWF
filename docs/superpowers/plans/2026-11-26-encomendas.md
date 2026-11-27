# Don't Be Fooled 1.2.0 — Encomendas · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Uma categoria nova, "Encomendas", com duas páginas em tabela — Escrituras do Artífice (reputação) e Caixotes
Extraviados (Favor Mercantil) — que mostram só o que dá para comprar ou fazer, com o custo por rep / por Favor, busca na
AH, botão Craft quando fazer sai mais barato, e um bloco "Encomendas" em Minha lista.

**Architecture:** Os dados (escrituras e caixotes) são coletados do Wowhead Forever por um script de navegador, salvos
em JSON no repositório e convertidos em `Data/Orders.lua` por um gerador Node testado — como as receitas. As contas
(custo do item = menor entre pronto e materiais, filtro, agrupamento, quem sabe fazer, encaixe da janela, reticências no
meio) ficam em módulos puros testados com fengari. A UI ganha um widget de tabela com colunas medidas pelo conteúdo e
uma página `UI/OrdersTab.lua`; o menu de profissões ganha o grupo ENCOMENDAS; Minha lista ganha o bloco `orders`.

**Tech Stack:** Lua 5.1 (Interface 16001), frames criados em Lua; Node.js para o gerador (`node --test`) e para os testes
Lua (`node tools/runlua.js tests/run_all.lua`); navegador embutido para a coleta no Wowhead.

**Spec:** `docs/superpowers/specs/2026-11-26-encomendas-design.md`. Mockups: canvas
https://claude.ai/artifact/DUMQwhkT8z5HgMbBkPzagi (C1 = escrituras, C2 = caixotes, A1 = menu).

## Global Constraints

- Todo arquivo começa com `local ADDON, ns = ...`; nenhuma global nova. Lua 5.1 (sem `//`, `goto`, `table.unpack`, `utf8`).
- Módulos puros (sem API do jogo) ganham: `Core/Orders.lua`, `Core/Known.lua`, `Core/TableLayout.lua`.
- Todo texto novo vai para `L` em `Core/Init.lua` **e** para os 10 arquivos de `Locales/` na mesma task (`tests/test_locales.lua` exige).
- Nome da categoria: "Encomendas" (en: "Orders"). Menu: separador + cabeçalho `ENCOMENDAS · <facção>` (pode quebrar linha, fica assim) + "Escrituras do Artífice" + "Caixotes Extraviados".
- Facção mostrada: Aliança = "Azeroth Commerce Authority" (faction 2586), Horda = "Durotar Supply & Logistics" (2587), nomes do jogo via `GetFactionInfoByID` quando houver.
- Rep por escritura: Journeyman 75, Expert 125, Artisan 200 (vem do dado de cada escritura, não fixo no código).
- Favor por caixote, confirmado nas missões 91899–91907: branco 5 / 10 / 15 / 20, verde 10 / 20 / 30 / 40 (Aprendiz / Profissional / Especialista / Artífice). Vem do dado de cada caixote.
- Item pedido pela escritura = **menor** entre comprar pronto e fazer com materiais; "fazer" só conta se o personagem ou um alt da mesma facção sabe a receita. Botão **Craft** só aparece quando fazer é o mais barato; senão, "---" com a mesma largura.
- Filtro: a escritura precisa estar à venda; o item precisa estar à venda pronto **ou** dar para fazer (receita conhecida e todos os materiais com preço). Busca segue o mesmo filtro. Linha de resumo avisa quantas ficaram ocultas.
- Caixote: só a opção de enchimento mais barata aparece; só aparecem caixotes à venda com ao menos uma opção com preço.
- Escrituras sempre agrupadas por zona (grupo "Local desconhecido" no fim); caixotes por nível. Dentro do grupo, ordem por custo por rep / por Favor, crescente.
- Qtd só nos caixotes; multiplica caixote, itens, Favor, custo e total (Por Favor não muda). Escrituras são diárias: qtd 1.
- Item pronto **não desconta** estoque; reagentes e itens de enchimento **descontam** (regra das profissões).
- Nomes de escrituras/caixotes/itens vêm do jogo (`GetItemInfo`), na língua do cliente; nome do caixote sem o prefixo antes de `": "`. Busca também pelo nome em inglês quando `db.searchEnglish`.
- Janela: enquanto `db.window.manual` não é `true`, a largura acompanha a tabela (nomes completos). Depois de redimensionar pela alça, a largura fica e textos que não cabem levam "…" no meio.
- Antes de rodar `tools/deploy.ps1`, perguntar ao usuário (ele joga com a cópia do CurseForge). `tools/deploy.ps1` tem uma mudança local do usuário: nunca commitar esse arquivo.

## Review Focus

1. Escritura cujo item não tem receita nos dados nem anúncio → some da tabela e entra na contagem do aviso, sem erro. Teste na Task 4.
2. Caixote com algumas opções sem preço → escolhe a mais barata **entre as que têm preço**; todas sem preço → caixote oculto. Teste na Task 4.
3. Alt da outra facção sabe a receita → não conta como "sabe fazer" (não dá para mandar o item). Teste na Task 3.
4. Lista salva com um caixote/escritura que saiu dos dados, ou um item de `orders` com o mesmo número de um spellID → o item some do bloco no `Sanitize` e `List.Has(spellID)` das profissões não enxerga o bloco `orders`. Teste na Task 5.
5. Nome longo com acento numa janela estreita → "…" no meio sem cortar um caractere UTF-8 ao meio; largura menor que "…" → só "…". Teste na Task 6.

---

### Task 1: Verificação no jogo (porta de entrada)

**Files:**
- Modify: `Core/Debug.lua` (subcomando `orders`)

**Interfaces:**
- Produces: `/dbf debug orders <spellID> <areaID> <itemID>` que imprime, cada chamada em `pcall` (imprime `nil` ou o erro): `IsPlayerSpell(spellID)`, `IsSpellKnown(spellID)`; com a janela de profissão aberta, quantos IDs `C_TradeSkillUI.GetAllRecipeIDs()` devolve e o `learned` de `C_TradeSkillUI.GetRecipeInfo(spellID)`; `C_Map.GetAreaInfo(areaID)`; `GetItemInfo(itemID)` (nome) e `GetFactionInfoByID(2586)`/`(2587)` (nome).

- [ ] **Step 1:** Implementar o subcomando.
- [ ] **Step 2:** Pedir ao usuário permissão para o deploy e que rode no jogo, num personagem **com** Alquimia e Elixir de Força do Ogro (spell 3188) aprendido: `/dbf debug orders 3188 36 264011`, primeiro com a janela de Alquimia fechada, depois aberta.
- [ ] **Step 3:** Registrar em `.superpowers/sdd/2026-11-26-encomendas/probe.md`. Decide a Task 3: se `IsPlayerSpell` acerta, o registro usa o login; senão, só a janela de profissão (`GetAllRecipeIDs` + `learned`). Se `C_Map.GetAreaInfo(36)` não der "Montanhas de Alterac", a Task 2 grava também o nome em inglês da zona e a UI usa esse nome. Se nada disser quais receitas o personagem sabe, **parar** e voltar ao usuário (o Craft depende disso).
- [ ] **Step 4:** Commit `chore: add /dbf debug orders probe`.

### Task 2: Dados das escrituras e dos caixotes

**Files:**
- Create: `tools/scrape-orders.js` (roda no console do navegador em `https://www.wowhead.com/forever/`), `tools/data/orders-wowhead.json` (saída da coleta, commitada), `tools/gen-orders.js`, `tools/gen-orders.test.js`, `tools/fixtures/orders.sample.json`, `Data/Orders.lua` (gerado)
- Modify: `DontBeFooled.toc` (`Data\Orders.lua` depois de `Data\Professions.lua`), `docs/development.md` (como coletar e gerar)

**Interfaces:**
- JSON (`tools/data/orders-wowhead.json`):
  `{ "writs": [ { "item": 264011, "quest": 94004, "en": "Craftsman's Writ: Elixir of Ogre's Strength", "req": { "item": 3391, "qty": 1 }, "rep": 75, "npc": "Piq'tiko", "area": 36 | null } ], "crates": [ { "item": 248682, "en": "Waylaid Crate: Apprentice Herbs", "tier": 1, "quality": 1, "favor": 5, "options": [ { "item": 2447, "qty": 20 } ] } ] }`.
- Coleta (como foi verificado no Wowhead em 2026-11-26): escrituras = itens "Escritura do Artífice: …" de `/forever/pt/search?q=Escritura do Artífice` cuja página `/forever/pt/item=<id>` começa uma missão; da missão: `reprewards` (rep), "Fim: [url=…/npc=<id>/…]<nome>" (NPC), a chave do `Mapper` `objectives` (área), e o item pedido + quantidade ("solicita Nx …" e o link `item=`). Caixotes = itens "Caixote Extraviado: …" (ids 248682–248713); opções = linhas "- N <item>" do tooltip, com o ID do link de cada item; `quality` = classe `q1`/`q2` do nome; `tier` pelo nome (Aprendiz 1, Profissional 2, Especialista 3, Artífice 4); `favor` = tabela das Global Constraints. Nomes `en` da página `/forever/item=<id>` (inglês).
- Lua (`Data/Orders.lua`): `ns.OrderData = { writs = { [264011] = { i = 3391, n = 1, r = 75, z = 36, npc = "Piq'tiko", en = "…" } }, crates = { [248682] = { t = 1, fv = 5, en = "…", o = { { 2447, 20 }, … } } } }`; área desconhecida → `z = false`.
- CLI: `node tools/gen-orders.js tools/data/orders-wowhead.json Data/Orders.lua`; imprime as contagens.

- [ ] **Step 1: Testes que falham** em `tools/gen-orders.test.js` com `orders.sample.json` (2 escrituras, uma com `area: null`; 2 caixotes, um branco e um verde):
  - `generate(sample)` começa com `local ADDON, ns = ...\nns.OrderData = {\n`;
  - casa com `/\[264011\] = \{ i = 3391, n = 1, r = 75, z = 36, npc = "Piq'tiko", en = "[^"]+" \},/`;
  - a de `area: null` sai com `z = false`;
  - o caixote branco sai com `t = 1, fv = 5` e `o = { { 2447, 20 },` …;
  - `validate(json)` lança erro para escritura sem `req.item`, `rep` fora de {75,125,200}, caixote sem opções ou `favor` diferente da tabela para `(tier, quality)`.
- [ ] **Step 2:** `node --test tools/gen-orders.test.js` → FAIL.
- [ ] **Step 3:** Implementar `validate(json)`, `generate(json) -> luaSource` (chaves em ordem numérica) e a CLI em `tools/gen-orders.js`; aspas e `\` escapados nos nomes.
- [ ] **Step 4:** `node --test tools/gen-orders.test.js` → PASS.
- [ ] **Step 5:** Escrever `tools/scrape-orders.js` (uma função `async` que devolve o JSON acima e o copia com `copy()`), rodar no navegador embutido em wowhead.com/forever, salvar em `tools/data/orders-wowhead.json`. Esperado: perto de 152 escrituras e 31 caixotes; listar no `probe.md` as escrituras sem área.
- [ ] **Step 6:** Gerar `Data/Orders.lua`, incluir no `.toc`, `node tools/runlua.js tests/run_all.lua` → tudo passa (o `tests/parse_all.lua` existente carrega o arquivo). Commit `feat: craftsman's writ and waylaid crate data`.

### Task 3: Quem sabe fazer o quê

**Files:**
- Create: `Core/Known.lua`, `Sources/Known.lua`, `tests/test_known.lua`
- Modify: `Core/Recipes.lua` (índice por item fabricado), `tests/run_all.lua`, `DontBeFooled.toc` (`Core\Known.lua` com os puros; `Sources\Known.lua` depois de `Sources\Stock.lua`), `Core/Init.lua` (`db.known` tabela)

**Interfaces:**
- Salvo: `db.known[realm][charName] = { faction = "Alliance"|"Horde", spells = { [spellID] = true }, seen = time }`.
- Produces (puro) `ns.Known.Crafter(chars, current, faction, spellIDs, countAlts) -> "player"|"alt"|nil`: `"player"` se o personagem atual sabe algum dos `spellIDs`; senão `"alt"` se `countAlts` e um personagem da mesma `faction` (ou sem facção gravada) sabe; senão nil.
- Produces `ns.Recipes.ForOutput(itemID) -> { spellID, ... }` (ordenado; vazio se nenhum), montado uma vez de `ns.RecipeData[*][id].o`.
- Produces `ns.Known.CrafterOf(itemID) -> "player"|"alt"|nil, spellID|nil` em `Sources/Known.lua` (lê `db.known`, `UnitFactionGroup`, `db.settings.countAlts`); `spellID` = a primeira receita conhecida.
- Registro conforme a Task 1: no login (`IsPlayerSpell` para cada spellID de `ns.RecipeData`) e/ou em `TRADE_SKILL_SHOW`/`TRADE_SKILL_LIST_UPDATE` (`GetAllRecipeIDs` + `learned`), juntando ao que já foi gravado da mesma profissão; ao gravar, `ns.UI.Refresh()`.

- [ ] **Step 1: Testes que falham** em `tests/test_known.lua`: atual sabe → `"player"`; só um alt da mesma facção sabe → `"alt"`; mesmo alt com `countAlts = false` → nil; alt da outra facção → nil; alt sem facção gravada → `"alt"`; nenhum → nil; `spellIDs` vazio → nil.
- [ ] **Step 2:** Testes → FAIL. **Step 3:** Implementar. **Step 4:** Testes → PASS.
- [ ] **Step 5:** Commit `feat: remember which recipes each character knows`.

### Task 4: Contas das encomendas

**Files:**
- Create: `Core/Orders.lua`, `tests/test_orders.lua`
- Modify: `tests/run_all.lua`, `DontBeFooled.toc` (`Core\Orders.lua` com os puros)

**Interfaces:**
- Consumes: `ns.OrderData`, `ns.Search`, `ns.Crafts`.
- `deps` (injetado; a UI monta com `ns.Pricing`/`ns.Sources`/`ns.Known`/`ns.Recipes`):
  `ready(itemID, qty) -> copper|nil` (sem descontar estoque), `reagents(list {{itemID, qty}}) -> copper|nil` (desconta estoque; nil se algum sem preço), `materials(itemID, qty) -> copper|nil` (receita mais barata de `ForOutput`, `Crafts.Times`/`Scale`, `reagents`), `crafter(itemID) -> "player"|"alt"|nil`.
- Produces (puro):
  - `Orders.ItemCost(readyTotal, matTotal, crafter) -> { total, via = "ready"|"mat", craft = bool } | nil`: `mat` só vale com `crafter`; escolhe o menor dos que existem (empate → `ready`); `craft = via == "mat"`.
  - `Orders.WritRow(writID, data, deps) -> row | nil`: `row = { id, itemID, qty = data.n, rep = data.r, zone = data.z, npc, writCost, item = ItemCost(...), total, perRep = round(total / rep) }`; nil se a escritura ou o item não tem custo.
  - `Orders.CrateRow(crateID, data, qty, deps) -> row | nil`: `qty` normalizada como `List.NormalizeQty`; opção mais barata = menor `deps.reagents({{item, n*qty}})` entre as que têm preço; `row = { id, favor = fv*qty, crateCost = ready(id, qty), fill = {itemID, qty}, fillCost, total, perFavor = round((crateCost + fillCost) / (fv*qty)) }`; nil se o caixote ou todas as opções não têm preço.
  - `Orders.Group(rows, keyOf, labelOf, unknownLast) -> { {key, label, items} }`: dentro do grupo por `per` (perRep/perFavor) e depois por `id`; grupos pelo menor `per` do grupo; `unknownLast` = a chave `false` vai para o fim. Caixotes: grupos na ordem do nível (1..4), passando `keyOf = tier` e ordem fixa.
  - `Orders.Matches(query, names) -> bool`: `names` = lista de strings (nome da escritura/caixote, do item, nomes em inglês); usa `ns.Search.Matches` sobre a concatenação.

- [ ] **Step 1: Testes que falham** em `tests/test_orders.lua` (deps falsos com tabelas de preço):
  - `ItemCost(5000, 3000, "alt")` → `{total=3000, via="mat", craft=true}`; `ItemCost(5000, 3000, nil)` → `via="ready"`; `ItemCost(nil, 3000, "player")` → `via="mat"`; `ItemCost(3000, 3000, "player")` → `ready`; `ItemCost(nil, nil, "player")` → nil; `ItemCost(nil, 3000, nil)` → nil.
  - `WritRow`: escritura 7489 + item pronto 2390, rep 125 → `total 9879`, `perRep 79`; item sem anúncio e sem receita → nil (Review Focus 1); escritura sem preço → nil.
  - `CrateRow` com opções `{2447×20 = 200, 765×20 = nil, 2449×10 = 400}`, caixote 300, `fv` 10, qty 1 → `fill = {2447, 20}`, `total 500`, `perFavor 50`; com qty 2 → `fill = {2447, 40}`, `favor 20`, `total 1000`, `perFavor 50`; todas as opções nil → nil (Review Focus 2).
  - `Group`: zonas "B" (per 80, 120) e "A" (per 90) e `false` (per 10) → ordem B, A, false; dentro de B: 80, 120.
  - `Matches("botoes", {"Plantas de Aprendiz", "Botões-da-paz"})` → true; `Matches("herbs", {"Plantas de Aprendiz", "Waylaid Crate: Apprentice Herbs"})` → true.
- [ ] **Step 2:** FAIL. **Step 3:** Implementar. **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat: price writs and crates`.

### Task 5: Bloco "Encomendas" em Minha lista (lógica)

**Files:**
- Modify: `Core/List.lua`, `Core/ListPlan.lua`, `tests/test_list.lua`, `tests/test_listplan.lua`

**Interfaces:**
- Salvo: `db.lists.orders = { items = { { kind = "writ"|"crate", id = itemID, qty = n, mode = "ready"|"mat" } } }`. Escritura: `qty = 1`; caixote: `mode = "mat"` sempre (o enchimento é reagente).
- Produces:
  - `List.AddOrder(lists, kind, id, qty, mode)`, `List.RemoveOrder(lists, kind, id)`, `List.HasOrder(lists, kind, id) -> bool`, `List.SetOrderQty(lists, kind, id, qty)`, `List.SetOrderMode(lists, kind, id, mode)` (só escritura).
  - `find` das receitas (`Has`, `Remove`, `SetQty`, `SetMode`) ignora o bloco `orders`.
  - `List.Blocks(lists)` devolve `{ key = "orders", items }` **depois** das profissões. `List.Count` conta os itens de `orders` também.
  - `List.Sanitize` mantém de `orders` só itens com `kind` válido e `id` presente em `ns.OrderData[kind .. "s"]`, sem repetidos.
  - `ListPlan.Build(blocks, getRecipe, canBuyReady, orderParts)`: para o bloco `orders`, `orderParts(item) -> { ready = {{itemID, qty}}, reagents = {[itemID] = qty} } | nil` (nil = ainda carregando → `loaded = false`). Escritura: `ready` = escritura ×1 + (modo `ready`: item × `n`); modo `mat`: reagentes da receita × `Crafts.Times(n, yield)`. Caixote: `ready` = caixote × `qty`; `reagents` = opção mais barata × `qty`.
- `UI.SearchItems` e `BuyQueue.FromBlocks` não mudam: o bloco `orders` usa o mesmo formato.

- [ ] **Step 1: Testes que falham:**
  - `AddOrder(l, "crate", 248682, 3)` → `HasOrder` true, `Count` 1; de novo com 5 → um item com `qty 5`; `AddOrder(l, "writ", 264011, 4, "mat")` → `qty 1`.
  - Um caixote com `id` igual a um spellID da lista falsa: `List.Has(l, id)` continua false e `List.Remove(l, id)` não mexe no bloco `orders` (Review Focus 4).
  - `Blocks` com encantamento e `orders` → encantamento primeiro, `orders` por último.
  - `Sanitize({ orders = { items = { {kind="crate", id=248682, qty=2}, {kind="crate", id=1, qty=1}, {kind="x", id=248682} } } })` → só o primeiro.
  - `ListPlan.Build` com `orderParts` falso: escritura modo `mat` gera os reagentes da receita; caixote qty 2 gera `ready {248682, 2}` e o reagente da opção × 2; `orderParts` nil → `loaded = false`.
- [ ] **Step 2:** FAIL. **Step 3:** Implementar. **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat: orders block in my list`.

### Task 6: Larguras de coluna e reticências no meio

**Files:**
- Create: `Core/TableLayout.lua`, `tests/test_tablelayout.lua`
- Modify: `tests/run_all.lua`, `DontBeFooled.toc`

**Interfaces:**
- Produces (puro):
  - `TableLayout.Natural(columns, cellWidths, pad) -> widths, total`: `columns = { {key, min} }`, `cellWidths[key] = {w, ...}` (cabeçalho incluso); largura = `max(min, maior célula) + 2*pad`; `total` = soma.
  - `TableLayout.Fit(widths, available, elastic) -> widths`: se `total <= available`, igual; senão tira o excesso só das colunas em `elastic` (lista de índices), proporcional à largura de cada uma, nunca abaixo de 40 px.
  - `TableLayout.MiddleEllipsis(text, maxWidth, measure) -> text`: `measure(s) -> px`; se cabe, igual; senão mantém o começo e o fim (começo com um caractere a mais quando ímpar) com "…" no meio, cortando só em início de caractere UTF-8 (byte que não é `\128`–`\191`); se nem "…" cabe, devolve "…".

- [ ] **Step 1: Testes que falham** (medida falsa: 1 px por caractere UTF-8, "…" = 1):
  - `Natural({{key="a",min=10},{key="b",min=10}}, {a={30,5}, b={4}}, 4)` → `{38, 18}`, total 56.
  - `Fit({100, 50, 50}, 160, {1})` → `{60, 50, 50}`; `Fit({100, 100}, 120, {1, 2})` → `{60, 60}`; nunca abaixo de 40.
  - `MiddleEllipsis("Badulaques de Aprendiz", 11, m)` → `"Badul…endiz"`; `MiddleEllipsis("Poção de Proteção", 9, m)` → `"Poçã…eção"` (bytes UTF-8 inteiros; Review Focus 5); `MiddleEllipsis("abc", 0, m)` → `"…"`; texto que cabe volta igual.
- [ ] **Step 2:** FAIL. **Step 3:** Implementar. **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat: column widths and middle ellipsis`.

### Task 7: Widget de tabela

**Files:**
- Create: `UI/Table.lua`
- Modify: `DontBeFooled.toc` (depois de `UI\Widgets.lua`)

**Interfaces:**
- Consumes: `ns.TableLayout`, `UI.Money`, `UI.CreateScrollList` (só como referência de rolagem/reuso de linhas).
- Produces `UI.CreateTable(parent) -> tbl` com:
  - `tbl:Render(columns, rows, fixedWidth|nil)`. `columns = { {key, label, align = "LEFT"|"RIGHT", min, elastic = bool} }`. `rows`: `{ group = "Badlands" }` (faixa dourada de largura total) ou `{ cells = { [key] = cell }, tooltip = fn|nil }`, com `cell` = `{ text = "...", color = {r,g,b}|nil }`, `{ money = copper }`, `{ qty = n, onChange = fn(n) }`, `{ button = "craft"|"dash" , onClick }`, `{ icons = { {icon, tip, onClick, dim} } }`.
  - Mede cada célula com um FontString escondido, usa `TableLayout.Natural`; com `fixedWidth` aplica `Fit` (colunas `elastic`) e `MiddleEllipsis` nas células de texto dessas colunas; linhas alternam fundo escuro (`0.07`); cabeçalho em maiúsculas, cinza, com "▲" na coluna de ordenação.
  - `tbl:NaturalWidth() -> px` da última renderização (soma das colunas + rolagem).
  - Linhas e células reaproveitadas entre renderizações (sem criar frames a cada `Render`); rolagem vertical.
  - Botão "Craft": largura fixa 46 px, borda dourada; "dash" = texto "---" cinza com os mesmos 46 px.

- [ ] **Step 1:** Implementar. Sem teste automático (só API do jogo); a lógica testável já está na Task 6.
- [ ] **Step 2:** `node tools/runlua.js tests/parse_all.lua` → o arquivo compila. Commit `feat: table widget`.

### Task 8: Páginas Escrituras e Caixotes, menu e largura da janela

**Files:**
- Create: `UI/OrdersTab.lua`
- Modify: `UI/MainWindow.lua`, `UI/Settings.lua` (Restaurar janela também limpa `manual`), `UI/ProfessionTab.lua` (expor `UI.ToggleOrder`), `Core/Init.lua` + `Locales/*.lua` (textos abaixo), `DontBeFooled.toc`

**Interfaces:**
- Consumes: `ns.Orders` (Task 4), `ns.Known.CrafterOf` e `ns.Recipes.ForOutput` (Task 3), `ns.List.*Order*` (Task 5), `UI.CreateTable` (Task 7), `UI.SearchItems`, `ns.Pricing.Live`.
- `db.lastProfession` aceita também `"writs"` e `"crates"`; `UI.ShowProfession(key)` mostra a página de encomendas para essas chaves.
- Menu: depois das profissões, um separador, o cabeçalho `L.ORDERS_HEADER` formatado com o nome da facção (cinza, pequeno, pode quebrar linha) e as entradas `L.ORDERS_WRITS`, `L.ORDERS_CRATES`, com o mesmo check das profissões.
- `UI.OrdersTab.Show(kind)` (`"writs"`|`"crates"`): busca no topo (texto `L.ORDERS_SEARCH_HINT`), linha de resumo, tabela.
  - Escrituras: colunas `L.COL_WRIT` (elastic), `L.COL_PROFESSION`, `L.COL_REP`, `L.COL_WRIT_PRICE`, `L.COL_ITEM` (dinheiro + Craft/dash), `L.COL_TOTAL`, `L.COL_PER_REP`, ícones. Grupos = zona por `C_Map.GetAreaInfo(z)` (Task 1), `false` → `L.UNKNOWN_PLACE`. Nome do item em verde/branco pela raridade. Tooltip da linha: NPC e zona.
  - Caixotes: colunas `L.COL_CRATE` (elastic), `L.COL_FAVOR`, `L.COL_VALUE`, `L.COL_FILL` (elastic), `L.COL_COST`, `L.COL_TOTAL`, `L.COL_PER_FAVOR`, `L.QTY`, ícones. Grupos = `L.TIER_1`..`L.TIER_4`. Qtd por caixote guardada na sessão, como nas profissões.
  - Ícones de cada linha: lupa (`UI.SearchItems`: escritura/caixote como `ready` + item pronto ou materiais/enchimento como `need`; esmaecida sem AH) e lista (`List.AddOrder`/`RemoveOrder`, mesmo ícone das receitas). Craft = `List.AddOrder(l, "writ", id, 1, "mat")` + `ns.Print(L.CRAFT_ADDED)`.
  - Resumo: escrituras `L.WRITS_SUMMARY` (`%d de %d escrituras à venda · %d ocultas: falta a escritura ou o item na AH`), caixotes `L.CRATES_SUMMARY` (`%d de %d caixotes à venda`).
- Largura: ao mostrar uma página de encomendas e `not db.window.manual`, `frame:SetWidth(min(tbl:NaturalWidth() + 20, tela))` **sem** gravar em `db.window.w`; com `manual`, usa a largura atual e chama `Render` com `fixedWidth`. Ao voltar para uma profissão, volta para `db.window.w` (ou `UI.WIDTH`). Soltar a alça grava `db.window.manual = true`. `saveWindow` só grava `w` quando está numa profissão ou `manual`.
- Textos novos (en / pt): `ORDERS_HEADER` "ORDERS · %s" / "ENCOMENDAS · %s", `ORDERS_WRITS` "Craftsman's Writs" / "Escrituras do Artífice", `ORDERS_CRATES` "Waylaid Crates" / "Caixotes Extraviados", `ORDERS_SEARCH_HINT` "Search writ, crate or item" / "Buscar escritura, caixote ou item", `COL_WRIT` "WRIT ASKS FOR" / "ESCRITURA PEDE", `COL_PROFESSION`, `COL_REP`, `COL_WRIT_PRICE` "WRIT" / "ESCRITURA", `COL_ITEM`, `COL_TOTAL`, `COL_PER_REP` "PER REP" / "POR REP", `COL_CRATE`, `COL_FAVOR`, `COL_VALUE`, `COL_FILL` "FILL WITH (CHEAPEST)" / "ENCHER COM (MAIS BARATO)", `COL_COST`, `COL_PER_FAVOR`, `CRAFT` "Craft" / "Craft", `CRAFT_TIP` "You or an alt can make it for less: adds the missing materials to my list" / "Você ou um alt faz mais barato: põe na lista os materiais que faltam", `CRAFT_ADDED`, `UNKNOWN_PLACE` "Unknown place" / "Local desconhecido", `TIER_1`..`TIER_4` "Apprentice/Journeyman/Expert/Artisan" / "Aprendiz/Profissional/Especialista/Artífice", `WRITS_SUMMARY`, `CRATES_SUMMARY`, `HAND_IN` "Hand in: %s · %s" / "Entregar a %s · %s". Demais idiomas traduzidos na mesma task.

- [ ] **Step 1:** Textos em `L` e nos 10 idiomas; `node tools/runlua.js tests/run_all.lua` → `test_locales` passa.
- [ ] **Step 2:** Implementar `UI/OrdersTab.lua`, o menu e a largura.
- [ ] **Step 3:** Testes e `parse_all` passam. Pedir permissão para o deploy; no jogo, conferir com o usuário: menu com o grupo; escrituras por zona com Craft/"---"; caixotes por nível; Qtd multiplica; lupa busca e o Próximo avança; nomes inteiros com a janela alargando; depois de redimensionar, "…" no meio.
- [ ] **Step 4:** Commit `feat: writs and crates pages`.

### Task 9: Bloco Encomendas na aba Minha lista

**Files:**
- Modify: `UI/ListTab.lua`, `Core/Init.lua` + `Locales/*.lua` (`PROF_ORDERS` "Orders" / "Encomendas")

**Interfaces:**
- Consumes: `List.Blocks` com `orders` (Task 5), `ListPlan.Build(..., orderParts)` com `orderParts` montado de `ns.Orders`/`deps` (Task 4).
- O bloco `orders` aparece por último com o título `L.PROF_ORDERS`, total e lupa próprios, como os outros. Cada item: nome da escritura/caixote, Qtd (só caixote), chave Materiais | Pronto (só escritura com receita conhecida), remover.

- [ ] **Step 1:** Implementar; textos nos 11 idiomas; testes passam.
- [ ] **Step 2:** No jogo (com permissão): lista com um bloco de profissão e o de Encomendas; "Pesquisar tudo" percorre os dois numa fila só; total geral = soma dos blocos.
- [ ] **Step 3:** Commit `feat: orders block in the my list tab`.

### Task 10: Versão 1.2.0

**Files:**
- Modify: `CHANGELOG.md`, `docs/curseforge-description.md`, `README.md`, `docs/development.md` (comandos de coleta/geração), `docs/superpowers/specs/2026-11-26-encomendas-design.md` (status "implementado")

- [ ] **Step 1:** Seção `## 1.2.0` no CHANGELOG com as duas páginas, o Craft, o bloco Encomendas e a janela que se ajusta; descrição do CurseForge na mesma voz das anteriores.
- [ ] **Step 2:** `node tools/runlua.js tests/run_all.lua` e `node --test tools/gen-recipes.test.js tools/gen-orders.test.js` → tudo passa.
- [ ] **Step 3:** Commit `docs: 1.2.0 changelog and description`. Pacote e release (`tools/package.ps1 -Version 1.2.0`, merge e tag) só quando o usuário pedir.
