# Acesso temporário às cenas

No menu inicial, clique em **CENAS DE TESTE (TEMPORÁRIO)**. A lista aceita mouse,
touch e navegação por teclado/gamepad. Voltar ao menu ou Esc fecha a lista; o foco
retorna ao botão de acesso. A rolagem acompanha o foco nos botões.

Cenas disponíveis:

- `scenes/levels/camera_demo.tscn`: cômodos, acompanhamento e cutscenes.

- `scenes/levels/test_level.tscn`: fase principal.
- `scenes/levels/Cena1_test.tscn`: fase experimental.
- `scenes/levels/interaction_demo.tscn`: demonstração de interações.
- `scenes/levels/systems_test_level.tscn`: laboratório de sistemas.
- `scenes/levels/systems_test_entry.tscn`: entrada que reinicia o laboratório.
- `scenes/prototypes/touch_controls_preview.tscn`: laboratório com HUD touch forçado
  em build debug; usa o comportamento normal de touch em build de produção.

Intro está vazia, test_terrain é um componente de terreno e test_interactable é um
objeto isolado. Os runners/fixtures em tests/ também não são fases jogáveis e alguns
encerram a aplicação ou contêm erros intencionais. Não entram nesta seleção.

## Sessão e retorno

As cenas abrem com a sessão `SystemsTestSession` já existente, com uma lista opcional
de rotas permitidas. O seletor não usa o fluxo de nova campanha nem modifica o formato
dos saves. A sessão redireciona os quatro arquivos de save para sua pasta temporária,
protege o progresso anterior e restaura caminhos, progresso e modo touch ao voltar.
A pasta é descartada ao encerrar a sessão normalmente. Progresso salvo nesse acesso
é temporário; use Nova partida/Continuar no menu para jogar normalmente.

A barra **← Início (teste temporário)** permanece disponível durante essas sessões,
inclusive no pause. Ela encerra diálogo/inspeção, sai da pausa e volta ao menu. O
menu restaura a sessão antes de consultar a disponibilidade de Continuar, inclusive
quando o retorno foi feito pelo menu de pause em vez da barra.

O laboratório conserva suas próprias regras/desbloqueios. As outras fases começam
com o progresso de teste reiniciado; nenhuma habilidade adicional foi concedida pelo
seletor. Nova partida e Continuar permanecem com o fluxo original.

## Desativar ou remover

1. Abra `ui/main_menu/main_menu.tscn`.
2. Selecione `CenterContainer/VBoxContainer/DevelopmentSceneBrowser`.
3. Desmarque **Enabled** para desativar temporariamente.

Para remover de vez, apague essa instância e o ext_resource `temporary_browser` da
cena. A navegação do menu descobre seus Buttons automaticamente e continua funcionando
sem ela. Depois, pode remover `ui/development_scene_browser/` e os dois arquivos de
teste `tests/test_development_scene_browser.gd` e
`tests/development_scene_browser_runner.tscn` (com seus UIDs).
Não há Autoload, configuração do projeto ou dependência do Player para remover.
As opções novas de SystemsTestSession são inativas com a lista de rotas vazia e
podem permanecer para o laboratório. Não remova o sistema de laboratório existente.

## Editar a lista e aparência

Abra `ui/development_scene_browser/development_scene_browser.tscn`: os sete Buttons
são nós normais, visíveis ao editar a própria cena. Mude seus textos e o metadado
`scene_path`. Duplique um Button de Entries para acrescentar uma fase independente.
A lista deve conter somente cenas completas que possam ser executadas diretamente.
A barra de retorno é editável em `return_toolbar.tscn` na mesma pasta.

## Verificação

```powershell
godot --headless --path . res://tests/development_scene_browser_runner.tscn
```

A suíte abre todas as seis opções, verifica Player único, save redirecionado, retorno
em pause, restauração de progresso/modo touch/caminhos, remoção da pasta e preservação
do arquivo de save normal. Execute também as suítes anteriores para regressão.
