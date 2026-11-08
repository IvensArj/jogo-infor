# Câmera modular e cutscenes

## Começar pelo laboratório

Abra `scenes/levels/camera_demo.tscn` e execute com F6, ou use **CENAS DE TESTE (TEMPORÁRIO) → Laboratório de câmera e cutscenes** no menu. A entrada pelo seletor usa a sessão isolada existente, preservando os saves normais.

Caminhe até o cristal verde e interaja para assistir à sequência. Ela mostra uma porta em outro cômodo, percorre um Path2D, desloca o NPC, altera o zoom, aguarda um diálogo e retorna ao jogador. Depois, siga para a direita: a primeira área é fixa, a segunda acompanha horizontalmente e a terceira possui plataformas para testar subida. As três áreas pertencem à mesma cena.

## Montar uma fase no Inspector

1. Instancie `gameplay/camera/camera.tscn` uma vez na fase, como irmã do Player. A raiz continua sendo Camera2D e mantém o UID anterior.
2. Target pode receber um Node2D explícito. Vazio procura exatamente um nó do grupo Player na fase; múltiplos Players exigem seleção explícita. Phase Root normalmente fica vazio: o sistema usa a raiz dessa fase, não a SceneTree inteira.
3. Profile aceita os recursos em `gameplay/camera/profiles/`: platform, corridor, vertical e fixed. Duplique um preset antes de ajustar uma variante exclusiva de uma fase. Fixed é um perfil auxiliar; o enquadramento parado é selecionado pelo modo FIXED do Shot.
4. Instancie `gameplay/camera/camera_zone_2d.tscn` para cada cômodo. Edite Activation Rect e View Bounds como retângulos locais; mova o nó para posicionar o cômodo. A zona desenha ativação e limites no editor. Mantenha escala 1 e rotação zero, inclusive nos pais.
5. O filho Shot já vem conectado. Escolha FOLLOW ou FIXED. No modo FIXED, mova o Shot para o centro desejado. Configure zoom, perfil, duração e easing da transição.
6. Para uma câmera fixa padrão sem zona, use Default Shot na câmera. Foi assim que as demonstrações de interação e montagem preservaram seus enquadramentos.

As zonas são volumes geométricos Node2D: consultam a posição do alvo diretamente, sem CollisionShape2D, camadas de colisão ou dependência dos sinais físicos de entrada. Isso permite reconhecer spawn e teleporte dentro do cômodo imediatamente. Activation Rect pode começar na porta, antes dos limites visuais da sala.

A zona de maior Priority vence. Em empate, permanece a atual enquanto estiver dentro de Activation Rect ampliado por Exit Margin (16 unidades por padrão). Sem seleção anterior, vale a ordem da árvore. Saindo de todas as zonas, o perfil padrão volta a funcionar. Sem zonas, os limites originais de Camera2D continuam sendo usados.

Os limites restringem a **visão**, considerando viewport e zoom. Uma sala menor que a tela fica centralizada naquele eixo; o zoom não muda automaticamente. Durante a troca, posição, zoom e limites são interpolados. Construa terreno/fundo na passagem entre as salas para cobrir o trecho exibido durante a transição.

## Ajustar a sensação de plataforma

O perfil controla suavização por eixo, dead zone em unidades do mundo, framing offset, antecipação horizontal e margem de segurança na tela. Uma janela vertical de 100 unidades absorve o salto padrão atual, de aproximadamente 85 unidades. Aterrissagens atualizam a altura de referência; saltos mais altos e quedas empurram essa referência para manter o personagem visível.

A antecipação usa velocidade horizontal, é limitada a 100 unidades no preset de plataforma e muda gradualmente ao inverter direção. O dash não aumenta esse limite. A antecipação foi dimensionada para superar o atraso da suavização durante a caminhada normal. A leitura de chão e velocidade fica em CameraTargetAdapter; alvos Node2D sem física também funcionam.

