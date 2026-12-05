# Histórico de versões

Registro das alterações do **Souzas Desk**, seguindo uma organização por versões.

As alterações são classificadas como adicionadas, modificadas, corrigidas ou removidas, conforme aplicável.

> Este arquivo registra entregas implementadas. Funcionalidades planejadas ficam documentadas em [ROADMAP.md](docs/ROADMAP.md).

---

## [Não lançado]

### Corrigido

- Adicionada a pasta `dados/` ao `.gitignore` e removidos do índice do Git os logs e relatórios locais rastreados acidentalmente (#58).
- Tratamento seguro de barras invertidas finais e aspas ao montar os argumentos de elevação em `Open-SDElevatedSession` via `ConvertTo-SDCommandArgument` (#58).
- `Reset-SDPrintQueue` relê os arquivos da fila após parar o `Spooler` e evita que uma falha secundária de `StartService` no `finally` mascare o erro original caso a parada falhe (#58).
- `Get-SDRepairSuggestion` passa a usar o código estruturado (`Codigo`) retornado por `Get-SDDiagnosticAlert`, mantendo compatibilidade com resumos antigos sem código (#58).
- Adicionada rotação (1 MB) em `Write-SDRepairLog` e retenção de arquivos `reparos-*.csv` arquivados em `Clear-SDOldData` (#58).
- Atualizadas as referências de versão em `docs/ARQUITETURA.md` e `SECURITY.md` (#58).

---

## [1.2.0] - 2026-12-05

### Adicionado

- Assistente de reparo controlado (opção 14, `Repair.psm1`), o único ponto que altera o Windows (#52):
  - limpeza de temporários com mais de 24 h e, sob pedido, da Lixeira (`Clear-SDTempFile`);
  - destravamento da fila de impressão (`Reset-SDPrintQueue`);
  - limpeza do cache DNS, renovação do IP e redefinição de Winsock/TCP-IP (`Clear-SDDnsCache`, `Update-SDIpLease`, `Reset-SDNetworkStack`);
  - início de serviço automático parado (`Start-SDStoppedService`);
  - reinício de dispositivo com erro, com classes críticas bloqueadas (`Restart-SDProblemDevice`);
  - DISM /RestoreHealth seguido de SFC /scannow (`Repair-SDWindowsSystem`).
- Sugestão de reparos a partir do diagnóstico (`Get-SDRepairSuggestion`), simulação antes de cada reparo (`-WhatIf`), confirmação digitando `SIM`, ponto de restauração (`Checkpoint-SDRestorePoint`), reabertura como administrador e registro em `logs\reparos.csv` (#52).
- Teste `Repair.Tests.ps1` na CI: todas as ações reais substituídas por um gravador, sem alterar o Windows (#52).
- Roteiro de validação manual dos reparos em `docs/VALIDACAO-REPAROS.md` (#52).

### Modificado

- Menu mostra se a sessão é de administrador e separa as opções somente leitura (1 a 13) do assistente de reparo (14) (#52).
- README, guia do cliente, SEGURANCA, SECURITY, ARQUITETURA, ROADMAP e `CLAUDE.md` atualizados para o novo escopo, com riscos e procedimentos de recuperação (#52).

### Corrigido

- A consulta de rede falhava quando `Get-NetIPConfiguration` lançava `Cannot convert the "System.Object[]" value ... to type CimInstance` (adaptadores duplicados ou virtuais; visto na CI do PR #55). `Get-SDNetworkInfo` passa a usar a consulta alternativa `Get-SDNetworkInfoFallback`, com o mesmo resultado (#56).

### Validação

- Todos os testes de `tests\` executados no Windows PowerShell 5.1 (Windows 10 Pro, build 19045) e na CI; os reparos foram testados com as ações reais substituídas por um gravador.
- Opção 14 executada como usuário comum: sugestão correta, simulação exibida e, com a confirmação recusada, nenhum arquivo apagado nem registro de reparo criado.
- Reparos que exigem administrador recusados sem elevação.

### Limitações

- **A execução real dos reparos, como administrador, ainda não foi validada.** Use o roteiro `docs/VALIDACAO-REPAROS.md` em um computador de teste antes de usar em clientes.
- "Redefinir Winsock e TCP/IP" pode apagar IP fixo, proxy e VPN; valide em máquina virtual.
- Ponto de restauração depende da Proteção do Sistema ativa e do limite do Windows de um ponto a cada 24 horas.
- Scripts continuam sem assinatura digital (Authenticode).

---

## [1.1.0] - 2026-12-05

### Adicionado

- Relatório consolidado da empresa (`Export-SDCompanyReport`, opção 13): reúne os diagnósticos de várias máquinas em um único HTML, com visão geral, pontos de atenção por máquina e recomendações agrupadas; vale o diagnóstico mais recente de cada máquina (#48).
- Recomendação em cada ponto de atenção (`Get-SDDiagnosticAlert` passa a retornar `Area`, `Mensagem` e `Recomendacao`) (#48).
- Empresa e identificação da máquina na opção 12 (`-Company` e `-Label` em `Get-SDDiagnosticSummary`), sem usar o nome do computador; a última empresa é lembrada na pasta de dados (#48).
- Diagnóstico salvo em `diagnostico-*.json` junto de cada relatório HTML, base do consolidado (`Get-SDSavedDiagnostic`) (#48).
- `Iniciar-SouzasDesk.cmd`: abre com dois cliques usando `-ExecutionPolicy Bypass` só no processo, limpa o `PSModulePath` herdado do PowerShell 7 e grava os dados na pasta `dados` ao lado da ferramenta (#48).
- `ConvertTo-SDPlainText`: remove acentos para o console; os textos têm uma única fonte, com acentos (#48).
- Teste `Atendimento.Tests.ps1` na CI (#48).

### Modificado

- Relatório HTML com acentos, rótulos e estados em português (ex.: "Em execução", "Saudável"), números com vírgula decimal e eventos, serviços e drivers na seção "Detalhes técnicos" (#48).
- Relatórios HTML movidos para o módulo `HtmlReport.psm1`; `Reporting.psm1` fica só com o JSON (#48).
- Retenção passa a incluir `diagnostico-*.json` e `empresa-*.html` (#48).
- ROADMAP: v1.1 (atendimento) incluída; reparos passam para v1.2, interface gráfica v1.3 e integrações v1.4 (#48).

### Corrigido

- O escape do HTML usava `WebUtility.HtmlEncode`, que no .NET Framework converte letras acentuadas em entidades numéricas; agora só `& < > " '` são escapados (#48).

### Validação

- Todos os testes de `tests\` executados no Windows PowerShell 5.1 (Windows 10 Pro, build 19045) e na CI.
- Pacote gerado com `New-SDPackage.ps1`, extraído em pasta temporária e executado pelo `Iniciar-SouzasDesk.cmd` com entradas simuladas: opção 12 em duas máquinas da mesma empresa e opção 13; todos os arquivos ficaram na pasta `dados`.

### Limitações

- Fluxo de atendimento ainda não validado em um atendimento real nem no Windows 11.
- `Get-SDDiagnosticAlert` passou a retornar objetos (antes, texto); integrações que liam o texto precisam usar `Mensagem`.
- Scripts continuam sem assinatura digital (Authenticode).

- DEVLOG e README registram a verificação do pacote v1.0.0 publicado: SHA256, atestado de procedência, conteúdo do zip e execução das opções 1 e 12 (#46).

---

## [1.0.0] - 2026-12-05

### Adicionado

- Diagnóstico de conectividade em etapas (adaptador, gateway, DNS, internet e HTTPS) com conclusão em linguagem simples (`Invoke-SDConnectivityCheck`).
- Teste de resolução DNS com tempo de resposta (`Test-SDDnsResolution`) e teste de porta TCP com tempo limite (`Test-SDTcpPort`).
- Consulta dos serviços-chave do Windows e dos serviços automáticos parados (`Get-SDServiceStatus`).
- Diagnóstico de impressoras: estado, offline e fila parada (`Get-SDPrinterInfo`).
- Dispositivos com problema no Gerenciador de Dispositivos e inventário de drivers, com drivers sem assinatura e mais antigos (`Get-SDDeviceProblem`, `Get-SDDriverSummary`).
- Espaço livre por volume com alerta abaixo de 10% e saúde dos discos físicos (`Get-SDStorageInfo`, `Get-SDDiskHealth`).
- Eventos críticos e de erro recentes dos logs System e Application, com resumo sem mensagens (`Get-SDRecentEvent`, `Get-SDEventSummary`).
- Diagnóstico completo com alertas (`Get-SDDiagnosticSummary`) e relatório HTML autocontido para o cliente (`Export-SDHtmlReport`), sem IP, nome do computador, usuário, nomes de impressora nem mensagens de eventos.
- Opções 5 a 12 no menu e parâmetro `-Technician` para identificar o responsável no relatório HTML.
- Retenção dos dados do próprio Souzas Desk: relatórios e logs arquivados com mais de 90 dias são removidos ao iniciar (`Clear-SDOldData`, parâmetro `-RetentionDays`, `0` desativa).
- Rotação do `acoes.csv` ao passar de 1 MB.
- Teste `Diagnostics.Tests.ps1` (#42), executado na CI: classificação com dados simulados, escape do HTML, alertas, retenção, rotação e consultas reais somente de leitura.
- Guia do cliente em `docs/GUIA-DO-CLIENTE.md`.

### Modificado

- Códigos de auditoria ampliados para as novas opções do menu.
- ROADMAP: a v0.2 planejada foi entregue como v1.0.0; as versões futuras passam a ser v1.1 (reparos), v1.2 (interface gráfica) e v1.3 (integrações) (#44).

### Validação

- Todos os testes de `tests\` executados no Windows PowerShell 5.1 (Windows 10 Pro, build 19045) e na CI.
- Menu executado com entradas simuladas (opções 7, 8, 10, 12, opção inválida e 0), com auditoria dos novos códigos.
- Relatório HTML real conferido sem o nome do computador e sem IPs locais.

### Limitações

- Validação em uma única configuração de Windows; Windows 11 e impressoras de rede ainda não testados.
- Serviços automáticos parados incluem serviços de início por gatilho: o número é indício, não defeito confirmado.
- Scripts continuam sem assinatura digital (Authenticode).
- A validação manual do pacote zip publicado ainda deve ser registrada.

---

## [0.1.4] - 2026-12-03

### Adicionado

- Atestado de procedência do pacote zip (`actions/attest`, SLSA via Sigstore), gerado e verificado com `gh attestation verify` no workflow de release antes de publicar (#36).
- Teste `Workflow.Tests.ps1`, executado em todo PR: permissões mínimas, escrita e `id-token` só no job de release, checkout sem credenciais persistidas, action de atestado fixada por SHA, ordem pacote → atestado → verificação → publicação e todos os testes chamados pela CI (#36).
- Instruções de verificação do atestado no README, na política de segurança e nas notas de cada release (#36).

### Corrigido

- `New-SDRelease.ps1` trocava a versão em frases históricas do README que continham "da vX.Y.Z "; a substituição do aviso de versão atual passa a usar o rótulo completo (#39).

### Validação

- Código do aplicativo (`src/` e `Start-SouzasDesk.ps1`) sem alterações desde a v0.1.3, validada manualmente em 2026-12-02; esta versão muda apenas o pipeline de release, os testes e a documentação.
- Atestado de procedência verificado pelo próprio workflow antes da publicação.

### Limitações

- Releases até a v0.1.3 não têm atestado de procedência.
- Scripts ainda não possuem assinatura digital (Authenticode).
- As actions `checkout` e `cache` seguem fixadas por tag de versão; apenas a action de atestado é fixada por SHA.

---

## [0.1.3] - 2026-12-02

### Adicionado

- `CLAUDE.md` com as regras do projeto e o processo de release para sessões com assistentes de IA (#26).
- Seção `[Não lançado]` no topo do CHANGELOG, preenchida a cada PR e convertida na entrada da versão pelo `New-SDRelease.ps1`.
- Script `build/New-SDRelease.ps1`: prepara os arquivos de uma nova versão (manifesto, README, CHANGELOG e ROADMAP), valida tudo antes de gravar, suporta `-WhatIf` e roda os testes (#30).
- Teste `Release.Tests.ps1`, executado na CI de todo PR, sobre cópias temporárias do repositório (#30).

### Modificado

- Entradas do CHANGELOG, seção de testes do README, ROADMAP e DEVLOG passam a usar acentuação, como o restante da documentação (#32).
- `CLAUDE.md`: merge autorizado quando CI e testes locais estiverem aprovados; tags, releases, exclusões e configurações continuam exigindo autorização (#32).

### Corrigido

- Notas de release sem linhas em branco extras no início, no fim e antes das seções fixas (#28).
- Notas de release recusam entradas só com títulos de seção ou com o marcador `- TODO` (#28).

### Validação

- Pacote validado manualmente em Windows 10 Pro, build 19045: SHA256, opções 1 a 4, relatórios e logs em `%LOCALAPPDATA%\SouzasDesk`, ausência de usuário e nome do computador no JSON, e `-DataFolder`.

### Limitações

- Scripts ainda não possuem assinatura digital (Authenticode). Atestado de procedência do pacote planejado para a v0.1.4 (#36).
- Validação manual realizada em uma configuração de Windows.

---

## [0.1.2] - 2026-12-02

### Adicionado

- Manifesto `src/SouzasDesk.psd1` como fonte única da versão (#15).
- Módulo `AppInfo.psm1` com `Get-SDVersion` e `Get-SDDefaultDataFolder`.
- Parâmetro `-DataFolder` em `Start-SouzasDesk.ps1`.
- Linha "Dados locais" no menu, indicando onde relatórios e logs são gravados.
- Script `build/New-SDPackage.ps1` para gerar o pacote zip e o SHA256 (#17).
- Workflow `release.yml`: publica a release ao enviar uma tag `vX.Y.Z`, após o CI.
- Teste `Version.Tests.ps1`: valida o manifesto e a sincronização da versão com README, CHANGELOG e ROADMAP.
- Instruções de download, verificação SHA256 e `Unblock-File` no README.
- Licença GNU GPLv3 (`GPL-3.0-only`) no arquivo `LICENSE`, com termos adicionais da Seção 7 no `NOTICE`: atribuição visível `By Souzas Dev` (7b), identificação de versões modificadas (7c) e nomes/marca (7e) (#11).
- Função `Get-SDLegalNotice` e avisos legais (autoria, licença e ausência de garantia) no rodapé do menu.
- Cabeçalhos `SPDX-License-Identifier` e copyright nos scripts e módulos.
- Teste `License.Tests.ps1` e verificação de `LICENSE`/`NOTICE` dentro do pacote no CI.

### Modificado

- Relatórios e logs passam a ser gravados em `%LOCALAPPDATA%\SouzasDesk`, fora da pasta do código (#16).
- O menu e o relatório JSON leem a versão do manifesto em vez de valores fixos.
- `MenuAction.psm1` e `Reporting.psm1` importam explicitamente os módulos de que dependem.
- O teste de fumaça usa pasta temporária e não grava mais em `data/` no repositório.
- O CI pode ser reutilizado pelo workflow de release e também valida o empacotamento.
- PSScriptAnalyzer passa a analisar também o manifesto e o script de build.
- CI: cache do PSScriptAnalyzer com verificação de versão e assinatura digital, limite de 4 min com nova tentativa na instalação e cancelamento de execuções antigas do mesmo PR.

### Corrigido

- Workflow de release: a extração das notas do CHANGELOG não encontrava a versão porque `-like` trata `[X.Y.Z]` como curinga. A lógica foi movida para `build/Get-SDReleaseNotes.ps1`, com comparação literal, e passou a ser testada em todo PR por `ReleaseNotes.Tests.ps1` (#24).

### Migração

- Arquivos gerados por versões anteriores em `data\` (na pasta do projeto) não são movidos automaticamente. Copie-os para `%LOCALAPPDATA%\SouzasDesk` se quiser mantê-los juntos.

### Limitações

- Scripts ainda não possuem assinatura digital (Authenticode).

---

## [0.1.1] - 2026-11-19

### Adicionado

- Testes automatizados de execução e auditoria.
- Teste de integração com gravação real de CSV.
- Testes de validação de entradas e falhas de armazenamento.
- PSScriptAnalyzer 1.25.0 integrado ao GitHub Actions.
- Crédito "By Souzas Dev" no menu principal.
- Arquivo NOTICE para registrar a autoria original.

### Corrigido

- Separação entre erros de diagnóstico e falhas de auditoria.
- Validação de destinos IPv4, IPv6 e hostnames.
- Rejeição de relatórios sem o campo essencial Sistema.
- Tratamento de falhas de gravação de arquivos.
- Formatação UTF-8 do workflow de CI.

### Validação

- Testes automatizados aprovados no Windows PowerShell 5.1.
- Menu e opções 1 a 4 testados no Windows 10 Pro, build 19045.
- Teste de ping com resposta ICMP confirmada.
- Exportação JSON verificada.
- Auditoria CSV validada com status OK nas quatro ações.

### Limitações

- Validação manual realizada em uma configuração de Windows.
- Aplicativo ainda sem interface gráfica ou reparos automáticos.
- Licenciamento de redistribuição ainda em definição (Issue #11).

---

## [0.1.0] - 2026-11-19

### Adicionado

- Menu interativo para Windows PowerShell 5.1.
- Módulo de diagnóstico do sistema operacional.
- Consulta de processador, memória, versão do Windows e tempo de atividade.
- Consulta de interfaces IPv4, gateway e DNS.
- Teste de conectividade ICMP para destino informado.
- Exportação de relatórios técnicos em JSON.
- Registro local simplificado das operações em CSV.
- Teste básico de integração e sintaxe.
- Documentação inicial de arquitetura, segurança e utilização.

### Segurança

- Execução sem necessidade de privilégios administrativos.
- Diagnósticos sem alterações nas configurações do Windows.
- Exclusão da pasta `data/` do versionamento Git.
- Relatórios com omissão de identificadores diretos de rede e usuário.
- Ausência de telemetria ou envio automático de relatórios.

### Limitações

- Não executa reparos, manutenção corretiva ou mudanças no sistema.
- Não possui execução remota.
- Não possui integração com Intune ou serviços de nuvem.
- A validação funcional completa no Windows ainda precisa ser documentada.

---

## Controle de versões

O histórico de desenvolvimento pode ser consultado em:

- [Diário de desenvolvimento](docs/DEVLOG.md)
- [Roadmap](docs/ROADMAP.md)
- [Histórico de commits](https://github.com/Souzas-Dev/souzas-desk/commits/main)

> As próximas versões serão registradas aqui após a implementação das respectivas alterações.
