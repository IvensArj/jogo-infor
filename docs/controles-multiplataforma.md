# Controles multiplataforma — botões direcionais e multitoque

> Atualização de estrutura: a base editável do HUD agora é `ui/touch_controls/touch_controls_layout.tscn`; o caminho antigo da prévia é um adaptador herdado. Consulte [estrutura atual](estrutura-atual.md).

## Diagnóstico desta revisão (29/10/2026)

A inspeção foi feita na implementação local da Godot **4.7.2 stable ed1daf0bf**.
Antes de editar, o Git tinha apenas uma alteração local em
`scenes/levels/test_level.tscn`; ela foi preservada. Não houve commit nem push.

A suíte anterior passava suas 496 verificações. Foram acrescentadas três
reproduções, que falharam antes da correção:

1. **Soltura consumida por outra interface:** um nó que consome ScreenTouch de
   release em `_input()` executa antes do HUD. Com Pulo e Dash pressionados, as
   fontes continuavam ativas depois de retirar ambos os contatos. A captura nativa
   e o InputGuard dependiam da propagação e da ordem dos receptores na árvore.
2. **Contato antigo versus novo:** desabilitar/reabilitar um botão liberava seu
   estado, mas deixava o roteador apontando para o componente. Ao soltarem o dedo
   antigo, `release_touch()` cancelava também o dedo novo já pressionando o botão.
3. **Dois dedos no mesmo botão:** o segundo era descartado; retirar o primeiro
   encerrava a ação, embora o segundo ainda estivesse na tela.

Esses testes comprovam falhas do código anterior, incluindo ações presas quando a
soltura é consumida. Não comprovam qual sequência exata ocorreu em cada aparelho
usado pelo jogador; essa confirmação ainda requer teste físico.

## Arquitetura atual

O `InputDeviceManager` continua mantendo **um único HUD** por sessão, fora das fases.
A fonte visual é `scenes/prototypes/touch_controls_preview.tscn`: a cena que você
edita é a mesma instanciada em gameplay. `ui/touch_controls/touch_controls.tscn`
é apenas uma cena herdada de compatibilidade, sem cópias de botões ou overrides.
O CanvasLayer 10 usa a viewport e SafeAreaLayout. Diálogo, inspeção, menus, Player,
SaveManager, GameState, Input Map e renderizador foram preservados.

```text
TouchControls (CanvasLayer)
└── Controls (Node2D)
    ├── DirectionButtons
    │   ├── LeftButton  → move_left
    │   └── RightButton → move_right
    ├── ActionButtons
    │   ├── JumpButton     → jump
    │   ├── DashButton     → dash
    │   ├── CrouchButton   → crouch
    │   └── InteractButton → interact
    ├── PauseButton → pause
    └── Diagnostics (somente no teste debug)
```

**Não há mais analógico.** Agachar permanece no botão à direita. Movimento passa a
ter força digital 0 ou 1, como no teclado. Esquerda e direita juntas neutralizam o
eixo; soltar uma mantém a outra. Direção + Agachar usa a redução de velocidade e a
colisão já implementadas no Player.

### Um único dono por contato

`touch_controls.gd` recebe as entradas. Cada contato é identificado por
`Vector2i(device, index)` e pertence a no máximo um botão. Press repetido não gera
uma segunda ação. Botões não recebem `_input()` independentemente.

`TouchActionButton` agora é um **Node2D**, conservando o desenho, legenda e área
circular ampliada. A antiga combinação de captura nativa de TouchScreenButton,
campos de dedo e InputGuard foi substituída por uma captura única. A escolha evita
manter estados nativos e locais concorrentes. Não foi importado outro plugin ou
criado um HUD paralelo.

Um botão guarda o conjunto de seus contatos válidos. O primeiro inicia a ação; o
último a libera. Dois dedos no mesmo botão produzem um único press de gameplay e
somente a retirada do último encerra a ação. Release/canceled afetam apenas a chave
exata do contato. Um release antigo nunca libera todo o botão indiscriminadamente.

Ao desabilitar, ocultar ou destruir um componente, `contacts_cleared` invalida suas
associações no roteador. Marcadores sem ação consomem arrastes antigos; novos
pressionamentos podem reutilizar os índices, sem restaurar entradas anteriores.

### Soltura protegida antes das interfaces

O HUD também observa **`Window.window_input`**, emitido antes da propagação normal
para `_input()` na versão instalada. Esse observador apenas encerra contatos já
capturados em release/canceled; não inicia comandos, não redistribui o toque e não
marca globalmente o evento como tratado.