A câmera calcula depois do Player, com prioridade física 100. Apenas o controlador escreve posição/zoom; smoothing, drag e offset internos de Camera2D são desativados para evitar filtros concorrentes. Não anime a câmera real com outro Tween ou AnimationPlayer. `smooth_follow` e `follow_speed` continuam disponíveis por compatibilidade; a velocidade antiga escala as taxas do perfil, e `smooth_follow = false` elimina o amortecimento de acompanhamento, preservando as regras de enquadramento.

A configuração global de interpolação física permanece como estava. Ao reposicionar o jogador por código, emita `camera_reposition_requested` ou chame `camera.snap_to_target()` após atualizar a posição. `restore_safe_position()` já faz isso. Não escreva diretamente nas câmeras pelo grupo global.

## Criar uma cutscene

Instancie `gameplay/camera/camera_sequence_2d.tscn` dentro da fase. O template contém CinematicTarget e AnimationPlayer com uma animação `cutscene`. Abra o laboratório para copiar uma coreografia completa.

- Anime a posição do CinematicTarget e a propriedade `camera_zoom` da sequência. O controlador continua sendo o único escritor da câmera real.
- Trilhas de métodos podem chamar `move_to_path(NodePath, segundos)`, `travel_path(segundos)`, `wait_for_dialogue()` e `return_to_gameplay()`. Os caminhos são relativos à sequência.
- Adicione um Path2D, desenhe a Curve2D e atribua Path. Para controle pela linha do tempo, anime `use_path` e `path_progress` (0 a 1). Para percorrer automaticamente, chame `travel_path()`.
- `move_to(marker, segundos, curve)` aceita Curve opcional para remapear o progresso. Motion Transition e Motion Ease ajustam os movimentos automáticos. Duração zero em `move_to` faz um corte.
- `follow(alvo, offset)` segue outro Node2D; `hold()` congela o enquadramento atual. Zoom pode ser animado suavemente pela linha do tempo; `zoom_to(valor)` aplica um valor imediato.
- Anime NPCs ou chame métodos de objetos existentes em outras trilhas. Para CharacterBody2D com controlador próprio, coordene o controlador do personagem para que ele não dispute a escrita da posição. O laboratório anima um NPC visual independente.
- Atribua Dialogue e chame `wait_for_dialogue()`. A sequência inicia o diálogo com ela própria como fonte, pausa a animação e o movimento automático, e retoma após o diálogo terminar.
- A duração da animação deve conter os movimentos e pausas desejados. O fim da animação encerra a sequência e seus Tweens; movimentos mais longos que a animação são interrompidos.

Respect Bounds limita a sequência aos limites gerais da fase; desligado permite enquadrar livremente.

Block Player vem ligado: bloqueia comandos e interações sem parar gravidade ou colisões. Desligue para panorâmicas com controle livre. Pause congela a animação, os Tweens e a câmera. O comportamento existente de impedir pausa durante diálogo é preservado.

Só uma sequência controla a câmera por vez; uma segunda solicitação é recusada. Finalização ou cancelamento devolvem a câmera à zona correspondente à posição **atual** do jogador, com blend de 0,4 s por padrão. Respawn cancela e reenquadra imediatamente. A posição final de objetos animados é definida pela coreografia; cancelamento não desfaz mudanças arbitrárias de NPCs ou eventos.

Completion Event é opcional e só é registrado no GameState ao terminar com sucesso. Para disparar por interação, use StartCameraSequenceEffect e configure Sequence Path relativo ao objeto que contém o efeito. O efeito retorna aceitação, não conclusão. Em um GameplayEventTrigger, deixe Persistent Completion desligado quando o evento representar o fim da cutscene: configure esse ID em Completion Event da sequência. Não coloque CompleteEventEffect em seguida esperando que ele aguarde a animação.

## API e prioridades

