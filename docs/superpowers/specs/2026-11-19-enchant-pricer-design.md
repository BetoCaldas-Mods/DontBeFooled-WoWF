# Don't Be Fooled — design

Data: 2026-11-19 · Cliente: WoW Forever (Interface 16001) · Pasta do jogo: `K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns`

## Intenção
Saber quanto custa de verdade um encantamento — reagente por reagente, anúncio por anúncio — **sem ter a profissão
Encantamento**, para não ser enganado na hora de comprar materiais ou pagar um encantador. Nenhum addon existente
(CraftProfit, ForeverRecipes, PRR, Recipe Registry, Craftwise…) faz isso sem a profissão e com o detalhamento por anúncio.

## Objetivos
1. Janela com a lista de todos os encantamentos do Forever e um campo de busca que filtra por **nome e descrição** do
   encantamento, no idioma do cliente. A busca não procura por reagente.
2. Cada linha da lista mostra o nome do encantamento e, **separado**, o preço da fórmula (o item que ensina a receita).
   A fórmula nunca entra nos reagentes, na pesquisa nem no total.
3. Clicar no encantamento **expande uma sublista** com os reagentes: quantidade, quanto já tem, preço de cada um e,
   na última linha, o total.
4. O quanto já tem é a soma de **bolsa, banco e correio de todos os chars da conta**, e é descontado do que comprar.
5. Preço de cada reagente no formato de anúncios: `5x 50c | 2x 55c | 3x 78c | Total 5s 94c`.
6. Cada encantamento tem um botão para **pesquisar só ele** e outro para **adicionar à lista**. A lista pode ser
   pesquisada inteira de uma vez.
7. O TSM é a base. Trocar ou somar outra fonte (Auctionator, por exemplo) deve ser um arquivo novo, sem mexer no resto.

## Não-objetivos
- Sem scan próprio do leilão inteiro.
- Sem campo de quantidade (um item recebe um encantamento só).
- Não compra nada, não calcula lucro, não cobre outras profissões.
- Não depende de AtlasLoot nem de ForeverRecipes em tempo de execução.

## Restrições confirmadas
- **Dados do jogo funcionam sem a profissão** (testado em 2026-11-19): `C_TradeSkillUI.GetRecipeSchematic(7418, false)`
  devolveu "Encantamento Reduzido de Vigor - Braçadeiras" e o reagente `247786 ×1` num personagem sem Encantamento.
- O jogo **não lista** quais encantamentos existem para quem não tem a profissão, nem diz qual fórmula ensina cada um.
- O TSM (`TSM_API`) dá **um preço por item** (`GetCustomPriceValue`) e o **estoque de todos os chars**
  (`GetPlayerTotals` → bolsa + banco + correio do char atual e dos alts). Ele **não guarda os anúncios um a um**.
- Pesquisas no leilão via `C_AuctionHouse`, uma por vez, respeitando o limite de buscas do jogo.

## Abordagens consideradas
- **Dados de receita**
  - **Escolhida:** o addon traz só a lista `ID do encantamento → ID da fórmula` (≈225 entradas), gerada uma vez a partir
    das tabelas do cliente Forever. Nome, descrição e reagentes vêm sempre do jogo, na hora.
  - Descartada: guardar reagentes e nomes no addon (fica desatualizado e não sai no idioma do cliente).
  - Descartada: AtlasLoot (materiais desatualizados para o Forever, ex.: spell 7418).
- **Preços**
  - **Escolhida:** fontes plugáveis. TSM é a primeira. O detalhamento por anúncio vem de uma pesquisa pontual dos
    reagentes no leilão, feita só quando você clica em pesquisar.
  - Descartada: só o preço do TSM (não dá o formato `5x 50c | 2x 55c`).

## Como funciona

### Arquivos (pasta `DontBeFooled`)
- `DontBeFooled.toc` — `## OptionalDeps: TradeSkillMaster`, `## SavedVariables: DontBeFooledDB`.
- `Data/Enchants.lua` — só `[spellID] = { formula = itemID|false, slot = "BRACER"|… }`
  (`false` quando não há fórmula, ex.: encantamentos do treinador).
- `Core/Recipes.lua` — monta cada encantamento a partir do jogo: nome e reagentes por `GetRecipeSchematic`,
  descrição por `C_Spell.GetSpellDescription`. Espera o carregamento de itens e spells que o jogo ainda não tem em cache.
- `Core/Search.lua` — filtro por nome e descrição, sem diferenciar maiúsculas e acentos.
- `Sources/Sources.lua` — registro de fontes. Duas interfaces:
  - **Fonte de preço:** `IsAvailable()`, `GetUnitPrice(itemID)`.
  - **Fonte de estoque:** `IsAvailable()`, `GetOwned(itemID)`.
  O addon usa a primeira fonte disponível de cada tipo, na ordem de prioridade.
- `Sources/TSM.lua` — preço e estoque via `TSM_API`. Adicionar o Auctionator depois = criar `Sources/Auctionator.lua`
  e registrá-lo; nada mais muda.
- `Core/AuctionSearch.lua` — fila de pesquisas no leilão: um item por vez, guarda os anúncios
  (preço unitário + quantidade) e a hora da pesquisa.
- `Core/Cost.lua` — calcula quanto comprar (precisa − tem, mínimo 0) e percorre os anúncios do mais barato para cima
  até completar, gerando `5x 50c | 2x 55c | 3x 78c | Total 5s 94c`.
