# Revisão de modularidade: edição e execução do HUD

> Atualização de estrutura: a base editável do HUD agora é `ui/touch_controls/touch_controls_layout.tscn`; o caminho antigo da prévia é um adaptador herdado. Consulte [estrutura atual](estrutura-atual.md).

## Problemas confirmados

- `touch_controls_preview.tscn` exibia LayoutPreview, mas seu script removia essa
  instância e abria o laboratório. O autoload criava outra instância a partir de
  `ui/touch_controls/touch_controls.tscn`. Overrides na prévia não eram globais.
- `_layout()` reatribuía todas as posições e escalas, inclusive no editor. A cena
  local já tinha botões com escala 1,5 e posições alteradas pelo usuário, mas esses
  valores eram substituídos ao executar.
- Menu e pause impunham tamanhos mínimos/espaçamento em `_ready()`, sobrepondo
  propriedades que deveriam ser editáveis nas respectivas cenas.

## Correção e fonte de verdade

A cena canônica é **`scenes/prototypes/touch_controls_preview.tscn`**. Ela agora contém
os nós reais, o mesmo script do HUD e as transformações editadas. InputDeviceManager
instancia esse arquivo uma vez para toda a sessão. A antiga cena de HUD conserva
seu caminho e UID como cena herdada, sem duplicação de configuração.

Foram preservados os valores de posição/escala/legenda já salvos nos botões. O
script usa o modo manual por padrão e captura os transforms iniciais; a adaptação
à área segura/viewport parte sempre desses valores. O editor não grava transforms
calculados por cima das edições. A escolha `automatic_layout` habilita explicitamente
a política gerada anterior. A posição do cenário ilustrativo foi preservada como
`editor_background_position`; sua instância agora existe somente no editor.

F6 na cena canônica mantém o acesso ao laboratório. O bootstrap foi incorporado ao
HUD, distinguindo a raiz aberta diretamente do HUD do autoload. Não há segundo HUD
ativo nem Player extra. Mudanças de arquivo exigem salvar e reiniciar a execução;
não foi implementado hot reload de layouts durante a partida.

O código que impunha tamanho mínimo e separação dos menus foi substituído pelas
mesmas propriedades serializadas em main_menu.tscn e pause_menu.tscn. Os Containers
continuam fazendo seu trabalho de layout normalmente.

## Como editar

1. Abra touch_controls_preview.tscn, selecione os nós em Controls e ajuste posição,
   escala, legenda e área de toque. É a própria definição compartilhada.
2. Mantenha `automatic_layout` desligado para respeitar os transforms editados.
3. Use `layout_reference_size` e `screen_anchor` para definir adaptação à tela.
4. Salve e execute uma fase pelo menu temporário. Use o teste touch para forçar HUD
   no desktop; nas fases normais ele continua obedecendo à detecção do dispositivo.
5. Ajuste eventuais sobreposições apontadas no aviso do nó raiz. As edições grandes
   existentes foram preservadas; a captura continua garantindo um dono por contato.

Editar uma instância ou cena herdada pode criar overrides locais. Isso é o mecanismo
de especialização da Godot: não implica alterar a cena base. Para alterações globais,
edite o arquivo fonte. Não use Tornar local para componentes que devem continuar
compartilhados. A árvore Remote altera apenas a execução atual.

## Escopo da revisão

Foram inspecionados os caminhos de instanciação do HUD, as fases do seletor, Player,
menus, diálogo/inspeção/prompt e os recursos das cenas de demonstração/laboratório.
Não foram encontradas cópias independentes de HUD nas fases. Player e interfaces
são instanciados por PackedScene; os dados de inspeção/efeitos usam recursos. Suas
especializações de posição/ID/conteúdo por objeto continuam locais e intencionais.

A correção não altera física, ações do Input Map, formato de save ou dados editados
no nível e em systems_test/object.tres. Esta revisão verifica esses pontos concretos;
não representa uma garantia de ausência de qualquer problema em todo módulo futuro.

## Verificação automatizada

A suíte touch inclui comparação da cena canônica com o caminho herdado, verificação
do caminho usado pelo autoload, empacotamento de uma edição de posição/escala/legenda
em memória e reutilização em duas instâncias, com adaptação em três resoluções.
A suíte do seletor verifica que todas as seis fases usam a mesma fonte de HUD e
que há somente um Player. O layout automático mantém seus testes de separação e
limites em quatro proporções; multitoque e ciclo de vida permanecem cobertos.

Execute os runners headless e também touch_runner com renderização. Confira os
logs; os cenários de erro deliberado das suítes antigas continuam esperados.

Resultados executados: importação e abertura no editor sem erros; F6/entrada direta
sem erros; 1.210 verificações headless (159 saves, 88 física/diálogo, 51 interação,
124 sistemas, 725 touch e 63 seletor), todas aprovadas. As 725 verificações touch
também passaram com OpenGL ativo. Logs revisados: as mensagens de falha deliberada
nas suítes antigas foram mantidas; touch, seletor e física/diálogo sem erros.
Hashes confirmaram a preservação de test_level.tscn, systems_test/object.tres,
Player e SaveManager desta revisão. Não houve commit ou push.
