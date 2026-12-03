# Padrão de animação da Zahra

Use [`repouso.png`](../tools/art/zahra_locomotion/repouso.png) como matriz de desenho e [`paleta.gpl`](../tools/art/zahra_locomotion/paleta.gpl) como paleta indexada. O repouso foi extraído da pose original de `zahra_motion.png`. A região de 5 × 5 pixels em torno do olho mantém o RGB original, incluindo `#FCFCFB` no branco do olho. Na caminhada em pé, preserve a cabeça do idle até o contorno do queixo e confira a continuidade dos tons e da silhueta do pescoço até o ombro de cada pose. No andar agachado, use a parte superior do último quadro do agachamento parado, que já tem a inclinação adequada. Use deslocamentos inteiros.

| Elemento | Padrão |
| --- | --- |
| Grade e origem | Célula de 128 × 128, vista lateral para a direita, pivô `(64, 119)`. O jogo espelha a célula para a esquerda. |
| Contorno | Alfa 0 ou 255 e filtragem *nearest*. Ajuste a silhueta por agrupamentos de pixels. Preserve as proporções da cabeça, dos braços, das pernas e das botas quando o corpo flexionar. |
| Cor | Use as rampas do cabelo, pele, faixa, jade, suéter, calça e botas. A perna e o braço distantes usam um tom mais escuro da própria rampa. Reserve as amostras do olho para o rosto. |
| Pés | A última linha opaca de um apoio no chão é `y = 118`. Marque um pixel visível da sola no `modelo.json`. Quadros de voo têm uma margem acima dessa linha. |
| Parede e caixa | Registre a palma e o antepé no contorno opaco. Nos quadros com os dois apoios na parede, ambos ficam na mesma coluna. O salto parte da pose de apoio e gira para a direção do impulso no quadro seguinte. |
| Contato e ritmo | Desenhe a pose de contato, a compressão do peso, a passagem e a saída. Marque **A** para a perna próxima e **B** para a distante. Na segunda metade, a perna que recebe o peso troca e os braços acompanham no sentido oposto. |
| Repouso e descida | Na respiração, mantenha os pés parados e mova pouco o tronco. No agachamento, mantenha as solas plantadas e flexione quadril, joelhos e tronco. Use a mesma sequência em ordem inversa ao levantar. |

## Editar e verificar

1. Abra a matriz e importe a paleta `.gpl` no editor de pixel art. Use uma camada por parte durante o desenho para conferir o lado de cada perna e braço quando eles se cruzarem.
2. Separe as poses pelos intervalos transparentes da imagem original. Exporte a faixa de corpos para `tools/art/zahra_locomotion/<animação>.png` com as silhuetas inteiras e a junção limpa entre pescoço e ombros. Cada quadro já deve estar posicionado na célula. O `modelo.json` guarda o deslocamento da cabeça e as coordenadas dos apoios por quadro.
3. Monte com `python tools/art/bake_zahra_locomotion.py` e confira com `python tools/art/bake_zahra_locomotion.py --check`. O verificador compara o olho com a amostra original e confere a paleta, a margem, a continuidade da silhueta e o contorno dos contatos. Nas passadas, também confere a troca A/B e a ordem dos apoios.
4. Ao acrescentar uma sequência ou mudar o número de quadros, atualize as regiões e durações em `gameplay/player/zahra_frames.tres`. Em `zahra_visual.gd`, `LOCOMOTION_STRIDE` e `OBJECT_STRIDE` usam a distância em pixels por volta completa do `modelo.json`, à escala do sprite. As duas metades têm a mesma duração total, e o deslocamento do jogador avança a fase pelos pesos de cada pose.
5. Compare os quadros vizinhos e a emenda em velocidade normal e em câmera lenta. Confira o rosto ampliado, a alternância A/B, o apoio do pé visível e a altura da cabeça na troca entre ações. Rode dois ciclos no quarto em cada direção com teclado ou controle. Com a câmera fixa, acompanhe a sola plantada contra um detalhe do chão durante toda a exposição da pose e na troca de quadro. Confira a transição entre repouso, caminhada, corrida e agachamento, inclusive ao soltar o botão no meio da descida.
6. No **Laboratório de sistemas**, confira o contato e a saída em ambas as paredes e o pouso em movimento. Na cena **Agarrar e descer de plataformas**, confira a palma com a caixa parada, em movimento e no limite do trilho.

No andar agachado, **A** é a direita, próxima da câmera, e **B** é a esquerda, distante. Cada célula de `crouch_walk.png` é uma pose completa. Os quadros 1 a 6, com apoio da direita, seguem os quadros 4 a 9 de `character_crouch-walk.aseprite`. Os quadros 7 a 12, com apoio da esquerda, seguem os quadros 10 a 12 e 1 a 3 do template. Mantenha os 100 ms por quadro na prévia e ligue o avanço da passada à distância percorrida no jogo. No cruzamento, a perna direita cobre a esquerda, que mantém sua rampa escura.

Nas duas caminhadas, `full_pose` indica que a cabeça já faz parte de cada célula. Registre o deslocamento em `head` e indique a pose-base em `upper_pose`. O montador compara a parte superior inteira, incluindo os pixels transparentes sob o queixo, para detectar linhas antigas da gola.

Marque o centro da sola plantada em `support` e um pixel com cor da rampa de botas em `swing`. O montador verifica a cor, a altura, a ordem das marcas e o deslocamento da sola que continua no chão durante a troca de apoio. No agachado, compare as sequências 4 → 5 → 6 → 7 e 10 → 11 → 12 → 1. Acompanhe cada bota desde a saída do chão até o novo apoio e confirme a ordem de profundidade também na reprodução no jogo. A partida usa o quinto quadro, com os pés recolhidos. Ao mudar de direção, a Zahra passa pela pose agachada de dois apoios antes de voltar à passada.

Alinhe as solas e compare os quadros 1 e 7, 2 e 8, e assim por diante. Confira a altura do ombro, o contorno das costas e a posição da cintura em cada fase correspondente, inclusive na troca de apoio do quadro 6 para o 7.

O salto começa na pose de impulso assim que a física inicia a subida. A subida reserva um tempo mínimo para o impulso e o início da flexão. Os joelhos se recolhem à medida que a velocidade de subida cai. Confira uma passagem gradual do ápice até as botas sob o quadril na descida. A última pose de queda aparece quando a projeção do corpo encontra uma superfície de pouso. O contato e a compressão compartilham a linha da sola em `y = 118`.

## Corpo físico

A cápsula da Zahra tem 34 × 48 unidades nas plataformas, 48 × 76 na rua e 58 × 208 nos interiores. O agachamento usa 65% da altura em pé e mantém a base do colisor na linha dos pés. Ao levantar, o jogo consulta o espaço ocupado pela cápsula maior. Os contatos de palma e antepé deslocam o desenho até a superfície atingida pela física e usam o pivô da folha em qualquer escala. [CapsuleShape2D no Godot](https://docs.godotengine.org/en/stable/classes/class_capsuleshape2d.html)