- `UI/MainWindow.lua`, `UI/ShoppingList.lua` — janelas.

### Tela principal (`/dbf` ou botão na janela do leilão)
- A lista é **separada por categoria** (o espaço do equipamento): Capa, Peito, Braçadeiras, Luvas, Botas, Escudo, Arma,
  Arma de duas mãos e outras que o Forever tiver. Arma e Arma de duas mãos aparecem em categorias separadas, mas na lista
  de compras contam como o mesmo espaço.
- Cada categoria tem um cabeçalho que abre e fecha (decisão minha). Com a busca ativa, só aparecem as categorias com
  resultados, já abertas. Dentro da categoria, ordem por nome.

### Telas (aprovadas em 2026-11-19)
Janela única de **~380 px de largura**, com duas abas: **Encantamentos** e **Minha lista (N)**.
Moedas com as cores do jogo. Um botão pequeno na janela da Casa de Leilões abre o addon.

**Aba Encantamentos**
```
Don't Be Fooled                                   x
[Encantamentos] Minha lista (2)
(lupa) vigor
v Braçadeiras (3)
   > Vigor reduzido          Fórmula 1s 20c   (lupa) (+)
   v Vigor                   Fórmula 4s 10c   (lupa) (✓)
        Couro leve   10 · tem 0                 5s 94c
        5x 50c | 2x 55c | 3x 78c
        Pó estranho  3 · tem 1                     90c
        2x 45c
        Total               há 2 min            6s 84c
   > Vigor superior          Fórmula 12s      (lupa) (+)
> Capa (1)
> Peito (2)
```
- Categorias **e** encantamentos têm seta para abrir e fechar (`>` fechado, `v` aberto).
- Dentro da categoria o nome é encurtado (sem "Encantamento de" e sem o espaço); nome completo e descrição no tooltip.
- Cada reagente ocupa **duas linhas**: nome · quantidade · quanto tem · total da linha; abaixo, menor e em cinza,
  o detalhamento por anúncio. A última linha é o **Total**, com há quanto tempo foi pesquisado.
- Ícones: lupa = pesquisar este encantamento; `+` = adicionar à lista, vira ✓ verde quando já está na lista.
- Passar o mouse em "tem N" mostra de onde vem (char: bolsa/banco/correio).
- Antes de pesquisar, os valores são a estimativa do TSM (unitário × quantidade a comprar), em cinza.
- Sem anúncios suficientes: mostra o que achou e `faltam N` em vermelho; o total fica "incompleto".
- Reagente que você já tem o suficiente: "já tem" em verde, fora do total.
- Com o leilão fechado, a lupa não pesquisa e o tooltip diz "abra a Casa de Leilões".

**Aba Minha lista**
```
Don't Be Fooled                                   x
Encantamentos [Minha lista (3)]
[(lupa) Pesquisar lista]  há 4 min         [Limpar]
v Encantamentos (3)
   Braçadeiras  Vigor        Fórmula 4s 10c   x
   Capa         Defesa       Fórmula 2s       x
   Arma 2M      Impacto      Fórmula 22s      x
v Reagentes (4)
   Couro leve   10 · tem 0                 5s 94c
   5x 50c | 2x 55c | 3x 78c
   Essência mística menor  4 · tem 4       já tem
   Fragmento brilhante grande  2 · tem 0  48s 10c
   1x 48s 10c | faltam 1
Total   incompleto                         56s 34c
Fórmulas não entram no total · 28s 10c se for comprar
```
- Reagentes aparecem **somados** (cada um uma vez), sem separar por encantamento.
- Espaços vazios não aparecem. A soma das fórmulas é só referência, abaixo do total.

### Lista
- Guardada na conta (`DontBeFooledDB`), sobrevive a `/reload` e troca de personagem.
- A lista é de **um char por vez**: no máximo **um encantamento por tipo de espaço** (capa, peito, braçadeiras, luvas,
  botas, escudo, arma). Arma de uma mão e arma de duas mãos contam como o mesmo espaço (arma).
  Adicionar um encantamento num espaço já ocupado **substitui** o anterior e avisa qual saiu. Remover pelo botão na linha.
- Por isso a lista de dados também guarda o **espaço** de cada encantamento (o jogo não informa isso sem a profissão).
- Só entram encantamentos aplicados em equipamento. Itens fabricados pelo Encantamento (óleos, bastões, varinhas) ficam de fora.
- **Pesquisar lista:** soma os reagentes de todos os encantamentos, desconta o estoque **uma vez só** no total,
  pesquisa cada reagente uma vez e mostra o detalhamento por reagente e o total geral.

## Decisões minhas, para você conferir
- Nome da pasta `DontBeFooled`, comando `/dbf`.
- Preço padrão do TSM: `DBMinBuyout`, com `DBMarket` quando não houver. Dá para trocar a expressão nas opções.
- Itens que você já pôs à venda no leilão **não** contam como "tem".
- A lista ID do encantamento → fórmula + espaço é gerada **fora do jogo, uma vez**, lendo o arquivo de dados do
  ForeverRecipes instalado (exportado das tabelas do cliente, licença GPL). O ForeverRecipes **não é dependência**:
  o Don't Be Fooled nunca o carrega e funciona com ele desinstalado. Se o Forever mudar encantamentos, gera-se de novo.
- Licença GPL-3.0, por causa dessa origem dos IDs.

## Deixado para quem construir
Medidas exatas, fonte e textura da janela, e os textos da interface em português e inglês
(acompanham o idioma do cliente).
