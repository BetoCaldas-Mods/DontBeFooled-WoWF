# 1.2.0 — Encomendas (rascunho de design)

Status: aprovado; implementado no branch feat/encomendas.
Mockups: canvas "Don't Be Fooled 1.2.0 — Layout de Encomendas" (https://claude.ai/artifact/DUMQwhkT8z5HgMbBkPzagi).

## O que é

Uma categoria nova, separada das profissões, para a reputação comercial do WoW Forever:

- **Escrituras do Artífice**: 152 escrituras (Journeyman 75 rep, Expert 125, Artisan 200). Cada uma é um item que se
  compra na AH e inicia uma missão diária, entregue em alguma zona, que pede um item fabricado.
- **Caixotes Extraviados**: dão Favor Mercantil. São enchidos com UMA de várias opções listadas no próprio item.
  A partir de Amigável, um caixote vazio + Recibo de Entrega Forjado (15 Favor) dá +50 de rep.
- Azeroth Commerce Authority (Aliança) e Durotar Supply & Logistics (Horda) funcionam igual: o addon mostra a facção
  do personagem.

Fontes: guias do Wowhead (Craftsman's Writs; Azeroth Commerce Authority; Durotar Supply and Logistics), lidos em
2026-11-26. Dados gerados de AllTheThings (escrituras) e Waylaid Value (caixotes), ambos MIT (`tools/data/sources`);
a coleta direta no Wowhead foi abandonada porque ele bloqueia acesso automático.

## Decidido

### Geral
- **Nome**: "Encomendas".
- **Menu**: o menu de profissões que já existe ganha um separador e o grupo "ENCOMENDAS · <facção>", com "Escrituras do
  Artífice" e "Caixotes Extraviados" (mockup A1). O cabeçalho fica assim mesmo, mesmo quebrando linha.
- **Páginas**: tabelas largas (opção C), não a lista estreita expansível.
- **Busca** (escrituras e caixotes): pelo nome da escritura/caixote ou do item, na língua do jogo, ou em inglês se essa
  opção estiver marcada nas configurações (a mesma opção que já existe para as profissões).
- **Largura da janela**: enquanto o usuário não redimensionou a janela à mão, ela ajusta a largura para mostrar os
  textos completos. Depois de um ajuste manual, o tamanho fica, e textos que não couberem são cortados com "…" no meio.
- **Minha lista**: escrituras e caixotes formam um bloco próprio "Encomendas", como os blocos de profissão.

### Escrituras (tabela C1)
- Sempre agrupadas por zona; sem o seletor Zona / Profissão / Nível. Escrituras sem zona/NPC de entrega conhecida vão
  num grupo "Local desconhecido" no fim.
- Colunas: Escritura pede · Profissão · Rep · Escritura · Item · Total · Por rep (ordenado) · +.
- **Item = o menor entre pronto e materiais.** O botão **Craft** só aparece quando o personagem ou um alt sabe fazer
  o item E os materiais saem mais baratos que o item pronto; ele põe na lista só os materiais que faltam. Sem Craft, o
  lugar do botão mostra "---" (mesma largura, para alinhar).
- **Filtro**: a escritura precisa estar à venda. O item conta se estiver à venda pronto OU se der para fazer (alguém
  sabe a receita e os materiais estão à venda) — vale também para a busca.
- **Aviso** na linha de resumo para o que ficou de fora, ex.: "12 escrituras ocultas: falta a escritura ou o item na AH".
- **+**: busca na AH a escritura e o item dela.
- **Craft para alts**: registro por personagem das receitas que ele conhece (como o de estoque), atualizado quando o
  personagem loga; um alt só conta depois de logado ao menos uma vez.

### Caixotes (tabela C2)
- Sempre por Favor (sem modo "Rep (recibo)"), agrupados por nível (Aprendiz, Profissional, Especialista, Artífice), só o
  nome do nível no cabeçalho do grupo. Nome na cor da raridade (branco / verde), sem o prefixo "Caixote Extraviado:".
- Colunas: Caixote · Favor · Valor · Encher com (só a opção mais barata) · Custo · Total · Por Favor (ordenado) · Qtd · +.
  Sem linhas expansíveis nem lista de alternativas.
- **Qtd**: multiplica caixotes, itens de enchimento, Favor, custo e Total (o Por Favor não muda).
- **+**: busca o caixote na AH e, com o botão Próximo (como no encantamento), o item para enchê-lo.
- **Dados**: 31 itens "Caixote Extraviado: ..." (ids 248682–248713). O tooltip de cada um traz as opções ("Encha o
  caixote com qualquer conjunto da lista a seguir: 20 Botões-da-paz, ..."). Gerar em tempo de build, como as receitas.
- **Favor** (confirmado nas missões "Um caixote selado" do Wowhead, ids 91899–91907): branco 5 / 10 / 15 / 20, verde
  10 / 20 / 30 / 40 (Aprendiz / Profissional / Especialista / Artífice).

## Fica para quem implementar

- **Dados das escrituras**: item pedido, quantidade, NPC e zona de entrega de cada uma das 152, gerados em tempo de
  build a partir do Wowhead (itens "Escritura do Artífice: ..." e suas missões), como as receitas e os caixotes.
- Cálculo do preço da escritura e do item reaproveita as fontes de preço, o estoque e a busca na AH que já existem.
- Texto exato do aviso e das dicas, nas 11 línguas.
