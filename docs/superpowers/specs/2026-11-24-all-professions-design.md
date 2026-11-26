# Don't Be Fooled — todas as profissões (design)

Data: 2026-11-24 · Cliente: WoW Forever (Interface 16001) · Base: versão 1.0.1 (só Encantamento)
Design anterior, ainda válido onde este não muda nada: `2026-11-19-enchant-pricer-design.md`.

## Intenção
O objetivo continua sendo **ver o preço** — reagente por reagente, anúncio por anúncio, sem ter a profissão — agora
para todas as profissões, não só Encantamento. Nas profissões cujo resultado é um item que vai ao leilão (espada,
poção, bolsa), a pessoa pode escolher entre **comprar os materiais** ou **comprar o item pronto**, e o addon mostra o
preço do caminho que ela escolher.

## Objetivos
1. **Uma aba por profissão**, escolhida num menu (opção A aprovada): botão `[Alquimia ▾]` abre a lista das
   profissões; ao lado, a aba **Minha lista (N)**. O addon lembra a última profissão aberta.
   Profissões: Encantamento, Alquimia, Ferraria, Couraria, Alfaiataria, Engenharia, Culinária, Primeiros Socorros,
   Venenos, Fundição (Mineração).
2. **Encantamento continua como hoje** (categorias por espaço do equipamento, sem quantidade, fórmula à parte,
   na lista no máximo um por espaço, sempre materiais).
3. **Cada aba mostra as colunas e campos pertinentes à profissão.** Nas profissões que fabricam item: campo de
   quantidade, preço do item pronto e a escolha Materiais | Pronto.
4. **Chave Materiais | Pronto | Ambos** (opção 4 aprovada), ao lado da busca em cada aba de profissão que fabrica item.
   Troca o que a aba inteira mostra: só os reagentes, só os anúncios do item pronto, ou as duas partes.
5. **Minha lista: uma lista, separada por profissão** (aprovada). Cada profissão é um bloco que abre e fecha, com o
   próprio total e a própria lupa de pesquisa; no fim, o **total geral** e o botão **Pesquisar tudo**.
6. **Janela redimensionável**, com a marca de arrastar no canto inferior direito (◢, como as janelas do jogo).
   Tamanho e posição ficam salvos.
7. **Engrenagem** no lugar do "Search in English", abrindo um painel de configurações.

## Não-objetivos
- Não calcula lucro nem preço de venda; não sugere o que fabricar para ganhar dinheiro.
- Sem scan próprio do leilão inteiro (igual a antes).
- Não compra sozinho: a compra continua sendo o clique do jogador na tela de compra do leilão.
- Profissões de coleta sem receitas (Herborismo, Esfolamento, Pesca) não ganham aba.

## Anti-objetivos (falhou mesmo que funcione)
- Quebrar ou piorar o que o Encantamento faz hoje (busca, pesquisa, lista, compra).
- Um total geral errado: estoque descontado duas vezes, ou item pronto e reagentes do mesmo item somados juntos.
- Ícones que a pessoa precisa decifrar para saber em que profissão está (motivo da recusa da opção B).

## Restrições
- Mesmas do design anterior: nome, descrição e reagentes vêm do jogo na hora, no idioma do cliente
  (`C_TradeSkillUI.GetRecipeSchematic(spellID, false)` funciona sem a profissão — testado em Encantamento em
  2026-11-19; **testar uma receita de cada profissão** antes de construir em cima).
- Os dados vêm do ForeverRecipes instalado (`Data/Recipes.lua`, GPL-3.0), lido **fora do jogo** por um gerador; o
  ForeverRecipes não é dependência. Linha da tabela: `[spellID]={skillLine,{níveis},{reagentes},saída,receita,categoria}`
  — `saída` é `{itemID, quantidade}` ou `false` (encantamento), `receita` é o item que ensina ou `false` (treinador),
  `categoria` é um número sem nome no arquivo.
- Contagem atual (build 1.60.1): Couraria 512, Ferraria 441, Alfaiataria 417, Engenharia 247, Encantamento 225,
  Alquimia 181, Culinária 126, Primeiros Socorros 31, Venenos 21, Fundição 17. Cerca de 2.200 receitas: a lista
  precisa ser virtualizada (só as linhas visíveis existem como frames), e os dados do jogo carregados sob demanda.
- Limite de pesquisas do leilão: uma por vez (fila atual de `Core/AuctionSearch.lua`).

## Abordagens consideradas
- **A — molde de profissão único (escolhida).** O que hoje é específico de encantamento vira genérico (receitas,
  busca, aba, linhas, bloco da lista, pesquisa). Cada profissão declara só o que difere: Encantamento = "um por
  espaço, sem quantidade, só materiais, categoria por espaço"; as que fabricam item = "quantidade, item pronto,
  Materiais|Pronto". Correção vale para todas; profissão nova é um arquivo de dados. Risco: mexe no código do
  encantamento — os testes existentes seguram o comportamento.
