# 1.4.0 — Barras de destino: vendedor, leilão ou desencantar (design)

Status: aprovado em 2026-12-06.

## O que é e por quê

A 1.3.0 diz, no tooltip, se um item rende mais no leilão ou no vendedor. Para decidir o que fazer com as bolsas
inteiras, o jogador precisa passar o mouse item por item. A 1.4.0 mostra, numa janela do próprio addon, **os itens da
bolsa separados pelo melhor destino**, como a barra "Itens fixados" do EllesmereUIBags: um filtro para olhar e decidir.
E acrescenta um terceiro destino, **desencantar**, quando alguém da conta pode desencantar o item.

## Objetivos

- Três barras de ícones dos itens das bolsas do personagem atual:
  1. **Vender ao vendedor** — aparece quando a janela do vendedor abre.
  2. **Vender no leilão** — aparece quando a casa de leilões abre.
  3. **Desencantar** — aparece quando a janela da profissão Encantamento abre.
- Cada item aparece **só na barra do seu melhor destino**.
- Uma **lista de ignorados**: itens que nunca entram nas barras.

## Não-objetivos

- Não vende, não posta, não desencanta: só mostra. Clique normal no ícone não faz nada (nada de vender por engano).
  **Mudou em 2026-12-06:** clique direito vende / põe à venda nas barras do vendedor e do leilão — ver
  `2026-12-06-destination-bars-actions-design.md`.
- Não desenha nada dentro das janelas de outros addons de bolsa (EllesmereUIBags, Bagnon...).
- Não muda o veredito do tooltip da 1.3.0: a lista de ignorados só afeta as barras.
- Banco e outros personagens: só as bolsas do personagem atual entram nas barras.

## Anti-objetivos

- Não sugerir desencantar quando ninguém da conta pode desencantar o item.
- Não inventar valor: sem preço, o item fica fora.

## Quem pode desencantar

Um item pode ser desencantado por um personagem quando é arma ou armadura de qualidade incomum (verde) ou melhor e o
personagem tem Encantamento no nível que o item pede.

- **Item não vinculado** (inclui vincula-ao-equipar ainda não vinculado): conta o personagem atual ou um alt da conta
  **no mesmo reino e na mesma facção** (dá para mandar pelo correio).
- **Item vinculado** (alma, ao pegar, de missão): só o personagem atual conta.
- **Ninguém pode:** desencantar não entra na disputa; o item vai para o melhor entre vendedor e leilão (o veredito
  da 1.3.0).
- O addon passa a **guardar o nível de Encantamento** de cada personagem (ao entrar no jogo e quando a perícia sobe),
  junto do que já guarda em `db.known[reino][nome]`. Um alt só conta depois de entrar no jogo ao menos uma vez com a
  1.4.0.
- A configuração existente "contar alts" (`countAlts`) também vale aqui: desligada, só o personagem atual conta.

Nível de Encantamento exigido pelo nível do item (regra do Classic; **a confirmar no jogo**, constantes num lugar só):
item até 20 → 1; 21–25 → 25; 26–30 → 50; 31–35 → 75; 36–40 → 100; 41–45 → 125; 46–50 → 150; 51–55 → 175;
56–60 → 200; 61–65 → 225; acima de 65 → 250 (épicos e raros podem diferir; conferir).

Consequências (chamadas do construtor, a conferir pelo usuário):
- Num personagem sem Encantamento, um item cujo melhor destino é desencantar (por um alt) **não aparece** nas barras do
  vendedor nem do leilão: ele é para ser mandado ao alt. Segue a regra "só no melhor destino".
- A barra de desencantar de um encantador mostra também itens que só **outro** encantador da conta (com nível maior)
  pode desencantar.

## A conta

Tudo por unidade, em cobre. `V`, `E` (ganho esperado no leilão) e o lucro mínimo `X` vêm da 1.3.0
(`Core/VendorCheck.lua`).

- **Valor de desencantar** `Dz` = valor das fontes de desencantamento × 0,95 (os materiais ainda vão ser vendidos no
  leilão; desconta a taxa de 5%). Sem depósito nem chance de venda: as fontes não dão isso por material.
- **Fontes de desencantamento**, no mesmo padrão das fontes de preço (`ns.Sources.Register`), por prioridade:
  1. TSM: `Destroy` (`TSM_API.GetCustomPriceValue("Destroy", "i:<id>")`).
  2. Auctionator: `Auctionator.API.v1.GetDisenchantPriceByItemID(ADDON, itemID)` (existe no AuctionatorForever;
     confere se a função existe antes de chamar).
