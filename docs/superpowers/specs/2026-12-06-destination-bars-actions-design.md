# 1.4.0 — Vender e postar direto das barras (design curto)

Status: aprovado em 2026-12-06. Complementa `2026-12-06-destination-bars-design.md` e substitui o não-objetivo
"não vende, não posta: só mostra" para as barras do vendedor e do leilão.

## O que é e por quê

Com as barras no jogo, o jogador quer agir na própria janela em vez de procurar o item na bolsa: vender ao vendedor e
postar no leilão a partir do ícone. O preço do leilão deve ser o menor que está no leilão na hora.

## Decidido com o jogador

- **Clique direito num ícone faz o mesmo que clique direito no item da bolsa.**
  - Barra do vendedor: vende o item.
  - Barra do leilão: o item vai para a aba "Vender" do leilão do jogo, que já preenche o menor preço atual (confirmado
    no jogo: o Sal Rochafunda abriu com 2s 98c, o menor anúncio). O jogador confere e clica em "Criar Leilão".
- **Shift + clique direito** continua ignorando / tirando da lista de ignorados.
- O botão **"Ignorados" vira "Voltar"** enquanto a tela de ignorados está aberta.

## Abordagens consideradas

- **A. O addon busca o menor preço ao abrir a barra e posta num clique.** Um clique por item, mas o preço tem segundos
  ou minutos de idade, e o addon teria que fazer busca, depósito e confirmação (o WoW Forever exige o anúncio dentro do
  clique e uma confirmação extra). Trabalhoso e arriscado.
- **B. Dois cliques: o primeiro busca, o segundo posta.** Preço do momento, mas espera e dois cliques por item.
- **C. (escolhida) Entregar o item à aba "Vender" do jogo.** O jogo escolhe o menor preço, cuida do depósito, da
  duração e da confirmação. Custa o clique em "Criar Leilão". O jogador escolheu C depois de ver no jogo que a aba já
  preenche o menor preço.

## Como (chamadas minhas, para o jogador conferir)

- O ícone vira um **botão protegido do jogo** (template seguro, ação "usar item" na bolsa/espaço do item). Assim o
  clique é igual ao da bolsa e o addon não toca na aba "Vender" do leilão — mexer nela por código poderia sujar
  ("taint") o "Criar Leilão" e o jogo bloquearia com "Interface action failed because of an AddOn".
- Item em várias pilhas: o ícone usa a primeira pilha; cada clique leva uma pilha e a barra se atualiza (evento das
  bolsas).
- **Botão esquerdo não faz nada** (evitar venda por engano).
- **Barra de desencantar continua só para ver.**
- **Tela de ignorados:** clique direito sem Shift não faz nada nos itens ignorados.
- **Rodapé:** nas barras do vendedor e do leilão, explica os dois cliques ("Clique direito: vender · Shift + clique
  direito: ignorar" / "... pôr à venda ..."); na de desencantar e na tela de ignorados, fica como está.
- **Combate:** o jogo não deixa mexer em botões protegidos em combate. Em combate a barra não se redesenha; ela se
  atualiza ao sair do combate.
- Textos novos nos 10 idiomas; changelog da 1.4.0 e o design original atualizados.

**Corrigido na revisão (2026-12-06):** no leilão, o clique direito da bolsa não "usa" o item — o código do jogo
(ContainerFrame.lua) chama `AuctionHouseFrame:SetPostItem`. Um `/use` pela barra do leilão usaria o item de verdade
(beberia uma poção). Então a barra do leilão chama `SetPostItem` como a bolsa; só a do vendedor usa o botão protegido,
com `/use [nocombat] bolsa espaço` para nunca usar nada em combate.

## Fora desta versão

- Botão "vender tudo" no vendedor.
- Desencantar direto pela barra.
- Postar com preço calculado pelo addon (abordagens A/B).

## Deixado para quem constrói

- O atributo exato do botão seguro (`type="item"` com `item="bag slot"` ou equivalente) e como esconder/mostrar sem
  erro de combate.
- Confirmar no jogo que o clique do botão seguro abre a aba "Vender" como o da bolsa; se não abrir, voltar ao jogador
  antes de tentar outro caminho.
