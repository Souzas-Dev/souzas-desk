# Arquitetura do Souzas Desk

Documentação técnica da arquitetura modular do **Souzas Desk** (atualizada na v1.2.0).

## 1. Visão geral

O Souzas Desk é uma aplicação de terminal desenvolvida em Windows PowerShell para executar diagnósticos locais em computadores Windows.

A arquitetura separa a interface, as consultas de sistema e rede, a geração de relatórios e o registro de auditoria.

**Princípio central:** cada módulo deve possuir uma responsabilidade bem definida.

## 2. Organização do projeto

```text
souzas-desk/
|
|-- Start-SouzasDesk.ps1
|-- Iniciar-SouzasDesk.cmd
|
|-- src/
|   |-- SouzasDesk.psd1
|   `-- Modules/
|       |-- AppInfo.psm1
|       |-- SystemInfo.psm1
|       |-- NetworkInfo.psm1
|       |-- StorageInfo.psm1
|       |-- ServiceInfo.psm1
|       |-- PrinterInfo.psm1
|       |-- DriverInfo.psm1
|       |-- EventInfo.psm1
|       |-- DiagnosticSummary.psm1
|       |-- Reporting.psm1
|       |-- HtmlReport.psm1
|       |-- Audit.psm1
|       |-- DataRetention.psm1
|       |-- Repair.psm1
|       `-- MenuAction.psm1
|
|-- build/
|   |-- New-SDPackage.ps1
|   |-- Get-SDReleaseNotes.ps1
|   `-- New-SDRelease.ps1
|
|-- tests/
|   |-- Action.Tests.ps1
|   |-- Atendimento.Tests.ps1
|   |-- Audit.Integration.Tests.ps1
|   |-- Diagnostics.Tests.ps1
|   |-- License.Tests.ps1
|   |-- Lint.Tests.ps1
|   |-- Release.Tests.ps1
|   |-- ReleaseNotes.Tests.ps1
|   |-- Repair.Tests.ps1
|   |-- Resilience.Tests.ps1
|   |-- Smoke.Tests.ps1
|   |-- Version.Tests.ps1
|   `-- Workflow.Tests.ps1
|
|-- docs/
|   |-- ARQUITETURA.md
|   |-- DEVLOG.md
|   |-- GIT-GITHUB.md
|   |-- GUIA-DO-CLIENTE.md
|   |-- INICIANTES.md
|   |-- ROADMAP.md
|   `-- SEGURANCA.md
|
|-- CHANGELOG.md
|-- NOTICE
|-- README.md
`-- .gitignore
```

## 3. Fluxo de execução

```text
             Usuário
                |
                v
     Start-SouzasDesk.ps1
                |
   Importa src/SouzasDesk.psd1
                |
         Menu interativo
                |
        +-------+--------+
        |                |
        v                v
   SystemInfo        NetworkInfo
        |                |
        +-------+--------+
                |
                v
            Reporting
                |
                v
       Relatório JSON local

   MenuAction executa cada opção
   e Audit registra o resultado
          em arquivo CSV
```

O menu principal importa o manifesto, que carrega todos os módulos, e coordena as operações.

## 4. Responsabilidades

| Componente | Responsabilidade |
|---|---|
| `Start-SouzasDesk.ps1` | Exibir menu, receber `-DataFolder` e coordenar ações; remover acentos do que vai ao console |
| `Iniciar-SouzasDesk.cmd` | Abrir o menu com dois cliques (`-ExecutionPolicy Bypass` só no processo, `PSModulePath` limpo), com dados na pasta `dados` ao lado |
| `SouzasDesk.psd1` | Manifesto: versão (`ModuleVersion`), módulos e funções exportadas |
| `AppInfo.psm1` | Informar versão e pasta de dados padrão |
| `SystemInfo.psm1` | Consultar sistema, CPU e memória |
| `NetworkInfo.psm1` | Consultar rede, testar ping, DNS, porta TCP e conectividade em etapas |
| `StorageInfo.psm1` | Espaço livre por volume e saúde dos discos físicos |
| `ServiceInfo.psm1` | Estado dos serviços-chave e serviços automáticos parados |
| `PrinterInfo.psm1` | Impressoras, estado, offline e fila |
| `DriverInfo.psm1` | Dispositivos com erro e inventário de drivers |
| `EventInfo.psm1` | Eventos críticos e de erro recentes e resumo sem mensagens |
| `DiagnosticSummary.psm1` | Executar todos os diagnósticos isoladamente e gerar alertas |
| `Reporting.psm1` | Produzir o relatório JSON resumido (opção 4) |
| `HtmlReport.psm1` | Relatório HTML por máquina, diagnóstico JSON e relatório consolidado da empresa |
| `Audit.psm1` | Registrar eventos locais, com rotação do CSV |
| `DataRetention.psm1` | Remover relatórios e logs arquivados antigos do próprio Souzas Desk |
| `Repair.psm1` | Assistente de reparo: catálogo, sugestões, simulação, ponto de restauração, reparos e registro. **Único módulo que altera o Windows** |
| `MenuAction.psm1` | Executar uma ação e registrar o status, separando erros de diagnóstico e de auditoria |
| `New-SDPackage.ps1` | Gerar o pacote zip e o SHA256 da versão |
| `Get-SDReleaseNotes.ps1` | Extrair do CHANGELOG as notas da release da versão, recusando entradas vazias ou com `- TODO` |
| `New-SDRelease.ps1` | Preparar os arquivos de uma nova versão (manifesto, README, CHANGELOG e ROADMAP), sem operações Git |
| `tests/*.Tests.ps1` | Verificar ações, auditoria, resiliência, versão, licença, notas e preparação de release, segurança dos workflows, sintaxe e lint |