| API de ModularCamera2D | Uso |
|---|---|
| `set_target(target)` | Trocar alvo; use snap_to_target em teleporte/corte. |
| `snap_to_target()` | Cancelar sequência, reavaliar zona e limpar histórico/interpolação. |
| `request_shot(shot, owner) -> int` | Solicitação temporária; 0 indica rejeição. Ambos pertencem à fase. |
| `release_shot(handle)` | Libera somente aquela solicitação. |
| `play_sequence(sequence) -> bool` | Solicitar início; false indica ocupação/contexto inválido. |
| `cancel_sequence()` | Cancelar com limpeza e retorno ao gameplay. |

Prioridade: sequência → solicitação temporária → zona → Default Shot/perfil padrão. Entre solicitações, vale a maior prioridade do Shot; empate mantém a ordem de solicitação. A saída do proprietário libera suas solicitações. A transição interrompida começa da posição, zoom e limites exibidos naquele instante.

Sinais: `shot_changed(shot)` (null significa perfil padrão), `transition_finished`, `sequence_started(sequence)` e `sequence_finished(sequence, completed)`. A própria sequência emite `finished(completed)`. Cortes também concluem a transição. Mudanças de propriedades durante o mesmo plano são acompanhadas sem criar uma transição nova.

O componente ControlLocks do Player usa `acquire(owner) -> int`, `release(handle)` e `is_blocked()`. Cada proprietário libera somente seus bloqueios; a saída dele da árvore limpa todos os seus handles. Diálogos continuam arbitrados pelo DialogueManager e não são liberados pela conclusão da cutscene. O Player limpa salto pendente e encerra dash ao adquirir um bloqueio; Interactor, Interactable e HUD touch respeitam o mesmo bloqueio.

## Carga, diagnóstico e compatibilidade

Nenhum Autoload novo, plugin ou mudança no formato de save. Câmera, zonas e sequências pertencem à fase. `_ready()` não inicia sequências nem altera progresso. O carregamento reenquadra após aplicar a posição, antes de liberar a partida. A retirada da fase cancela coreografias e solicitações; se houver rollback, a instância anterior volta ao acompanhamento normal.

Salvar durante uma sequência é recusado antes de qualquer IO e a pausa informa o motivo. Estado transitório de câmera não é persistido. Os caminhos das fases existentes permanecem estáveis.

Ative Debug Draw na câmera para exibir: alvo desejado em amarelo, limites em verde, janela de acompanhamento em ciano e zona ativa em laranja. Shot, Zone e Sequence oferecem avisos de configuração no editor. Uma fase com vários Players sem Target explícito gera aviso em execução.

## Validação

Godot usada: **4.7.2.stable.official.ed1daf0bf**. Validação: **1.328 verificações em nove suítes, zero falhas e zero erros de script**; 64 verificações específicas de câmera. Capturas renderizadas em 16:9 e ultrawide também passaram, com limites de 30, 60 e 120 FPS.

```powershell
godot --headless --path . res://tests/camera_runner.tscn
godot --path . --resolution 1152x648 res://tests/camera_preview_runner.tscn
godot --path . --resolution 1600x720 res://tests/camera_preview_runner.tscn
```

O primeiro runner verifica cômodos, limites, prioridade, transições interrompidas, isolamento por fase, saltos/antecipação, bloqueios, save, caminho, diálogo, pausa, respawn, destruição de alvos e carga/rollback. O runner gráfico captura os três cômodos, o diálogo, o retorno e acompanhamento com limites de 30/60/120 FPS em `.godot/camera-preview/`. As capturas precisam de renderização, não do modo headless.

As regressões incluem save, física/diálogo, interações, sistemas modulares, montagem, correções da demo, touch e seletor temporário. Erros de SAVE provocados pelos testes de falha/rollback são esperados. As verificações de entradas são simuladas; a avaliação de conforto, resposta dos pulos/dash e hardware real continua exigindo uma sessão jogável.

Referências: [Scroll Back — Itay Keren/GDC](https://media.gdcvault.com/gdc2015/presentations/Keren_Itay_ScrollBack.pdf), [Phantom Camera](https://github.com/ramokz/phantom-camera), [Camera2D](https://docs.godotengine.org/en/latest/classes/class_camera2d.html) e [interpolação física da Godot](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/using_physics_interpolation.html).
