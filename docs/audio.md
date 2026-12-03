# Áudio: configurar músicas e sons no Inspector

O áudio usa recursos nativos do Godot. A rua de Zahra usa música adaptativa na
missão da foto. Execute `scenes/levels/audio_demo.tscn` com **F6** para ouvir os
exemplos do sistema de áudio.

## Criar um som reutilizável

1. Copie seus arquivos para `assets/audio/` (por exemplo, subpastas `music/`,
   `sfx/` e `ambience/`). Guarde também a licença dos arquivos de terceiros.
2. No campo de som de um objeto, escolha **Novo AudioCue** e abra o recurso.
3. Em **Streams**, aumente o tamanho para 1 e arraste o arquivo para o elemento.
4. Escolha **Category**: Music, SFX, Ambience ou UI. Ajuste **Volume Db**, se preciso.
5. Salve o recurso como `.tres` para reutilizá-lo em outros objetos.

Vários arquivos em Streams são alternativas sorteadas. Pitch Min/Max = 1 mantém
o tom original; valores próximos, como 0,95 e 1,05, variam passos e impactos.
Minimum Interval impede repetição excessiva. Max Instances limita as vozes do
mesmo cue. Esses limites são compartilhados entre todos os objetos que usam
aquele recurso, sem guardar estado dentro do `.tres`.

**Compartilhamento:** editar um `.tres` altera todos os objetos que o usam.
Para uma variação exclusiva, escolha **Tornar único** no menu do recurso ou salve
uma cópia em outro arquivo. Se editar um recurso aninhado, como o próprio stream,
torne esse recurso único também.

## Música e ambiente de uma fase ou menu

Arraste `systems/audio/scene_audio.tscn` para a raiz da cena. Selecione SceneAudio:

| Campo | Função |
| --- | --- |
| Music | AudioCue da trilha, categoria Music. |
| Ambience | AudioCue do fundo contínuo, categoria Ambience. |
| Fade Seconds | Duração da transição; padrão de 0,8 segundo. |

Use um SceneAudio por cena. Campos vazios encerram o áudio anterior. Cenas sem
SceneAudio começam em silêncio musical e podem acionar faixas por gatilho.
A mesma música entre fases continua sem reiniciar. Música diferente faz uma
transição com duas faixas. Ambiente de fundo faz fade de saída e depois de entrada.
F6 funciona da mesma forma que entrar na fase pelo menu.