- B — manter Encantamento intocado e escrever um segundo tipo de aba/lista para as outras 9. Descartada: duplica
  busca, linhas, pesquisa e totais; toda correção em dois lugares.
- C — um módulo por profissão. Descartada: 10 cópias quase iguais.

Layouts considerados para a troca de profissão: A menu (escolhido), B ícones na lateral (recusado: símbolos confusos),
C abas que quebram linha.
Layouts para o preço pronto: 1 caixa + linha cinza, 2 duas colunas, 3 selo "fazer/comprar −%", 4 chave
Materiais|Pronto|Ambos (escolhido).
Lista: uma só com reagentes somados, ou **uma por profissão** (escolhida).

## Como funciona

### Telas
**Aba de profissão (ex.: Alquimia)**
```
● Don't Be Fooled                          ⚙  X
[Alquimia ▾]  Minha lista (3)
🔍 Buscar...                (Materiais|Pronto|Ambos)
▼ Poções de cura (6)
   ▼ Poção de Cura Maior          Qtd [10]  🔍 ＋
       Sangrerrei 10 · tem 2                  5s
       8x 50c
       Frasco de vidro 10 · tem 0          2s 40c
       Total materiais                     7s 40c
       Receita 1s 20c                     (à parte)
   ▶ Poção de Cura                 Qtd [ 1]  🔍 ＋
▶ Elixires (24)
                                                ◢
```
- **Materiais:** reagentes como hoje (estoque descontado, anúncios, total).
- **Pronto:** no lugar dos reagentes, os anúncios do item pronto para a quantidade digitada, e o total.
- **Ambos:** as duas partes, uma abaixo da outra, cada uma com seu total.
- **Quantidade = itens que a pessoa quer.** Se a receita rende mais de um por vez, o addon calcula quantas vezes
  fabricar (arredonda para cima) e multiplica os reagentes. Rendimento fracionário (ex.: 1.5) usa a média do arquivo.
- **Item pronto ignora o que a pessoa já tem** (decisão do usuário): pediu 10 prontos, calcula 10 prontos.
  Os **reagentes** continuam descontando o estoque, como hoje.
- A receita (plano, padrão, fórmula) aparece à parte e nunca entra no total, como a fórmula hoje.
- **Itens que não vão ao leilão** (vinculados ao pegar): a receita não oferece "Pronto"; mostra só materiais, mesmo
  com a chave em "Pronto" ou "Ambos". O gerador marca esses itens, ou o addon lê o vínculo do jogo quando o item
  carrega. *Decisão minha.*
- Lupa = pesquisar esta receita (o que a chave mostra: reagentes, item pronto, ou os dois). `+` = adicionar à lista.
- Encantamento não tem a chave nem a quantidade; a aba é a de hoje.

**Minha lista**
```
[Alquimia ▾]  Minha lista (4)
[🔍 Pesquisar tudo]   há 4 min                 [Limpar]
▶ Encantamento (1)                              6s 84c
▼ Alquimia (2)          (Materiais|Pronto)  🔍  7s 40c
   Poção de Cura Maior   [10]  (Materiais|Pronto)   x
      Sangrerrei 10 · tem 2                       5s
      8x 50c
   Elixir de Força       [ 2]  (Materiais|Pronto)   x
      2x 1s                                        2s
▶ Alfaiataria (1)                               2s 10c
Total geral                                    16s 34c
Receitas não entram no total · 3s 20c se for comprar
```
- Cada receita tem sua escolha **Materiais | Pronto** (aqui não existe "Ambos": a escolha decide o que entra no total).
- A chave no **cabeçalho do bloco** muda todas as receitas daquela profissão de uma vez e vira o padrão das próximas
  adicionadas. Padrão inicial: Materiais.
- Dentro do bloco, os reagentes das receitas em "Materiais" aparecem **somados** (cada reagente uma vez); as receitas
  em "Pronto" aparecem com os anúncios do item.
- **Estoque sem desconto duplo:** o que a pessoa tem é consumido pelos blocos de cima para baixo (ordem do menu de
  profissões); um reagente já usado pela Alquimia não é descontado de novo na Alfaiataria. O tooltip de "tem N"
  diz quanto foi usado por um bloco anterior.
- **Anúncios sem uso duplo:** os anúncios pesquisados também são consumidos pelos blocos de cima para baixo, como o
  estoque. Se Alquimia e Alfaiataria precisam do mesmo item, o segundo bloco paga os anúncios que sobraram, não os
  mesmos mais baratos. Assim a soma dos blocos é sempre igual ao total geral. *Decisão minha.*
