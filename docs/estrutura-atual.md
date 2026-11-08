# Estrutura atual e fluxo de trabalho

## Onde trabalhar

| Pasta | Responsabilidade |
|---|---|
| `assets/` | Imagens, sons e recursos de conteúdo compartilhado, com suas licenças |
| `gameplay/` | Personagem, câmera e objetos; cenas e scripts juntos |
| `systems/` | Regras compartilhadas, áudio, entrada, progresso, diálogo e persistência |
| `ui/` | Implementações canônicas de menus e HUD |
| `scenes/levels/` | Fases e demonstrações integradas; caminhos preservados para saves |
| `scenes/prototypes/` | Experimentos e entradas de compatibilidade |
| `tests/` | Runners e fixtures, excluídos da build Windows |
| `scripts/` | Comandos de desenvolvimento e validação |
| `tools/` | Ferramentas externas ao jogo; `.gdignore` impede importação pela Godot |
| `docs/` | Contratos dos sistemas, montagem de fases e registros de validação |

O carrossel foi preservado em `tools/carousel/web/`, e seus arquivos auxiliares em `tools/carousel/source_assets/`. O antigo `tiles.tscn` agora é `scenes/prototypes/tileset_experiment.tscn`; continua excluído da exportação Windows porque seu atlas precisa de revisão.

O HUD global deve ser editado em **`ui/touch_controls/touch_controls_layout.tscn`**. `scenes/prototypes/touch_controls_preview.tscn` conserva caminho e UID como cena herdada de compatibilidade. A edição da base continua aparecendo nas prévias. `systems/main_menu.tscn` e `systems/pause_menu.tscn` também são cenas herdadas de compatibilidade; edite os menus em `ui/`.

Não é necessário mover todas as demonstrações apenas para obter uma árvore visualmente uniforme. Cenas armazenadas em saves mantêm seus caminhos. Para novas fases, prefira uma pasta própria contendo a cena e seus recursos exclusivos.

## Montagem mínima de uma fase

1. Instancie o Player e a câmera existentes; use somente um Player.
2. Adicione um `Marker2D` à fase, em posição livre de sólidos, e arraste-o para `Player > Spawn Point`. Sem marcador, a posição inicial do Player continua sendo o fallback.
3. Ajuste `Recovery Bounds`, relativo à entrada, para abranger a fase. Carregar preserva progresso e retorna à entrada.
4. Inclua PauseMenu e as UIs de diálogo/inspeção realmente utilizadas.
5. Use `gameplay/objects/assembly/` como caminho padrão para objetos simples. Para condições especiais, use requisitos/efeitos e IDs explícitos por fase.
6. Teste a fase por F6 e também pelo menu. Verifique personagem visível, queda, interação, save, carga e saída.

O personagem base agora possui visual geométrico provisório; cenas que já personalizavam `Visual` continuam usando overrides.

## Validação

No PowerShell, a partir da raiz:

```powershell
./scripts/validate.ps1 -Godot 'C:/caminho/para/Godot.exe'
```

O comando importa recursos e executa as onze suítes, falhando por código de saída, erro de script ou tempo excedido. Logs ficam em `.godot/validation/`. Mensagens de SAVE simuladas por testes de erro são esperadas. Os testes de persistência usam slots isolados; o AudioManager pode ler/salvar preferências em `user://`. Para auditar sem tocar em dados pessoais, use uma cópia do projeto e APPDATA separado.

O menu principal agora informa carregamento/falha na própria interface e bloqueia solicitações concorrentes. Falhas de preferências de áudio mantêm a pendência para nova tentativa após cinco segundos. Cutscenes recusam IDs de conclusão inválidos e bloqueio solicitado sem componente de controle.

Não foram inventados objetivos narrativos, arte final, checkpoints intermediários nem uma trilha sonora final. Esses itens exigem escolhas de conteúdo. A exportação de executável Windows também depende dos templates da versão usada pela equipe.

## Resultado desta revisão

Godot 4.7.2, cópia isolada com APPDATA separado: onze suítes aprovadas, **1.422 verificações, zero falhas**. A suíte nova cobre visual, entrada explícita, retorno, recuperação de falha tardia no menu, preferências de áudio com falha e adaptador do menu legado. Importação e `git diff --check` passaram. A fase principal e a mensagem de erro foram renderizadas e inspecionadas em 1152×648.

O ZIP de recursos exportou sem erros; não contém `tools/`, `tests/`, `docs/` nem o experimento de tiles, e conserva o HUD canônico. A fase principal carregou a partir do pacote por 30 quadros, sem erros. Esse resultado não substitui a validação humana de uma build Windows release.
