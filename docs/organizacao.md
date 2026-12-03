# Organização e construção de fases

Consulte primeiro [estrutura atual](estrutura-atual.md) para a árvore atualizada, cenas canônicas, entrada por Marker2D e comando único de testes. A organização abaixo detalha as responsabilidades e conserva referências históricas.

A organização segue responsabilidades, com cenas e scripts específicos juntos.
Ela permite trabalhar por componente sem separar artificialmente todos os scripts
de todas as cenas. Use nomes em inglês e snake_case para arquivos novos.

## Onde encontrar cada parte

```text
res://
├── assets/                  # Arte e ícones; pacotes mantêm suas licenças
├── gameplay/
│   ├── player/              # player.tscn e player.gd
│   ├── camera/              # camera.tscn e camera.gd
│   ├── npc/
│   │   └── dialogues/       # Conteúdo de diálogo específico do NPC
│   └── objects/
│       ├── door/
│       ├── lever/
│       ├── collectible/     # Somente script por enquanto
│       └── dialogue_trigger/
├── scenes/
│   ├── levels/              # Fases completas, inclusive a demo de interação
│   └── prototypes/          # Exemplos de interação e cena de introdução vazia
├── systems/
│   ├── progress/            # GameState
│   ├── save/                # SaveManager
│   ├── input/               # Dispositivo ativo e ícones do Input Map
│   ├── dialogue/
│   │   └── data/            # Classes DialogueData e DialogueLine
│   └── interaction/
│       ├── requirements/   # Condições reutilizáveis
│       └── effects/        # Consequências reutilizáveis
├── ui/
│   ├── main_menu/
│   ├── pause_menu/
│   ├── dialogue/
│   └── interaction_prompt/
├── tests/
└── docs/
```

As imagens soltas do jogador e do NPC ficam em assets/sprites/player e
assets/sprites/npc. Os pacotes existentes de sprites e tiles mantêm a estrutura
do autor e os arquivos de licença. O ícone geral continua na raiz do projeto.

## Como montar uma fase

1. Para uma fase nova, crie scenes/levels/level_01/level_01.tscn com raiz Node2D.
   Guarde os recursos exclusivos dessa fase na mesma pasta, em subpastas apenas
   quando houver conteúdo que justifique a divisão.
2. Instancie gameplay/player/player.tscn e gameplay/camera/camera.tscn. Mantenha
   somente um jogador no grupo Player. A câmera existente encontra esse grupo.
3. Monte o terreno usando TileMapLayer e colisões. Posicione o jogador em um
   ponto livre, sem sobreposição com a colisão do cenário.
4. Instancie objetos de gameplay/objects conforme o puzzle. As cenas de porta e
   alavanca já têm área de interação e PromptAnchor; o jogador já tem Interactor
   e InteractionPrompt.
5. Instancie ui/pause_menu/pause_menu.tscn. Para fases com conversas, adicione
   ui/dialogue/dialogue_ui.tscn e configure os diálogos do NPC ou gatilho.
6. Execute a fase com F6. Para iniciar por ela usando F5 e o menu, configure
   first_level_path no Inspector de ui/main_menu/main_menu.tscn com o caminho
   res:// da nova cena. F5 continua iniciando pelo menu principal.

As fases test_level.tscn e interaction_demo.tscn continuam diretamente em
scenes/levels. Seus caminhos foram preservados porque os saves armazenam o
caminho da cena. Não mova ou renomeie uma fase já distribuída sem planejar a
compatibilidade dos saves antigos.

## Onde colocar arquivos novos

| Conteúdo | Destino |
|---|---|
| Objeto utilizado em várias fases | gameplay/objects/nome_do_objeto/ |
| Cena e script de um personagem | gameplay/nome_do_personagem/ |
| Conteúdo específico de um NPC | Dentro da pasta do NPC; diálogos em dialogues/ |
| Conteúdo exclusivo de uma fase | Dentro da pasta dessa fase |
| Regra compartilhada de gameplay | systems/, no sistema correspondente |
| Condição ou consequência de interação | systems/interaction/requirements ou effects |
| Tela ou elemento de interface | ui/nome_do_componente/ |
| Arte, fonte ou som compartilhado | assets/, em uma pasta criada quando necessário |
| Experimento que ainda não é uma fase | scenes/prototypes/ |
| Teste automatizado | tests/ |

