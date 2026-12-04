# 1.3.0 — Leilão ou vendedor? (design)

Status: aprovado em 2026-12-04.

## O que é e por quê

Um aviso no tooltip do item quando mandar o item à casa de leilões **não vale a pena** comparado a vender ao
vendedor. Outros addons mostram "Melhor vender ao vendedor: 5s contra 4s 75c no leilão (após a taxa de 5%)", mas só
comparam o preço com a taxa: um item que rende +18% no papel e vende 14% das vezes (Turbante do Anoitecer da Águia:
vendedor 76s 61c, leilão 94s 93c, taxa de vendas 0,144) passa calado, embora os depósitos perdidos até ele vender
comam o lucro. O jogador quer saber se terá um **lucro mínimo percentual** sobre o vendedor, contando a chance de
não vender. Item que vende muito pode valer a pena mesmo com lucro baixo.

## Objetivos

- Avisar quando o ganho esperado no leilão < vendedor × (1 + X%).
- O ganho esperado conta a taxa de 5%, o depósito da duração indicada e os depósitos perdidos até vender.
- Funcionar fora do leilão (bolsas, banco, links), sem precisar abrir a casa de leilões.

## Não-objetivos

- Não mostra nada quando o leilão compensa (o aviso só aparece quando não compensa).
- Leilão neutro (Gadgetzan, Booty Bay, Everlook): fora; taxas não confirmadas.
- Não posta nem interfere na postagem; não aprende o depósito real.

## Anti-objetivos

- Não enganar: sem dado de venda, não inventar chance de venda.

## A conta

Tudo **por unidade**, em cobre.

- `V` = preço de venda ao vendedor (`sellPrice` do item).
- `P` = preço no leilão, de `ns.Sources.UnitPrice` (TSM → Auctionator → histórico do DBF; respeita a fórmula de preço
  configurada).
- **Duração**, pela média de vendidos por dia da região (TSM `DBRegionSoldPerDay`), decisão do usuário:
  `>= 2` → 2 h; `>= 1 e < 2` → 8 h; `< 1` → 24 h.
- **Depósito** `D = max(MIN_DEPOSIT, floor(V × taxa))`, taxa = 5% (2 h), 20% (8 h), 60% (24 h).
- **Chance de venda** `s` = TSM `DBRegionSaleRate` (0 a 1).
- **Ganho esperado** `E = P × 0,95 − D × (1 − s) / s`. Com `s <= 0`, o item conta como "não vende" (aviso sempre).
- **Aviso** quando `E < V × (1 + X/100)`.

Sem TSM (sem taxa de vendas ou vendidos por dia): `E = P × 0,95`, sem duração; o aviso diz que a chance de venda é
desconhecida.

Constantes (`MIN_DEPOSIT`, taxas, corte de 5%) num lugar só, fáceis de mudar. **A confirmar no jogo antes do
lançamento**: postar um item barato e conferir o depósito (as taxas 5/20/60 são a regra do Classic 1.12; a Blizzard
anunciou mínimo de 1 cobre no lugar de 1 prata a partir de 17/11/2026, sem confirmação de que entrou).

## O que aparece

**Mudança de 2026-12-04 (segundo teste no jogo):**
- O anúncio de 2 h só é recomendado das 11:00 às 12:59 e das 17:00 às 22:59, hora do servidor (`GetGameTime`). Fora
  disso as vendas são poucas e um item com 2 ou mais vendas por dia vai para 8 h.
- O texto ficou em duas linhas, porque "(+71%, vende 45%)" confundia. A primeira começa com "Don't Be Fooled, " (nome em
  azul, como no chat) e o veredito em minúscula:
  - Leilão: "Melhor vender no leilão, anúncio de 2 h" / "Rende ~2g 66s 14c, 71% a mais que o vendedor (1g 55s 69c)"
  - Vendedor: "Melhor vender ao vendedor: 5s" / "No leilão: ~4s 93c, 1% a menos; anúncios de 2 h vendem em 70% das vezes"
  - Leilão acima do vendedor mas abaixo do mínimo: "… 6% a mais, abaixo do seu mínimo de 10%; …"

**Mudança de 2026-12-04 (depois do primeiro teste no jogo):** o usuário pediu que o tooltip diga **sempre** onde vender.
A linha aparece nos dois casos: laranja quando o vendedor ganha, verde quando o leilão ganha, e as duas mostram a
margem do leilão sobre o vendedor ("+71%", "-12%"). Os exemplos abaixo e o não-objetivo "não mostra nada quando o
leilão compensa" ficam substituídos por isto.

- Leilão: "Melhor vender no leilão, anúncio de 2 h: ~2g 66s contra 1g 55s 69c no vendedor (+71%, vende 45%)"

O TSM devolve valores de preço arredondados para inteiro: a taxa e as vendas por dia são lidas como `<fonte> * 1000` e
divididas por 1000, como o próprio tooltip do TSM faz (TradeSkillMaster/LibTSMApp/Source/Tooltip/Internal/AuctionDB.lua).

Uma linha (ou duas) no fim do tooltip, em cor de alerta, por exemplo:

- Com TSM: "Melhor vender ao vendedor: 76s 61c contra ~67s no leilão (2 h, vende 14%)"
- Sem TSM: "Melhor vender ao vendedor: 5s contra ~4s 75c no leilão (chance de venda desconhecida)"

Sem aviso em: item vinculado, item sem preço de vendedor, item sem preço no leilão.

## Configurações

- Liga/desliga (padrão: ligado).
- X, lucro mínimo em % (padrão: 10).

## Decidido pelo construtor (pode mudar sem voltar ao usuário)

- Cálculo num módulo puro (`Core/VendorCheck.lua`) com testes em `tests/`.
- Gancho no tooltip: `TooltipDataProcessor` quando existir, senão `OnTooltipSetItem`; detectar vinculado pelo
  próprio tooltip/dados do item.
- Como ler `DBRegionSaleRate` / `DBRegionSoldPerDay` do TSM (a API devolve valores numéricos; conferir escala).
- Textos nos 10 idiomas.

## Abordagens consideradas

- **Depósito**: (A) fórmula a partir do preço do vendedor — escolhida, funciona em qualquer lugar; (B) aprender o
  depósito real ao postar — mais exato, mais trabalho e conflita com TSM/Auctionator; (C) perguntar ao jogo — só
  funciona com o item no espaço de venda, descartada.
- **Duração**: estimar a chance por duração a partir dos compradores por dia (proposta) ou esticar a taxa de vendas
  (descartada por ser chute); o usuário escolheu uma regra fixa por vendidos por dia.
- **Sem TSM**: só a porcentagem, avisando que a chance de venda é desconhecida (escolha do usuário).