- **Mesmo item como pronto num bloco e reagente em outro** (ex.: Barra de ferro pronta na Fundição e como reagente
  na Engenharia): são linhas separadas, cada uma no seu bloco. A linha "pronto" ignora o estoque; a de reagente
  desconta. Os anúncios seguem a regra acima. *Decisão minha.*
- **Adicionar com `+`:** a receita entra com a quantidade digitada na aba e no modo padrão do bloco (Materiais ou
  Pronto; a posição "Ambos" da aba não se aplica à lista). Se a receita já está na lista, a quantidade é trocada pela
  nova. *Decisão minha.*
- O bloco Encantamento mantém a regra de um por espaço (substitui e avisa).
- **Compra no leilão** segue a lista, como hoje: abre a tela de compra com a quantidade. É **uma fila só** para a lista
  toda, um passo por item, com a quantidade somada de todos os blocos. Receita em "Pronto" põe o próprio item na fila,
  com a quantidade pedida. *Decisão minha.*
- A lista é salva na conta. A lista antiga (só encantamentos) vira o bloco Encantamento na primeira vez que a nova
  versão carregar.

### Painel da engrenagem
1. Search in English (o que existe hoje).
2. Buscar: só na profissão aberta / em todas as profissões. Em "todas", com texto na busca, os resultados aparecem
   agrupados por profissão e depois por categoria.
3. Fonte de preço preferida: TSM, Auctionator ou o registro do próprio addon; as outras ficam como reserva, na
   ordem atual.
4. Contar o estoque dos outros personagens da conta (ligado por padrão).
5. Mostrar o botão do minimapa (o que hoje é `/dbf minimap`).
6. Restaurar tamanho e posição da janela (botão).

### Janela
- Redimensionável pela marca ◢ no canto inferior direito; tamanho mínimo que caiba o cabeçalho e a chave
  (~380 × 300); sem máximo além da tela. Largura maior = nomes menos cortados; o conteúdo reflui.
- Tamanho, posição e última profissão aberta ficam em `DontBeFooledDB`.

### Dados (gerador)
- `tools/gen-enchants.js` vira um gerador de todas as profissões, com um arquivo por profissão
  (`Data/<Profissão>.lua`) contendo por receita: spellID, item da receita (ou `false`), item produzido e rendimento
  (ou nada, para encantamento), nome em inglês, e o que for preciso para a categoria. Encantamento mantém o tipo de
  espaço (`t`).
- Itens que o Encantamento fabrica (bastões, óleos, varinhas) entram na aba Encantamento como uma categoria própria e
  se comportam como as outras profissões (quantidade, pronto). *Decisão minha.*
- Só entram receitas com reagentes conhecidos; as de skill line 182/356/393 (3 cada) ficam de fora.

### Código (abordagem A)
- `Core/Recipes.lua` passa a montar qualquer receita: reagentes e nome por `GetRecipeSchematic`; item produzido e
  rendimento dos dados.
- Uma definição por profissão diz: tem quantidade? tem item pronto? regra de lista (um por espaço ou livre)?
  como agrupar em categorias?
- `UI/EnchantsTab.lua` vira a aba genérica de profissão; `UI/ListTab.lua` ganha os blocos por profissão.
- `Core/Pricing.lua` ganha o preço do item pronto (anúncios sem descontar estoque) e o consumo de estoque em ordem
  entre blocos. `Core/List.lua` guarda `{profissão → {receita → {qty, modo}}}`.
- Os textos novos entram em inglês e nos 10 idiomas, como hoje.

## Decisões minhas, para você conferir
- Quantidade = itens desejados; vezes de fabricar calculadas pelo rendimento.
- Estoque consumido de cima para baixo entre os blocos da lista, na ordem do menu.
- Padrão inicial dos blocos da lista: Materiais.
- Itens fabricados pelo Encantamento entram na aba Encantamento como categoria própria.
- Busca em "todas as profissões" agrupa por profissão.
- Menu de profissões em ordem fixa (Encantamento primeiro, por ser a original), não alfabética.
- Anúncios consumidos de cima para baixo entre os blocos, como o estoque; uma fila de compra só para a lista toda.
- Mesmo item pronto num bloco e reagente em outro = linhas separadas.
- `+` leva a quantidade da aba e o modo padrão do bloco; receita repetida troca a quantidade.
- Itens vinculados ao pegar não oferecem "Pronto".

## Deixado para quem construir
- **Categorias de cada profissão:** precisam vir do jogo, no idioma do cliente. Testar primeiro se o cliente dá o nome
  da categoria da receita sem a profissão (a partir do número do ForeverRecipes); se não der, agrupar pelo tipo e
  subtipo do item produzido (`GetItemInfoInstant` + nomes localizados de classe/subclasse).
- Virtualização da lista longa, medidas, texturas e o desenho exato da chave de três posições.
- Como a pesquisa de "Pesquisar tudo" ordena e deduplica os itens (reagentes e itens prontos) na fila.