Assim, mesmo que outra UI consuma o release na árvore, a fonte já foi encerrada.
Para eventos de teste enviados diretamente por `Viewport.push_input()`, o mesmo
encerramento existe no roteador. As duas entradas são idempotentes: não há dois
releases de ação nem dois presses por toque.

Referências verificadas: [Window.window_input](https://docs.godotengine.org/en/stable/classes/class_window.html#class-window-signal-window-input),
[ordem no código da engine instalada](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/main/window.cpp),
[captura nativa anterior](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/2d/physics/touch_screen_button.cpp).

### Arrastes

- Um contato iniciado em esquerda/direita pode deslizar entre essas duas áreas.
  Fora delas, o movimento fica neutro; voltar ainda com o dedo na tela reativa a
  direção correspondente. Esse contato nunca dispara Pulo, Dash ou outra ação.
- Em botões de ação, sair da área ampliada cancela apenas aquele contato. Voltar
  sobre o botão não repete a ação: é necessário outro press. Isso evita disparar
  habilidades vizinhas ou manter comandos ao arrastar o dedo para longe.
- Um contato solto/cancelado não pode ser reativado por ScreenDrag posterior.
- Botão oculto ou indisponível não participa do teste geométrico. Em sobreposições
  personalizadas, o roteador escolhe um único dono.

## Input Map e fontes físicas

O `TouchActionSource` existente foi reaproveitado sem mudança. Cada botão possui
uma fonte com `device_id` exclusivo. Ela emite um novo `InputEventAction`, com
`event_index = -1`, mesma ação e mesmo device no press/release, por
`Input.parse_input_event()`.

A Godot atualiza consultas globais e distribui o evento a `_input()` e
`_unhandled_input()`. Interact chega ao Interactor existente; Pause chega ao menu
existente. Não há chamada adicional ao Interactor ou ao Player. As fontes físicas
continuam separadas: liberar touch não executa `Input.action_release()` global e
não cancela teclado/gamepad ainda pressionados.

**Não introduza `Input.flush_buffered_events()` em callbacks de gameplay.** A engine
drena os eventos normalmente. Os fixtures que usam push_input só fazem flush após
retornar da árvore; os novos testes entre frames não usam flush manual. Também
não há timeout para soltar um dedo legitimamente mantido na tela.

As mecânicas originais de coyote time, buffer, altura variável, dash e agachamento
continuam no Player. Nenhuma variável ou física de movimento mobile foi adicionada.

## Contexto e detecção de dispositivos

A política existente de `InputDeviceManager` foi mantida:

| Contexto | HUD |
|---|---|
| Desktop normal | Oculto |
| Touch físico disponível e em uso | Visível durante gameplay |
| Gamepad em uso | Oculto no modo normal |
| Novo toque físico / desconexão do controle | Touch disponível novamente |
| Teste debug forçado | Visível durante gameplay, inclusive com teclado/gamepad |
| Menu, pause, diálogo, inspeção, carregamento, Player ausente | Oculto e liberado |

Eventos sintéticos de ação não alteram o dispositivo. Mouse emulado é filtrado;
ScreenTouch emulado só ativa o HUD no modo debug de teste. Teclado e gamepad nunca
são desativados. A escolha manual de glyph/layout permanece disponível.

`release_all()` é idempotente e encerra somente as fontes touch. É chamado ao
ocultar o HUD, perder foco/suspender a aplicação, pausar, bloquear gameplay,
recalcular layout, trocar cena, retirar o Player e destruir o HUD. Uma alteração
real de método de entrada também aplica a política de visibilidade e limpeza.

Diálogo continua usando seu botão Avançar; inspeção conserva Close e rolagem;
menus usam Buttons nativos. As proteções de mesmo frame de DialogueManager foram
preservadas para impedir nova interação ao terminar uma conversa/inspeção.

## Ajustes no Inspector

Abra **`scenes/prototypes/touch_controls_preview.tscn`** para editar o HUD global.
Os sete botões são nós reais dessa cena: posição, escala, legenda, ação, cor de
Controls, `base_diameter` e `touch_padding` são reaproveitados em todas as fases.
Salve a cena e reinicie a execução para testar a alteração. Editar uma instância
na árvore Remote durante o jogo afeta somente aquela execução.

O padrão é **`automatic_layout = false`**. O script não reposiciona nem redimensiona
os nós no editor. No jogo, registra as transformações editadas e adapta-as à área
segura. `layout_reference_size` define a tela de referência (1152×648). Cada botão
possui `screen_anchor`: (0,1) para esquerda inferior, (1,1) para direita inferior e
(1,0) para pausa superior. Em telas menores há escala uniforme; em telas maiores,
as distâncias às bordas seguem essas âncoras. Os centros são limitados à área segura
considerando a área de toque ampliada. Não há acumulação de transformações ao
redimensionar. Mudanças feitas nos grupos também entram na transformação inicial.

`opacity` é um multiplicador da cor/opacidade salva em Controls (padrão 1,0).
`respect_safe_area` continua disponível. `show_debug_values` lista ações touch
sustentadas durante o teste debug. A disponibilidade contextual de Interagir e a
visibilidade por dispositivo são comportamento de runtime; não alteram o arquivo.

Se preferir o posicionamento gerado anterior, habilite `automatic_layout`. Somente
nesse modo `button_size`, `jump_size_multiplier`, `direction_size_multiplier`,
`margin`, `spacing` e offsets dos grupos controlam posições/escalas durante o jogo.
O modo manual é indicado para arrastar/redimensionar no editor; o automático é uma
alternativa explícita para gerar o arranjo. A visualização no editor permanece a
composição salva; use execução em resoluções diferentes para conferir o automático.

`editor_preview_visible` oculta a visualização no editor. `editor_show_background`
e `editor_background_position` controlam uma instância ilustrativa do laboratório,
criada somente no editor, sem owner. Ela não é salva no HUD, não inicia saves e não
é instanciada durante o jogo. Para editar o cenário, abra sua própria cena.

O editor avisa quando áreas ampliadas dos botões se sobrepõem. As posições e escalas
que já estavam editadas foram preservadas, incluindo escala 1,5; alguns alvos de
toque se cruzam. Ajuste-os visualmente se desejar maior separação. A captura continua
exclusiva: um contato não dispara dois comandos mesmo em sobreposição.

Para adicionar ação, cadastre-a no Input Map, duplique um botão na cena canônica,
defina `action`, `caption`, `screen_anchor` e seu transform. O modo manual não exige
adicionar coordenadas no script. O modo automático exige acrescentar uma posição
na tabela de `_layout()`. Para remapear entradas em runtime, solte contatos ativos.

## Testar no PC

Abra `scenes/prototypes/touch_controls_preview.tscn` e pressione **F6**. O modo debug
ativa emulação de toque pelo mouse e entra no laboratório de sistemas com saves
isolados. Dash/pulo duplo começam bloqueados: use os desbloqueios da fase.
Pare com **F8** e execute o projeto normalmente para voltar ao modo desktop.

Alternativa, substituindo `godot` pelo executável instalado:

```powershell
godot --path . --resolution 1152x648 -- --touch-controls
godot --path . --resolution 2400x1080 -- --touch-controls
```

O argumento vem depois de `--`, só vale em build debug e não altera saves ou
Input Map. `InputDeviceManager.set_touch_test_mode(false)` também restaura a
emulação original. O mouse representa um dedo: combine mouse e teclado para testar
movimento e habilidades. Dois dedos reais exigem touchscreen; os testes abaixo
injetam índices separados.

Teste gamepads USB/Bluetooth com modo debug desativado para conferir ocultação
normal, troca de glyphs e retorno do HUD ao desconectar. Preserve os mapeamentos e
o override existente para Xbox, PlayStation, Nintendo e modos de 8BitDo.

## Testes executados

```powershell
godot --headless --path . --editor --import
godot --headless --path . res://tests/runner.tscn
godot --headless --path . res://tests/physics_dialogue_runner.tscn
godot --headless --path . res://tests/interaction_runner.tscn
godot --headless --path . res://tests/modular_runner.tscn
godot --headless --path . res://tests/touch_runner.tscn
godot --path . --resolution 1152x648 res://tests/touch_runner.tscn
```

Resultados desta revisão:

| Verificação | Resultado |
|---|---|
| Saves | 159 verificações, 0 falhas |
| Física/diálogos | 88 verificações, 0 falhas |
| Interações | 51 verificações, 0 falhas |
| Sistemas modulares | 124 verificações, 0 falhas |
| Touch headless | 694 verificações, 0 falhas |
| Touch com renderização | 694 verificações, 0 falhas |
| Importação/scripts | Sem erros de parsing |
| Capturas | Laboratório, Direita + Pulo, inspeção e puzzle |

Total headless: **1.116 verificações**. Os três novos testes de reprodução que
falhavam antes agora passam. A suíte touch inclui todos os pares de comandos nas
duas ordens de release, com acumulação ligada/desligada e processamento natural
entre frames; seis ordens de três dedos; pares rápidos; cancelamentos; contatos
físicos/emulados de índice igual; dois contatos no mesmo botão; releases consumidos
por outra UI; limpeza de capturas antigas; tecla física ainda pressionada; arrastes;
pause; diálogo/inspeção; transições reais; remoção de Player/HUD e singleton.

Os logs foram revisados além dos códigos de saída. As suítes de save/efeitos incluem
falhas deliberadas e seus avisos esperados; importação, touch e física/diálogos
precisam estar sem erros de script. A verificação gráfica exercita a engine com
OpenGL ativo e captura os dois botões destacados simultaneamente.

## Aparelhos reais e exportação

**Headless e renderização no PC não validam multitoque físico Android/iOS.** Ainda
é necessário repetir no aparelho: dois/três dedos nas várias ordens, dedos que
escorregam, cancelamentos do sistema, bloquear tela/alternar aplicativo, pause com
contatos ativos, troca de cena, teclado/gamepad por USB/Bluetooth e recortes/barras
do sistema. Confira pulo curto/longo, habilidades desbloqueadas, interações únicas,
Avançar de diálogo, rolagem/fechamento de inspeção e retomada do pause.

`project.godot` foi preservado: canvas_items/expand e GL Compatibility. O preset
Android ARM64 existente também foi mantido. Esta revisão não alterou orientação,
resolução de referência, renderizador ou física, nem validou exportação/APK. O HUD
usa a viewport efetiva; não depende de uma referência fixa presumida pela documentação
anterior. Prefira landscape nos testes de plataforma.

Para exportar Android, instale templates da mesma versão, Java SDK e Android SDK
exigidos pela engine e configure Editor Settings → Export → Android. Confira o
identificador provisório `org.jogoinfor.game`, versão, orientação, ícones e assinatura.
Para iOS são necessários macOS, Xcode, templates e assinatura Apple. A instalação e
os dispositivos não foram revalidados nesta correção de entrada.

## Arquivos e histórico

Modificados: `touch_controls.gd`, `touch_controls.tscn`, `touch_action_button.gd`,
`tests/test_touch_controls.gd`, `tests/preview_systems.gd` e este documento.

Removidos, após conferir que nenhuma outra cena/script os usa:
`virtual_joystick.gd`, sua cena e UID; `touch_input_guard.gd` e seu UID. Suas funções
necessárias de roteamento foram incorporadas ao HUD existente. Nenhum arquivo novo,
Autoload ou biblioteca foi criado. `touch_action_source.gd` e SafeAreaLayout foram
reaproveitados sem alteração.

A pesquisa histórica dos joysticks consultou MarcoFazioRandom/Virtual-Joystick-Godot
(b90891ee990881757105883677adbb619f4c319c), Repechul/Virtual-Joystick-DX
(3f73b954cc1f2b65066e1a3e53aa9bed694c409b) e Wesley-Source/versatile-mobile-joystick
(bea520bbebfbc8ef22c42ca68feecfeeaf298721). Nenhum código/asset desses repositórios
foi incorporado; não há licença de componente importado a redistribuir. A arquitetura
atual de botões é local. Layout canhoto, reposicionamento persistente, haptics e
outras preferências de acessibilidade continuam como melhorias futuras.

## Edição visual e compartilhamento

A cena `touch_controls_preview.tscn` agora é a definição canônica do HUD, e não um
invólucro com uma instância LayoutPreview descartada. F6 nessa cena ainda abre o
laboratório isolado; o script distingue a raiz executada diretamente da instância
global criada pelo InputDeviceManager. O script de bootstrap separado foi removido.
O HUD global persiste nas transições e nunca inclui o cenário ilustrativo de editor.

`ui/touch_controls/touch_controls.tscn` conserva seu UID como cena herdada, sem
redefinir os nós. Ela acompanha o conteúdo da prévia automaticamente. Edite a cena
canônica para mudanças globais; overrides feitos numa cena herdada ou numa instância
são locais por definição da Godot. Evite Tornar local nos componentes compartilhados.

A entrada do laboratório conserva sua prévia de fase somente no editor. Pause e
diálogo aparecem ao abrir suas próprias cenas. Inspeção, prompt e menu principal
possuem nós visuais editáveis. Os tamanhos mínimos e espaçamento dos botões de menu
e pause ficam nas cenas; os scripts não os substituem mais ao iniciar. Containers
continuam organizando seus filhos e os layouts responsivos continuam ajustando áreas
seguras. Textos de diálogo/inspeção e glyphs vêm dos dados do jogo em runtime.

Confira também `docs/revisao-modularidade.md` para o escopo e os testes da revisão.