- **Escolha do destino** de um item (com quantidade, conta por unidade; a pilha toda vai para a mesma barra):
  - Candidatos: vendedor (se `V > 0`), leilão (se não vinculado e tem preço no leilão), desencantar (se alguém pode e
    `Dz > 0`).
  - Leilão e desencantar só vencem o vendedor se renderem pelo menos `V × (1 + X/100)` (como na 1.3.0).
  - Entre leilão e desencantar, vence o maior valor (`E` contra `Dz`).
  - Sem candidato que passe, o item fica no vendedor se `V > 0`; senão, fora das barras.
- **Fora das barras:** item sem nenhum preço; item de missão; item vinculado sem preço de vendedor que o personagem
  não pode desencantar; item da lista de ignorados.

## A janela

- Uma janela do addon, **colada ao lado da janela que abriu a barra** (vendedor, leilão ou Encantamento). Dá para
  arrastar; a posição fica salva para cada uma das três barras. Some quando aquela janela fecha.
  (Escolha do construtor, recomendada ao usuário e não contestada: funciona com qualquer addon de bolsa.)
- Título da barra ("Vender ao vendedor", "Vender no leilão", "Desencantar") e o número de itens.
- Ícones em grade, com a quantidade no canto, ordem: maior valor total primeiro.
- Passar o mouse num ícone mostra o tooltip normal do item (que já traz o veredito do Don't Be Fooled).
- Atualiza quando as bolsas mudam (com um pequeno atraso para juntar vários eventos seguidos).
- Barra vazia: uma linha "Nenhum item para <destino>".
- **Rodapé fixo:** "Shift + clique direito num item para ignorá-lo". A dica fica **só na janela**, não no tooltip
  (decisão do usuário).

## Lista de ignorados

- **Shift + clique direito** num ícone: o item entra na lista e some de todas as barras na hora.
- Botão **"Ignorados"** na janela: liga um modo que mostra, na barra aberta, os itens ignorados em cinza (no destino
  que teriam). Shift + clique direito de novo tira o item da lista. Com o modo ligado, o rodapé diz "Shift + clique
  direito num item para deixar de ignorá-lo".
- Por **ID do item**, para a **conta inteira** (`db.ignored[itemID] = true`).

## Configurações

- Liga/desliga as barras (padrão: ligado), independente do liga/desliga do tooltip da 1.3.0.
- O lucro mínimo existente vale para as barras.

## Abordagens consideradas

- **Onde fica a janela:** (1) ao lado da janela que abriu a barra — escolhida: sempre existe quando a barra aparece e
  não depende do addon de bolsa; (2) colada na bolsa — exige reconhecer a janela de cada addon de bolsa e quebra com
  atualizações deles; (3) solta, posicionada uma vez — simples, mas aparece num canto qualquer na primeira vez.
- **Dentro do EllesmereUIBags:** descartado; ele não tem API para outro addon criar seções, só mexendo no código dele.
- **Valor de desencantar:** TSM `Destroy` com Auctionator de reserva — escolhido; tabelas próprias de desencantamento
  descartadas (trabalho grande e duplicado). Valor líquido da taxa de 5% (proposto, aceito).
- **Item em várias barras com selo** contra **só no melhor destino**: o usuário escolheu só no melhor destino.

## Decidido pelo construtor (pode mudar sem voltar ao usuário)

- A escolha do destino num módulo puro (sem API do WoW) com testes em `tests/`, ao lado de `VendorCheck`.
- Como ler o nível de Encantamento no cliente do Forever (`GetProfessions`/`GetProfessionInfo` ou
  `GetSkillLineInfo`; conferir qual existe) e qual evento indica que a janela aberta é a de Encantamento.
- Qual evento/janela representa vendedor e leilão, e a que quadro ancorar (`MerchantFrame`, quadro da casa de leilões,
  quadro da profissão), com reserva para o centro da tela se o quadro não existir.
- Tamanho dos ícones, número de colunas, limites da janela.
- Textos nos 10 idiomas.

## A confirmar no jogo antes do lançamento

- A tabela de nível de Encantamento por nível do item.
- Que `Destroy` do TSM devolve valor para itens do Forever (e em que escala).
- Que a janela de Encantamento abre pelo mesmo evento das outras profissões no cliente do Forever.
