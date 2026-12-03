# Arquitetura do Souzas Desk

Documentação técnica da arquitetura modular do **Souzas Desk** (atualizada na v0.1.2).

## 1. Visão geral

O Souzas Desk é uma aplicação de terminal desenvolvida em Windows PowerShell para executar diagnósticos locais em computadores Windows.

A arquitetura separa a interface, as consultas de sistema e rede, a geração de relatórios e o registro de auditoria.

**Princípio central:** cada módulo deve possuir uma responsabilidade bem definida.

## 2. Organização do projeto

```text
souzas-desk/
|
|-- Start-SouzasDesk.ps1
|
|-- src/
|   |-- SouzasDesk.psd1
|   `-- Modules/
|       |-- AppInfo.psm1
|       |-- SystemInfo.psm1
|       |-- NetworkInfo.psm1
|       |-- Reporting.psm1
|       |-- Audit.psm1
|       `-- MenuAction.psm1
|
|-- build/
|   |-- New-SDPackage.ps1
|   |-- Get-SDReleaseNotes.ps1
|   `-- New-SDRelease.ps1
|
|-- tests/
|   |-- Action.Tests.ps1
|   |-- Audit.Integration.Tests.ps1
|   |-- License.Tests.ps1
|   |-- Lint.Tests.ps1
|   |-- Release.Tests.ps1
|   |-- ReleaseNotes.Tests.ps1
|   |-- Resilience.Tests.ps1
|   |-- Smoke.Tests.ps1
|   |-- Version.Tests.ps1
|   `-- Workflow.Tests.ps1
|
|-- docs/
|   |-- ARQUITETURA.md
|   |-- DEVLOG.md
|   |-- GIT-GITHUB.md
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
| `Start-SouzasDesk.ps1` | Exibir menu, receber `-DataFolder` e coordenar ações |
| `SouzasDesk.psd1` | Manifesto: versão (`ModuleVersion`), módulos e funções exportadas |
| `AppInfo.psm1` | Informar versão e pasta de dados padrão |
| `SystemInfo.psm1` | Consultar sistema, CPU e memória |
| `NetworkInfo.psm1` | Consultar rede e testar conectividade |
| `Reporting.psm1` | Produzir relatório JSON |
| `Audit.psm1` | Registrar eventos locais |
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

### Test-SDConnectivity

Recebe um destino e executa um teste ICMP.

A ausência de resposta ao ping não comprova, isoladamente, falta de conectividade.

### Export-SDReport

Recebe informações de sistema e rede e cria um relatório JSON resumido.

O relatório omite IP, gateway, DNS, hostname, usuário e identificadores de interface.

### Write-SDAuditEvent

Registra data/hora, código da ação e status em arquivo CSV.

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
|   `-- relatorio-*.json
`-- logs\
    `-- acoes.csv
```

Os dados ficam fora da pasta do código. O `.gitignore` mantém `data/` (usada até a v0.1.1) e `dist/` (pacotes gerados) fora do versionamento.

Esses arquivos não devem ser publicados sem revisão.

## 8. Limitações arquiteturais

- Os módulos dependem de recursos disponíveis no Windows.
- Os testes usam scripts próprios; ainda não há Pester com mocks das consultas do Windows.
- Os logs ainda não possuem rotação ou retenção automática.
- Não existem interface gráfica ou execução remota.

## 8.1 Versionamento e distribuição

- A versão é alterada somente em `ModuleVersion` (`src/SouzasDesk.psd1`), de preferência com `build/New-SDRelease.ps1`, que atualiza também README, CHANGELOG e ROADMAP.
- `tests/Version.Tests.ps1` falha se README, CHANGELOG ou ROADMAP não acompanharem o manifesto, ou se houver versão fixa no código.
- Uma tag `vX.Y.Z` dispara `.github/workflows/release.yml`, que reutiliza o CI, confere a tag, gera o zip com SHA256, gera e verifica o atestado de procedência (`actions/attest`, fixada por SHA) e só então publica.
- Somente o job de release tem permissões de escrita (`contents`, `id-token`, `attestations`); o restante usa `contents: read`. `tests/Workflow.Tests.ps1` confere esses controles em todo PR.

## 9. Evolução prevista

As próximas etapas incluem testes mais robustos, melhorias de tratamento de erros, novos módulos de diagnóstico e uma possível interface gráfica.

Consulte o [roadmap](ROADMAP.md).