Evite criar pastas vazias antecipadamente ou uma nova camada de gerenciadores
somente para organizar arquivos. Quando um componente passa a ser usado em
várias fases, mova-o para gameplay em vez de manter cópias independentes.

## Interações e persistência

Em um Interactable, configure requirements e effects no Inspector. Todos os
requisitos precisam passar; failure_message informa o motivo do bloqueio.
show_when_locked controla se um objeto bloqueado ainda oferece indicador.

Na porta e na alavanca, persistent_id identifica a instância e state_flag aponta
para seu estado persistente. O SetFlagEffect deve escrever essa mesma state_flag.
Cada instância independente precisa de ID próprio. Use IDs estáveis como
level_01/door_001; não derive IDs do nome, posição ou caminho do nó.

Consulte [interações](interacoes.md) para portas com chave e alavancas, e
[salvamento](salvamento.md) para restauração, rollback e testes isolados.

## Ao mover arquivos

Prefira mover pelo painel FileSystem da Godot, que atualiza dependências.
Mantenha os arquivos .gd.uid junto dos scripts e preserve as configurações de
importação das imagens. Revise caminhos literais em load/preload, autoloads,
testes e documentação mesmo quando a cena possui um UID.

A reorganização atual preservou classes, UIDs, hierarquias das cenas, IDs de
progresso e dados de save. Os autoloads e o menu usam caminhos res:// explícitos
para que a inicialização não dependa de um cache de UIDs de outra máquina.

## Como verificar

Na raiz do projeto, com Godot 4.7.2:

```text
godot --headless --editor --path . --import --quit
godot --headless --path . res://tests/runner.tscn
godot --headless --path . res://tests/interaction_runner.tscn
godot --headless --path . --quit-after 10
godot --headless --path . --quit-after 10 res://scenes/levels/test_level.tscn
godot --headless --path . --quit-after 10 res://scenes/levels/interaction_demo.tscn
```

Os testes usam saves isolados; testes manuais pelo menu Salvar usam o slot normal
do jogo. Não apague saves para verificar a organização de pastas.

Validação desta reorganização em 25/10/2026, Windows, Godot 4.7.2:
importação final sem erros ou avisos; suíte de interação com 51 verificações e
zero falhas; suíte de salvamento com 159 verificações e zero falhas, incluindo
caminhos das fases existentes em saves v1 e v2. Menu, fase original e demo
iniciaram em headless por 10 frames com saída 0. As mensagens [SAVE] de erro
da suíte são esperadas nas falhas simuladas. Controles físicos, navegação visual
e montagem manual no editor continuam exigindo verificação manual.

## Câmera por cômodo e cutscenes

Para acompanhar o jogador, use uma instância de `gameplay/camera/camera.tscn` por fase. Zonas, enquadramentos, presets e sequências estão descritos em [câmera modular](camera-modular.md), com exemplo editável em `scenes/levels/camera_demo.tscn`.

### Quarto e sala

`quarto.tscn` e `sala.tscn` herdam `scenes/levels/Game/interior_room.tscn`. A câmera fixa centraliza o fundo e ajusta o zoom à janela. `Cenario` contém a arte, `Colisoes` define as superfícies físicas, `Interacoes` contém as áreas acionáveis e `Entradas` guarda os pontos de chegada. Para usar a base com outra ilustração, ajuste os limites físicos e os marcadores às proporções da nova imagem.

As portas usam `SceneDoor`, da camada de interações. Preencha `Destination Scene` com a cena de destino e `Destination Entrance` com o caminho de um `Marker2D` relativo à raiz do destino. A carta da sala usa `Inspectable`. Edite o título e o texto em `Interacoes > Carta > Content`.

### Movimento por fase

Em `Player > Movimento > Movement Profile`, selecione `compact.tres` ou `large.tres` em `gameplay/player/profiles/`. O quarto e a sala usam o compacto. Segure **C**, **RT/R2** ou **Correr** no touch para usar `Run Speed` quando a corrida estiver habilitada. Solte para caminhar com `Walk Speed`. Duplique o `.tres` antes de ajustar uma única fase, pois alterações em um recurso compartilhado valem para todas as cenas que o usam.

