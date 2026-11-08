# Agarrar, arrastar e descer

Abra `scenes/levels/grab_demo.tscn` com F6 ou escolha **Agarrar e descer de plataformas** no navegador de cenas do menu.

Segure **F** no teclado, **RT/R2** no controle ou **Agarrar** no touch e use esquerda/direita. Solte para largar. Pular solta e pula; agachar solta e agacha. E e dash ficam indisponíveis durante o arrasto. Uma interrupção exige soltar e pressionar novamente; manter F não reagarra automaticamente.

**Baixo + um novo aperto de Pulo** desce uma plataforma atravessável. Baixo sozinho agacha. Manter ambos não desce os andares seguintes. A descida precisa de espaço para o personagem agachado sair por baixo da plataforma.

## Montagem de objetos

Instancie `light_block.tscn`, `heavy_block.tscn` `rail_block.tscn` ou `platform_block.tscn` de `gameplay/objects/grabbable/`. O ponto de origem fica na base. Os perfis compartilhados ficam em `profiles/`; torne o recurso único antes de personalizar uma instância.

`GrabProfile` define velocidade, aceleração, alcance (12 px), tolerância entre bases (4 px) e uso de trilho. Para o trilho, atribua dois Marker2D horizontais e distintos. Os limites são capturados em coordenadas globais ao entrar na fase, mesmo que os marcadores sejam filhos do bloco.

Use colisão retangular sem rotação, pisos horizontais estáticos e espaço lateral. Rampas, degraus, plataformas móveis, esteiras e empilhamento não permitem arrasto. O caminho é consultado para os dois corpos; paredes, outros blocos e falta de piso limitam o movimento conjunto. O vínculo admite até 4 px de variação física na distância e termina se esse limite for ultrapassado. Blocos soltos têm gravidade e não giram. Não são empurrados por caminhar/dash e não empurram blocos em cadeia.

`GrabbableBody2D` expõe `can_grab(actor)`, `try_grab(actor)`, `release_grab(reason)`, `grab_started(actor)` e `grab_finished(actor, reason)`. O GrabController do Player mantém a posse exclusiva e coordena a movimentação; não mova um bloco agarrado em outro script.

## Plataformas e camadas

| Camada física | Uso |
|---|---|
| 1 | Mundo sólido e Player existentes |
| 4 | Áreas de interação existentes |
| 5 (valor 16) | Corpos exclusivamente atravessáveis por cima |
| 6 (valor 32) | Objetos arrastáveis |

Em plataformas StaticBody2D, use somente a camada 5, com `one_way_collision` em todas as colisões. Não misture sólidos e atravessáveis no mesmo corpo. Use colisões retangulares ou polígonos convexos horizontais.

Em tiles, pinte sólidos no Terrain e atravessáveis no OneWayTerrain. A camada atravessável usa TileSet próprio com camada física 5 e `physics_quadrant_size = 1`; o Terrain sólido conserva agrupamento. As migrações preservam os tiles e as posições originais. Ao criar outro tileset, mantenha a mesma separação.

A descida ignora RIDs da superfície contínua atual, preservando outros andares. A exceção termina por separação geométrica. Um segundo de travessia presa usa a recuperação segura do Player; pausa não avança esse tempo. Diálogo bloqueia comandos, mas não interrompe a gravidade. Não desabilite globalmente colisões ou toda a camada para descer.

## Entrada, HUD e persistência

O botão usa o roteador e TouchActionSource existentes. Não chame Input.action_release globalmente para liberar touch; cada fonte libera somente a própria entrada. O layout canônico continua em `ui/touch_controls/touch_controls_layout.tscn`.

Posições dos blocos reiniciam ao carregar a fase. Não há alteração no formato do save. A fase de demonstração aberta pelo menu usa a sessão isolada existente.

## Validação

`scripts/validate.ps1` inclui `grab_runner` e `drop_through_runner`, além das suítes anteriores. Os novos testes usam passos reais da engine, cobrem 60/120 Hz, posse, reversões, colisões, limites, interrupções, entrada compartilhada, emendas e andares sobrepostos. O runner auxiliar `platform_rates_runner` verifica as seis combinações de 30/60/144 FPS e 60/120 Hz. Execute com APPDATA separado para manter preferências pessoais intactas.

Validação desta entrega: Godot 4.7.2, treze suítes e seis combinações da matriz aprovadas; **3.321 verificações, zero falhas**. Importação e `git diff --check` passaram. A demonstração foi renderizada com OpenGL e conferida em desktop e touch a 1152×648. Entrada de controle também foi exercitada com eventos sintéticos no índice 2; não substitui teste em um controle físico.

## Bloco-plataforma atravessável

`platform_block.tscn` usa o perfil `platform.tres` com `one_way_platform = true`. O jogador atravessa suas laterais e sua parte inferior, pode aterrissar no topo e descer com **Baixo + Pulo**, inclusive quando o bloco está apoiado diretamente no chão. Para arrastar, aproxime-se de uma lateral sem entrar no objeto e segure Agarrar. Atravessar caminhando não o empurra.

A variante ocupa as camadas 5 e 6 (valor 48), combinando detecção de objeto e colisão só pelo topo. O controlador de descida reconhece essa variante explicitamente e ignora apenas seu corpo. A liberação considera o plano do topo, permitindo descer até o chão dentro do volume visual do bloco. Blocos sólidos continuam sem aceitar descida. Para personalizar, duplique o perfil antes de alterar a propriedade; ela é aplicada na inicialização da cena.

A variante precisa estar parada e sem dono para iniciar a descida. A sustentação e o arrasto continuam sujeitos às restrições de piso plano. Os testes exercitam passagem lateral sem deslocamento do objeto, salto por baixo, aterrissagem, descida até o chão, limpeza das exceções e arrasto.