## 5. Contratos das funções

### Get-SDVersion

Retorna a versão definida em `ModuleVersion` do manifesto. É a única fonte de versão do projeto.

### Get-SDDefaultDataFolder

Retorna `%LOCALAPPDATA%\SouzasDesk`, pasta padrão de relatórios e logs.

### Get-SDSystemInfo

Retorna um objeto PowerShell contendo:

- Nome e versão do Windows.
- Número de build e arquitetura.
- Processador.
- Memória física em GB.
- Tempo de atividade em horas.

### Get-SDNetworkInfo

Consulta as interfaces de rede ativas com IPv4.

Retorna interface, IPv4, gateway e servidores DNS.

Usa `Get-NetIPConfiguration`. Em alguns ambientes (adaptadores duplicados ou virtuais, VPN, Hyper-V; visto também no runner do GitHub) esse cmdlet lança `Cannot convert the "System.Object[]" value ... to type CimInstance`. Nesse caso, `Get-SDNetworkInfoFallback` monta o mesmo resultado com `Get-NetAdapter`, `Get-NetIPAddress`, `Get-NetRoute` e `Get-DnsClientServerAddress`, por interface. `Resilience.Tests.ps1` compara os dois caminhos e simula a falha.

### Test-SDConnectivity

Recebe um destino e executa um teste ICMP.

A ausência de resposta ao ping não comprova, isoladamente, falta de conectividade.

### Export-SDReport

Recebe informações de sistema e rede e cria um relatório JSON resumido.

O relatório omite IP, gateway, DNS, hostname, usuário e identificadores de interface.

### Invoke-SDConnectivityCheck e Resolve-SDConnectivityVerdict

Executa cinco etapas (adaptador, gateway, DNS, internet por ICMP e HTTPS por TCP 443) e devolve as etapas com `OK`, `FALHA` ou `IGNORADO`. A conclusão vem de `Resolve-SDConnectivityVerdict`, uma função pura testada com dados simulados. A saída não mostra o IP do gateway.

### Get-SDStorageInfo, Get-SDServiceStatus, Get-SDPrinterInfo, Get-SDDeviceProblem, Get-SDRecentEvent

Consultas de leitura via CIM e `Get-WinEvent`. Cada uma converte o dado bruto em objeto com uma coluna `Situacao` por meio de uma função interna `ConvertTo-SD*`, testada no escopo do módulo com objetos simulados. Assim a regra de classificação não depende do estado da máquina de teste.

### Get-SDDiagnosticSummary e Get-SDDiagnosticAlert

Executa todas as seções de forma isolada: a falha de uma fica em `Erros` e não interrompe as demais. O resumo é seguro para relatório (sem IP, nome do computador, usuário, nomes de impressora nem mensagens de eventos). `Get-SDDiagnosticAlert` transforma o resumo em uma lista de pontos de atenção.

### Export-SDHtmlReport

Gera `reports\relatorio-*.html` autocontido (CSS embutido, sem scripts, com `Content-Security-Policy`) e `reports\diagnostico-*.json` com o mesmo resumo. Todo texto é escapado (`& < > " '`), o que impede que um nome de dispositivo ou um rótulo injete HTML. Os nomes de propriedade continuam técnicos; rótulos e estados em português são aplicados só na apresentação. Inclui os avisos legais com `By Souzas Dev`.

### Get-SDSavedDiagnostic e Export-SDCompanyReport

`Get-SDSavedDiagnostic` lê os `diagnostico-*.json` e ignora, com aviso, arquivos inválidos. `Export-SDCompanyReport` filtra pela empresa (sem diferenciar maiúsculas), mantém o diagnóstico mais recente de cada rótulo e gera `reports\empresa-<nome>-*.html` com visão geral, pontos de atenção por máquina e recomendações agrupadas.

### ConvertTo-SDPlainText

Remove acentos (normalização Unicode) para o console do PS 5.1. Os textos têm uma única fonte, com acentos.