**Repetição:** para WAV, selecione o arquivo no FileSystem, abra **Importar**,
configure **Edit > Loop Mode = Forward** e clique **Reimportar**. Para OGG/MP3,
ative Loop nas opções do stream/importação disponíveis para o formato. Música e
ambiente não são forçados a repetir pelo gerenciador; isso permite usar faixas de
encerramento que tocam uma vez. Efeitos pontuais devem ficar sem Loop.
Consulte também as [opções oficiais de importação WAV](https://docs.godotengine.org/en/stable/classes/class_resourceimporterwav.html).

O perfil só entra em vigor depois de a cena ser confirmada. Uma tentativa de
carregamento cancelada conserva a música e os ambientes anteriores.

## Música da missão da foto

O nó **Musica** de `scenes/levels/Game/rua.tscn` escolhe a faixa conforme a posição
da Zahra, o progresso da missão e as interfaces abertas. O menu e os interiores
começam em silêncio musical. Na rua, o ponto **Musica** marca o começo da
caminhada. A região de busca é medida a partir da portinhola do depósito.

| Trecho de Hidden Island | Situação | Mix antes do controle Música |
| --- | --- | --- |
| Caminhada, 0,140–12,800 s | Uma vez por visita, após 0,85 s além do ponto de entrada e antes do pedido de Seu Sebastião. | −36 LUFS |
| Busca, 39,860–73,690 s | Após o pedido, 0,85 s perto do depósito aciona um loop de 33,83 s. A área tem uma margem de saída de 85 px. Recuar além dela ou pegar a foto encerra o loop. | −35 LUFS |
| Entrega, 290,050–302,300 s | Uma vez, 0,35 s depois de fechar a conversa de entrega. Ao revisitar ou carregar a rua com a missão concluída, há silêncio. | −33 LUFS |

O gerenciador cruza as faixas em ganho linear com curvas de potência constante.
A saída volta a ser entrada do mesmo ponto quando a faixa é solicitada durante o
fade. Diálogos e inspeções reduzem em 10 dB a música que estiver tocando, em
0,22 s na abertura e 0,65 s na recuperação. O ajuste de volume do jogador é
aplicado separadamente no bus **Music**.

Os quatro WAVs de `assets/audio/trilhas/` foram medidos em −14,5 LUFS (*deixa a
gira girá*), −10,9 (*Hidden Island*), −10,8 (*perícia na delícia*) e −16,6
(*rotina - emicida*). Os cortes usam a abertura, uma passagem com bordas de
pulso e harmonia próximos e a cauda de *Hidden Island*. Cada arquivo é
equalizado para abrir espaço para efeitos e ajustado para cerca de −24 LUFS antes
do ganho do `AudioCue`. O loop cruza os últimos 180 ms com o trecho que antecede
o começo. Os recortes de caminhada e entrega têm fades gravados nas pontas.

Para regenerar os OGGs, execute `python tools/audio/bake_zahra_music.py` com
FFmpeg disponível no `PATH`. Ajuste **Volume Db** nos cues de
`assets/audio/zahra/music/`. O `.gdignore` em `assets/audio/trilhas/` mantém os
WAVs como fontes de edição, fora da importação do Godot.

A lógica por estado, os trechos em loop e as transições seguem práticas de
música interativa. [Manual do FMOD Studio](https://www.fmod.com/docs/2.04/studio/authoring-events.html#timeline-logic),
[guia de projeto do Wwise](https://www.audiokinetic.com/download/documents/WwiseProjectAdventure_en.pdf).
O recorte, a medição de loudness e a importação seguem a documentação das
ferramentas. [FFmpeg](https://ffmpeg.org/ffmpeg-filters.html),
[Godot](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_audio_samples.html).

## Sons do jogador

Na cena `gameplay/player/player.tscn`, selecione o filho **Audio** e abra **Profile**.
O perfil padrão está em `systems/audio/profiles/player_default.tres` e começa vazio.
Preencha Footsteps, Jump, Double Jump, Wall Jump, Dash e Landing com AudioCues SFX.

Step Distance controla a distância entre passos; Step Interval limita a frequência.
Passos dependem de deslocamento real no chão. Não tocam parado, no ar, durante
dash ou com os controles bloqueados. Pulos e dash só tocam quando executados;
reposicionamento por save/retorno seguro não toca aterrissagem.

## Coletáveis, portas, alavancas e puzzles

As cenas em `gameplay/objects/assembly/` possuem **Sons do objeto**, com campos
filtrados pelo tipo: Pickup Sound, Open/Close Sound, Activation/Deactivation Sound.
Em **Áudio**, Denied Sound toca na tentativa bloqueada e Spatial Audio ativa
distância/estéreo. Audio Max Distance controla o alcance. Interaction Sound é um
efeito extra genérico após o sucesso: deixe vazio se o som específico já basta.

Portas controladas por alavanca tocam ao mudar de estado, mesmo sem interação
direta. Restaurar um save, sincronizar visuais ou repetir o mesmo valor não toca.
Tentativas bloqueadas têm proteção mínima de 180 ms por objeto, além do intervalo
do próprio cue.

Componentes antigos continuam disponíveis: coletáveis têm Pickup Sound;
portas/alavancas de flags têm Activation/Deactivation Sound. Puzzles têm
Correct, Incorrect, Completed e Failed Sound. O som de conclusão é adicional ao
da última entrada correta; preencha apenas os campos desejados.

## Ambiente localizado e sinais

Arraste `systems/audio/audio_emitter_2d.tscn` para a fase. Preencha Cue, Max Distance,
Attenuation e Volume Db. Continuous usa um reprodutor próprio que acompanha o
objeto; configure Loop no arquivo. Autoplay inicia ao confirmar a cena.

Desmarque Continuous para efeitos pontuais. Pelo painel **Nó > Sinais**, conecte
o sinal de outro objeto ao método `play()` do emissor, usando conexão avançada
para descartar argumentos do sinal, se necessário. `stop()` interrompe seus sons.
Efeitos pontuais podem terminar após a origem desaparecer; sons contínuos param
com a remoção da origem. O ouvinte está no jogador, independente da câmera.

## Sons em ações, interface e código

Nas listas **Effects/Success Actions**, crie **PlaySoundEffect**, preencha Cue e
marque Spatial para tocar na origem da ação. **PlayMusicEffect** troca a faixa;
Cue vazio encerra a música. Nenhum efeito espera o áudio terminar e áudio vazio
não impede o andamento da sequência. Coloque o efeito após as consequências
que precisam ocorrer antes do som: ações não possuem rollback transacional.

Menus, DialogueUI e InspectionUI possuem um filho **InterfaceAudio**. Configure
Focus/Confirm nos menus e Open/Advance/Close nas interfaces. Use cues de categoria
**UI** para que continuem audíveis com o jogo pausado. A primeira fala usa Open;
as próximas usam Advance. Abertura/fechamento da pausa usa Open/Close.

```gdscript
AudioManager.play_sound(cue)
AudioManager.play_sound_at(cue, global_position)
AudioManager.play_music(trilha, 0.8)
AudioManager.stop_music(0.8)
AudioManager.set_volume(&"Music", 0.6) # Entre 0 e 1.
AudioManager.set_muted(&"SFX", true)
```

Os métodos de efeitos retornam o nó da voz, ou null quando ela não pode tocar.
Músicas e ambiente contínuo usam reprodutores separados. Há 24 vozes transitórias
do mundo e oito reservadas para UI. Ao atingir um limite, a mais antiga da mesma
categoria é substituída; se outra categoria ocupa todas as vagas, o pedido é
descartado. O gerenciador libera as vozes automaticamente ao terminar.

## Volume e pausa

O botão **Áudio** está no menu principal e na pausa. Há volume e Mudo para Geral,
Música, Efeitos, Ambiente e Interface, além de Restaurar padrões. Os controles
aceitam mouse/touch, foco por teclado/controle e esquerda/direita nos sliders.
Em telas baixas, o painel rola e acompanha o foco. Esc/B volta ao menu anterior.

Preferências ficam em `user://audio_settings.cfg`, separadas do save, e persistem
entre partidas. O padrão é 100% em cada categoria e nenhum Mudo. Zero silencia
completamente. Durante a pausa, música e UI continuam; efeitos e ambientes
suspendem e retomam a reprodução na mesma posição.

## Demonstração e verificações

Na demo, A/D move, Espaço pula, Shift executa dash, E interage e Esc abre a pausa.
As teclas 1/2 trocam a música, 0 encerra a faixa e R restaura apenas os objetos
da demo. O emissor laranja demonstra distância e estéreo. Os sons sintéticos em
`assets/audio/examples/` são exemplos CC0, regeneráveis com
`python tests/generate_audio_examples.py`. Eles não são aplicados às fases normais.
A demo usa o progresso da sessão; não salva automaticamente.

Execute, substituindo `godot` pelo executável instalado:

```text
godot --headless --path . res://tests/audio_runner.tscn
godot --headless --path . res://tests/runner.tscn
godot --headless --path . res://tests/physics_dialogue_runner.tscn
godot --headless --path . res://tests/interaction_runner.tscn
godot --headless --path . res://tests/modular_runner.tscn
godot --headless --path . res://tests/assembly_runner.tscn
```

A suíte de áudio usa arquivos de teste separados. O cenário de rollback produz
uma mensagem `[SAVE] Carregamento cancelado` esperada; confira o total de falhas
e o código de saída. Avaliação de timbre, equilíbrio, emenda de loops e sensação
espacial exige ouvir a demo em uma saída estéreo. Testes headless verificam os
eventos e o estado de reprodução, não a qualidade auditiva final.

Validação em 07/11/2026, Godot 4.7.2 no Windows: **85 verificações de áudio e
1.328 verificações de regressão aprovadas** (save, montagem, interação, sistemas
modulares, física/diálogo, câmera, correções da demo, seletor de cenas e touch).
Painel renderizado e inspecionado em 960×720, 640×360 e 360×640, incluindo foco
no botão Voltar após rolagem. Para reproduzir as capturas, execute
`godot --path . res://tests/audio_preview_runner.tscn`; os PNGs ficam em `.godot/`.
A importação completa também aponta erros de atlas/tileset preexistentes, fora
do sistema de áudio. A avaliação auditiva subjetiva não foi realizada nesta validação.
