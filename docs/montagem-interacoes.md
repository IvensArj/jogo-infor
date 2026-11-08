# Montar interações no editor

Use as cenas em `gameplay/objects/assembly/`. Todas herdam a mesma cena
`assembly_object.tscn` e usam o Interactor, indicador, GameState e SaveManager existentes.
Abra `scenes/levels/assembly_demo.tscn` com F6 para ver os cinco exemplos juntos.

## Fluxo único

1. Arraste `pickup.tscn`, `door.tscn`, `lever.tscn` ou `npc.tscn` para a fase.
2. Selecione a raiz. Em **Montagem**, escolha o tipo e preencha **Object ID**
   (exceto NPC). Use um ID estável e exclusivo por instância, como `fase_01/chave`.
3. Preencha os campos do tipo escolhido. O Inspector esconde os campos dos outros tipos.
4. Ajuste o nó **Visual**, a área **CollisionShape2D** e **PromptAnchor**.
   Para portas, ajuste também **Solid/CollisionShape2D**, a barreira física.

Não é necessário criar requisitos/efeitos ou repetir IDs em outros campos.
Os arrays herdados continuam disponíveis para extensões avançadas; efeitos extras
executam antes do comportamento escolhido e seguem o contrato síncrono existente.

## Configuração de cada tipo

| Tipo | Preencha |
| --- | --- |
| Coletável/chave | Object ID. Marque Collect On Touch para pegar por contato; desmarcado exige interação. |
| Porta com chave | Object ID; arraste o coletável da árvore para Required Key. A chave permanece no inventário. |
| Porta livre | Object ID; deixe Required Key e Controlling Lever vazios. |
| Alavanca | Object ID; Lever Mode = Só liga ou Liga e desliga. |
| Porta controlada | Object ID; arraste a alavanca para Controlling Lever. Abre/fecha acompanhando seu estado, sem outra interação. |
| NPC | Dialogue: crie um DialogueData; em Lines adicione DialogueLine com Speaker e Text. |

Escolha chave **ou** alavanca como controle de uma porta. Configurações incompatíveis
são bloqueadas. Várias portas podem apontar para a mesma alavanca. Não é necessário
conectar sinais. Ao duplicar um objeto, troque seu Object ID e confira as referências.

A fase precisa do Player existente; para conversas, inclua uma DialogueUI.
Resources de diálogo compartilhados compartilham texto: use Tornar único ou um novo
arquivo para falas diferentes. Troque o visual por uma cena própria conservando o
nome Visual na raiz para que coleta/porta possam ocultá-lo.

## Estado e limites

Coleta, portas e alavancas persistem automaticamente pelo Object ID, no formato de
save atual. Restauração só projeta o estado e não repete efeitos nem falas. Alavancas
reversíveis restauram tanto ligado quanto desligado. NPCs repetem a conversa; afastar
o jogador, remover ou desabilitar a origem encerra o diálogo.

A demo usa o progresso da sessão atual, sem salvar por conta própria. Este conjunto
é uma nova opção de montagem; as cenas antigas continuam com seu comportamento atual.
As artes são provisórias. Chaves consumíveis, diálogos ramificados e proteção contra
fechar uma porta sobre o jogador ainda não fazem parte deste componente.

Verificação: `godot --headless --path . res://tests/assembly_runner.tscn`.

Validado em 03/11/2026 no Godot 4.7.2: importação e inicialização da demo sem
erros; 27 verificações de montagem e 263 verificações de regressão
(interação, sistemas modulares e física/diálogo), todas aprovadas. A montagem
inclui coleta pelo Interactor real e referências serializadas entre objetos.
Validação automática headless; apresentação visual e sensação de jogo exigem
conferência no editor/jogo.