### Assistente de reparo (Repair.psm1)

- `Get-SDRepairCatalog`: os 8 reparos com risco, administrador, ponto de restauração, reinício e tempo.
- `Get-SDRepairSuggestion`: lógica pura que liga cada ponto de atenção do diagnóstico a um reparo.
- `Invoke-SDRepair`: confere administrador e alvo, executa o reparo e grava `logs\reparos.csv` (exceto em simulação).
- Reparos (`Clear-SDTempFile`, `Reset-SDPrintQueue`, `Clear-SDDnsCache`, `Update-SDIpLease`, `Reset-SDNetworkStack`, `Start-SDStoppedService`, `Restart-SDProblemDevice`, `Repair-SDWindowsSystem`): todos com `SupportsShouldProcess` (`-WhatIf`) e retorno padrão (`Reparo`, `Alvo`, `Resultado`, `Detalhe`, `ReiniciarNecessario`).
- `Checkpoint-SDRestorePoint`: ponto de restauração; trata Proteção do Sistema desativada e o limite de um ponto a cada 24 horas.
- **Ponto único de efeito colateral:** toda ação que altera o sistema passa por `$script:Runner` (scriptblocks para processos nativos, arquivos, serviços, DNS, dispositivos, Lixeira e ponto de restauração). Os testes trocam o `Runner` por um gravador e a checagem de administrador por um valor simulado.
- A confirmação (`SIM`) e o ponto de restauração são conduzidos pelo menu, que mostra a simulação antes.

### Clear-SDOldData

Remove apenas arquivos com o padrão de nome do Souzas Desk (`relatorio-*.json|html`, `diagnostico-*.json`, `empresa-*.html` e `acoes-*.csv` arquivados) mais antigos que `-RetentionDays`. Suporta `-WhatIf`. Nunca remove o `acoes.csv` atual nem arquivos de outros programas.

### Write-SDAuditEvent

Registra data/hora, código da ação e status em arquivo CSV. Ao passar de 1 MB, o arquivo é arquivado como `acoes-AAAAMMDD-HHMMSS.csv`.

### Invoke-SDAction

Executa o bloco de diagnóstico, define o status `OK` ou `ERRO` e registra a auditoria em etapa separada. Uma falha ao gravar o log gera apenas um aviso.

## 6. Padrões de desenvolvimento

- Funções com verbos descritivos do PowerShell.
- Prefixo `SD` para identificar funções do projeto.
- Módulos separados por responsabilidade.
- Retorno de objetos estruturados com `PSCustomObject`.
- Formatação de resultados preferencialmente na interface.
- Tratamento de erros com `try/catch`.
- Operações de diagnóstico sem elevação de privilégios.

## 7. Persistência de dados

Arquivos gerados localmente, por padrão em `%LOCALAPPDATA%\SouzasDesk` (ou na pasta indicada em `-DataFolder`):

```text
%LOCALAPPDATA%\SouzasDesk\
|-- reports\
|   |-- relatorio-*.json
|   |-- relatorio-*.html
|   |-- diagnostico-*.json
|   `-- empresa-*.html
`-- logs\
    |-- acoes.csv
    |-- acoes-*.csv   (arquivados pela rotacao)
    `-- reparos.csv   (assistente de reparo)
```

Os dados ficam fora da pasta do código. O `.gitignore` mantém `data/` (usada até a v0.1.1) e `dist/` (pacotes gerados) fora do versionamento.

Esses arquivos não devem ser publicados sem revisão.

## 8. Limitações arquiteturais

- Os módulos dependem de recursos disponíveis no Windows.
- Os testes usam scripts próprios; ainda não há Pester com mocks das consultas do Windows.
- Não existem interface gráfica ou execução remota.

## 8.1 Versionamento e distribuição

- A versão é alterada somente em `ModuleVersion` (`src/SouzasDesk.psd1`), de preferência com `build/New-SDRelease.ps1`, que atualiza também README, CHANGELOG e ROADMAP.
- `tests/Version.Tests.ps1` falha se README, CHANGELOG ou ROADMAP não acompanharem o manifesto, ou se houver versão fixa no código.
- Uma tag `vX.Y.Z` dispara `.github/workflows/release.yml`, que reutiliza o CI, confere a tag, gera o zip com SHA256, gera e verifica o atestado de procedência (`actions/attest`, fixada por SHA) e só então publica.
- Somente o job de release tem permissões de escrita (`contents`, `id-token`, `attestations`); o restante usa `contents: read`. `tests/Workflow.Tests.ps1` confere esses controles em todo PR.

## 9. Evolução prevista

As próximas etapas incluem testes mais robustos, melhorias de tratamento de erros, novos módulos de diagnóstico e uma possível interface gráfica.

Consulte o [roadmap](ROADMAP.md).