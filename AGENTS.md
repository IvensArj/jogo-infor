# Animação da Zahra

- Use `tools/art/zahra_locomotion/repouso.png` como referência de desenho e `paleta.gpl` na mesma pasta como paleta da personagem. Preserve o recorte do rosto, o branco neutro do olho, a espessura dos contornos e as proporções do repouso.
- Trabalhe em células de 128 × 128, viradas à direita, com pivô `(64, 119)` e transparência binária. Separe as silhuetas de origem pelos intervalos transparentes e confira o contorno do pescoço ampliado. Marque os contatos no pixel visível da sola, da palma ou do antepé. Em ciclos de passada, confira as duas pernas e a emenda do último quadro com o primeiro.
- Siga `docs/animacao-zahra.md` ao criar ou editar poses. Rode `python tools/art/bake_zahra_locomotion.py --check` e confira a reprodução no jogo nas duas direções.
