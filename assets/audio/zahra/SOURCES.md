# Efeitos sonoros de Zahra

Os clipes originais em `kenney/` foram publicados por Kenney sob [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| Pacote | Arquivos originais |
|---|---|
| [RPG Audio](https://kenney.nl/assets/rpg-audio) | `footstep00.ogg`, `footstep02.ogg`, `footstep05.ogg`, `doorOpen_1.ogg`, `doorOpen_2.ogg`, `bookFlip1.ogg` e `bookFlip2.ogg` |
| [New Platformer Pack](https://kenney.nl/assets/new-platformer-pack) | `sfx_jump.ogg` e `sfx_bump.ogg` |
| [Interface Sounds](https://kenney.nl/assets/interface-sounds) | `tick_001.ogg`, `select_003.ogg` e `back_002.ogg` |

Os recursos `AudioCue` desta pasta controlam volume, variações e os buses de efeitos e interface. O efeito da porta continua tocando durante o fade pelo bus de efeitos.

Para recriar os clipes em `suaves/`, rode `python tools/audio/bake_zahra_effects.py` com FFmpeg instalado. O script sintetiza salto, pouso e interface, processa os clipes de passos, porta e papel do pacote RPG Audio e suaviza o tom de `orelhao.wav`.