O perfil controla caminhada, corrida, aceleração, atrito, altura do salto e disponibilidade das ações. `Advanced Abilities` permite restringir dash, pulo duplo e pulo na parede na fase. O desbloqueio da partida continua sendo necessário para usá-los. Com `Movement Profile` vazio, valem os parâmetros do player e as habilidades da partida.

## Menus de Zahra

O menu inicial fica em `ui/main_menu`, a pausa em `ui/pause_menu` e o tema compartilhado em `ui/menu_style`. `ui/credits/credits.tscn` contém o texto dos créditos. O menu usa controles nativos com foco circular, seleção por setas, direcional ou Tab e confirmação por Enter ou pelo botão principal do controle. Configurações abre o painel de áudio existente.

O logo fornecido está em `assets/ui/zahra/logo.png`. O fundo `assets/ui/zahra/title_background.png` foi editado com o ImageGen integrado a partir da referência do menu inicial. Prompt usado no ImageGen:

```text
Use case: precise-object-edit. Create the clean background plate for the Zahra game title screen using the supplied image #2 (the wide bedroom menu mockup) as the only reference. Match its 16:9 camera framing, fine pixel-art texture, dusky dark teal wall, lace curtain and open city window near the center, jade-and-brass hanging lantern on the right, family portrait, carved bedside table and amber bedding. On the leftmost 34% replace all of the baked UI, ZAHRA title, small left hanging logo, footer hints, gold lines and buttons with dark low-contrast teal plaster in continuity with the original wall. Keep that entire left area quiet and readable for game UI. Retain the right hanging lantern and the complete right-side bedroom composition. Render an edge-to-edge 16:9 environment. No text, letters, symbols, UI or watermarks anywhere.
```

## Arte e sons durante o jogo

Em `interior_room.tscn`, abra `Cenario > Fundo > Material > Shader Parameters > Grid Width` para ajustar a grade visual compartilhada pelo quarto e pela sala. O padrão é 256 × 144 em fundos 16:9. A cama está desenhada no fundo do quarto e o nó `Colisoes/Cama` define sua superfície física.

Os fundos `quarto_pixel.png` e `sala_pixel.png` e a pose original de `zahra_motion.png` vieram do ImageGen integrado. `zahra_locomotion.png` reúne os 76 quadros das 17 animações da Zahra. A pose-base, a paleta, as faixas de corpos e os apoios ficam em `tools/art/zahra_locomotion`. [Padrão de animação e montagem da folha](animacao-zahra.md)

`gameplay/player/zahra_player.tscn` aplica `zahra_frames.tres` ao jogador. Ajuste a escala visual no nó `Zahra` e o corpo físico no `CollisionShape2D`. A Zahra usa cápsulas em pé e agachada com a mesma base nos pés. No menu **Cenas de teste**, use **Agarrar e descer de plataformas** para testar arrasto e descida, ou **Laboratório de sistemas** para testar parede e habilidades aéreas.

