# Correções da auditoria — itens 2 a 6

- Agachamento: a escala da forma é incorporada ao tamanho antes de calcular postura e consulta de teto. Os pés permanecem na mesma altura.
- Diálogos: a troca de cena encerra diálogo/inspeção, inclusive os automáticos sem origem. A saída do laboratório também faz limpeza explícita.
- Retorno: o Player usa sua posição inicial global como entrada segura. Save/carga conservam progresso e retornam à entrada, inclusive ao ler saves antigos; não há alteração do esquema JSON v2. `recovery_bounds` é relativo à entrada e deve abranger a fase. Não coloque a entrada dentro de sólidos. Checkpoints intermediários continuam fora deste escopo.
- Portas/alavancas genéricas: preencha `persistent_id` exclusivo. `state_flag` vazio usa o próprio ID; interagir ativa essa flag sem exigir SetFlagEffect. Os prefabs não trazem IDs, efeitos ou requisitos de exemplo. Compartilhar estado passa a ser uma escolha explícita. A demo antiga conserva IDs/flags legados e requisito da alavanca na própria fase. Para modificar condições de uma instância, use Resources únicos.
- Exportação: preset Windows Desktop x86_64, saída `builds/windows/JogoInfor.exe`; builds não entram no Git. Conteúdo web/testes/documentação e o experimento `tiles.tscn` excluídos (o atlas desse experimento contém entradas inválidas). O navegador de cenas só fica disponível em debug. O HUD continua dependendo de `scenes/prototypes/`, que não deve ser excluída em bloco.

Validação: importação seguida dos runners `demo_fixes_runner`, `runner`, `interaction_runner`, `physics_dialogue_runner`, `modular_runner`, `touch_runner`, `assembly_runner` e `development_scene_browser_runner` em modo headless. O runner novo usa os saves isolados do laboratório.

Para gerar a build: crie `builds/windows`, confirme os export templates Windows da mesma Godot usada pela equipe e execute `godot --headless --path . --export-release "Windows Desktop" builds/windows/JogoInfor.exe`. Teste o executável fora do editor com teclado, controle, save e carga. O item 1 da auditoria (visual do personagem na fase principal) não faz parte destas correções.

## Validação executada

Godot 4.7.2, cópia isolada e APPDATA separado: importação sem erros e oito suítes aprovadas, total de 1.255 verificações (19 novas e 1.236 existentes). A expectativa de coordenadas na suíte modular foi atualizada para a política de entrada segura; a validação de flag inválida usa espaço em branco, pois vazio agora é a opção válida de derivar o estado pelo ID.

A exportação do pacote de recursos é verificada separadamente do executável. A tentativa de gerar Windows release encontrou ausência dos templates `windows_debug_x86_64.exe` e `windows_release_x86_64.exe` da versão 4.7.2 no ambiente isolado. Nenhum template foi instalado. Portanto, o executável e o comportamento em uma build release ainda exigem validação com os templates disponíveis.

O pacote ZIP final foi exportado com saída 0 e sem erros: 454 entradas, nenhum arquivo dos diretórios excluídos e HUD canônico preservado. Menu e fase principal foram carregados a partir desse pacote por 30 quadros em headless, ambos com saída 0 e sem erros. Isso valida empacotamento e carga de recursos, não substitui jogar o executável release.