No deslize, palma e antepé compartilham a face da parede. O salto começa no mesmo apoio e acompanha o impulso físico aceito no controle. O pouso usa o contato com o chão, inclusive quando a Zahra continua andando. [Wall Slide / Wall Kick, de Pedro Medeiros](https://www.patreon.com/saint11/posts/wall-slide-wall-16310292)

O perfil de áudio fica em `assets/audio/zahra`. [Fontes dos clipes](../assets/audio/zahra/SOURCES.md)

Prompt da primeira folha de sprites no ImageGen

```text
Use case: stylized-concept. Produce an in-game side-view pixel-art character animation sheet for Zahra, a young Black Brazilian adventurer with warm medium-dark brown skin, tightly curled hair in a single short high puff, a teal headband, a mustard ochre long-sleeve sweater, dark desaturated teal trousers, brown ankle boots and a small jade pendant. Six full-body sprites of THE SAME CHARACTER facing RIGHT in all frames, with identical head size, body proportions, costume, color ramps and pixel scale. Deliver as a precisely aligned 3 columns by 2 rows sprite sheet on fully transparent alpha. In reading order: top left neutral standing idle, top center contact walking stride with the near leg forward, top right neutral walk passing pose; bottom left contact walking stride with the far leg forward, bottom center airborne jump with one knee raised, bottom right falling with both legs beneath her and arms subtly lifted. Orthodox 2D side-on platformer view, slightly visible further eye, natural proportions, compact classic 16-bit pixel clusters, crisp hard pixel edges, about 72 logical pixels tall per figure, subdued palette and cozy historical storybook tone. Have every figure occupy comparable height and be centered in its cell, with generous blank gutters and a consistent baseline in the ground poses. No outlines around cells, no lines, no headings, no lettering, no floor, no shadows outside sprites, no scenery, no particles, no accessories beyond named costume. Transparent background required.
```

Prompts do redesenho no ImageGen integrado

### Quarto

```text
Use case: style-transfer. Redraw the attached bedroom level as authentic coarse 16-bit side-scrolling adventure art, composed on a real 256x144 pixel grid and exported as a 16:9 plate. Keep its layout and teal, burnt wood, and mustard color identity. Cutaway orthographic straight-on elevation with a small horizontal wood floor strip, NO side walls, no vanishing point, no lens or realistic lighting. Keep the closed door FRONT-facing, rectangular and vertical in approximately the rightmost 12%, its bottom near 87% of the frame. Bed covers the leftmost 27%, with an absolutely level, broad and clearly playable mattress surface at 60% of frame height and blanket falling vertically straight down; preserve this silhouette exactly. Keep cream curtains and window above bed, nightstand with jade pendant immediately to its right, bookshelf above and central writing desk with simplified three-person family portrait, rug running horizontally near the bottom. All furniture stands parallel to screen, in the back row behind the player's straight walking lane across the bottom. Use chunky, visibly square pixels and clean clusters, simplified 3-4 solid shades per material, crisp hand-placed edges and restrained shadows. No fine realistic texture, gradients, high-resolution microdetail, extensive dithering, bloom, characters, overlaid UI, labels or text. Rich and intentional limited palette with readable silhouettes, 16:9.
```

### Sala

```text
Use case: style-transfer. Redraw the attached living room level as authentic coarse 16-bit side-scrolling adventure art, composed on a real 256x144 pixel grid and exported as a 16:9 plate. Match the original warm ochre upholstery and muted dusty teal walls, walnut furniture and woven textiles. Cutaway orthographic straight-on wall elevation, shallow straight wood stage floor, NO side walls or vanishing point. Both closed doors are rectangular FRONT-facing on the same back wall. The left bedroom door is in the leftmost 12% and a separate front door with stained-glass squares is in the rightmost 13%. Both feet near 84-87% frame height. A pale ivory envelope is clearly visible on a small saffron doormat at 93% horizontal / 87% vertical, directly in front of the right door, as an important game interaction. Keep ochre sofa and wall textile on the left, big recognizable sepia picture of a Black family above the sideboard at center, slim bookcase, plants, front-on window and shallow dining table on the right. Leave a clear uninterrupted floor lane across the bottom behind the stage edge. Render with chunky square pixels, hard edges, readable silhouettes and 3-4 solid shades per material. Flatten shadows into a few pixel clusters. No rendered grain, gradients, realistic lighting, lens effects, extensive dithering, character sprites, labels, letters, overlays or UI.
```

### Folha de animação da Zahra

```text
Use case: identity-preserve. Use the reference only to match Zahra exactly: young Black Brazilian girl in profile facing right, tightly curled high puff, teal hairband, mustard sweater, jade necklace, dark teal trousers, brown ankle boots, crisp 16-bit pixel art. Make a clean transparent gameplay sprite sheet, 4 equally sized columns by 3 equally sized rows, all views side-on facing right. Give generous transparent separation between cells; never clip arms, hair or boots. Body size and pelvis x position identical in every cell, ground plane consistent within each row, preserve her proportions and clothing from reference. Top two rows are the eight distinct consecutive poses of ONE cyclic walk, reading order: near boot forward heel touches, weight compresses onto near foot, far leg passes the planted near foot, far knee lifts forward while near toe pushes off; then far boot forward heel touches, weight compresses onto far foot, near leg passes the planted far foot, near knee lifts forward while far toe pushes off. Opposed arms swing mildly and alternate. Use conspicuously different foot arrangements and boot angles in each adjacent pose, clearly readable even small. Bottom row: standing relaxed idle, upward spring with far knee bent, relaxed near the top of a jump with knees slightly tucked and arms bent, landing with knees flexed and torso lowered but both boots at ground plane. Exact same girl in all 12 frames. No grid, borders, lines, ground, labels, cast shadows, props or scenery, genuine transparent alpha.
```
