<div align="center">

# 🖥️ Souzas Desk

### Windows Support Toolkit

**Diagnóstico, automação e suporte técnico para ambientes Windows com PowerShell.**

![Version](https://img.shields.io/badge/Version-1.2.0-blue)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows)
![Status](https://img.shields.io/badge/Status-Est%C3%A1vel-brightgreen)
![License](https://img.shields.io/badge/License-GPLv3-green)
[![CI](https://github.com/Souzas-Dev/souzas-desk/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Souzas-Dev/souzas-desk/actions/workflows/ci.yml)

**By Souzas Dev**

[Documentação](docs/INICIANTES.md) •
[Arquitetura](docs/ARQUITETURA.md) •
[Segurança](docs/SEGURANCA.md) •
[Roadmap](docs/ROADMAP.md)

</div>

---

## 📌 Sobre o projeto

O **Souzas Desk** é uma ferramenta modular de suporte técnico desenvolvida em PowerShell para facilitar o diagnóstico de computadores Windows.

O projeto busca reunir rotinas de análise, diagnóstico e, futuramente, manutenção em uma interface de terminal organizada, acessível e documentada.

Seu desenvolvimento também tem caráter educacional, permitindo estudar PowerShell, sistemas operacionais, redes, automação e boas práticas de engenharia de software.

### Objetivos

- Facilitar diagnósticos técnicos em Windows.
- Automatizar consultas repetitivas.
- Padronizar a coleta de informações.
- Gerar relatórios técnicos estruturados.
- Manter registros locais das operações.
- Evoluir para uma plataforma modular de suporte.

> **Versão atual:** a v1.2.0 traz diagnóstico, relatórios para o cliente e o **assistente de reparo controlado** (opção 14). As opções 1 a 13 são somente leitura; a opção 14 altera o Windows apenas depois da simulação e da confirmação digitando `SIM`.

---

## ⚙️ Funcionalidades

| Módulo | Descrição | Disponibilidade |
|---|---|---|
| Sistema | Informações do Windows, CPU, RAM e uptime | ✅ v0.1 |
| Rede | Interfaces IPv4, gateway e DNS | ✅ v0.1 |
| Conectividade | Testes ICMP (ping) | ✅ v0.1 |
| Relatórios | Exportação local em JSON | ✅ v0.1 |
| Auditoria | Registro de operações em CSV, com rotação e retenção | ✅ v0.1 |
| Conectividade em etapas | Adaptador, gateway, DNS, internet e HTTPS, com conclusão | ✅ v1.0 |
| DNS | Resolução de nomes e tempo de resposta | ✅ v1.0 |
| Serviços | Serviços-chave e automáticos parados | ✅ v1.0 |
| Impressoras | Estado, offline e fila parada | ✅ v1.0 |
| Drivers | Dispositivos com problema e inventário de drivers | ✅ v1.0 |
| Armazenamento | Espaço livre por volume e saúde dos discos | ✅ v1.0 |
| Eventos | Erros e eventos críticos recentes | ✅ v1.0 |
| Relatório HTML | Diagnóstico completo com alertas, pronto para o cliente | ✅ v1.0 |
| Recomendações | "O que fazer" em cada ponto de atenção, em português | ✅ v1.1 |
| Relatório da empresa | Consolidado de várias máquinas em um único HTML | ✅ v1.1 |
| Iniciador `.cmd` | Abre com dois cliques e grava ao lado da ferramenta (pendrive) | ✅ v1.1 |
| Reparos | Limpeza, fila de impressão, rede, serviços, dispositivos e arquivos do Windows, com simulação e confirmação | ✅ v1.2 |
| Interface gráfica | Aplicativo desktop para Windows | 🔜 Planejado |

---

## 💻 Tecnologias

- **PowerShell 5.1:** linguagem principal.
- **Windows Management Instrumentation (CIM):** consultas de hardware e sistema.
- **NetTCPIP:** informações de rede.
- **JSON:** exportação de relatórios.
- **CSV:** histórico de ações.
- **Git e GitHub:** versionamento e documentação.

---

## 🚀 Instalação e execução

### Pré-requisitos

- Windows 10 ou Windows 11.
- Windows PowerShell 5.1.
- Conta de usuário comum, sem necessidade de administrador.
- Git, somente se optar por clonar o repositório.

### Opção A — Baixar a release (recomendado)

1. Acesse a [página de releases](https://github.com/Souzas-Dev/souzas-desk/releases/latest) e baixe `SouzasDesk-vX.Y.Z.zip` e `SouzasDesk-vX.Y.Z.zip.sha256`.
2. Confira a integridade do pacote. Os dois valores exibidos devem ser idênticos:

```powershell
(Get-FileHash .\SouzasDesk-v1.2.0.zip -Algorithm SHA256).Hash.ToLower()
Get-Content .\SouzasDesk-v1.2.0.zip.sha256
```

   A partir da v0.1.4, confirme também que o zip foi gerado pelo workflow oficial deste repositório (atestado de procedência). Requer o [GitHub CLI](https://cli.github.com/) autenticado; a saída deve terminar com `Verification succeeded!`:

```powershell
gh attestation verify .\SouzasDesk-v1.2.0.zip --repo Souzas-Dev/souzas-desk
```

3. Desbloqueie o zip e extraia:

```powershell
Unblock-File .\SouzasDesk-v1.2.0.zip
Expand-Archive .\SouzasDesk-v1.2.0.zip -DestinationPath .\SouzasDesk
cd .\SouzasDesk
```

> Arquivos baixados da internet recebem a marca *Mark-of-the-Web*. Com a política `RemoteSigned`, o Windows bloqueia scripts não assinados com essa marca. O `Unblock-File` remove a marca somente do arquivo indicado; execute-o apenas depois de conferir o SHA256 (e o atestado, quando disponível) e revisar o conteúdo.

### Opção B — Clonar o repositório

```powershell
git clone https://github.com/Souzas-Dev/souzas-desk.git
cd souzas-desk
```

### Conferir o PowerShell

```powershell
$PSVersionTable.PSVersion
Get-ExecutionPolicy -List
```

### Iniciar a ferramenta

Com dois cliques em **`Iniciar-SouzasDesk.cmd`**. O iniciador abre o Windows PowerShell 5.1 com `-ExecutionPolicy Bypass` **somente para aquele processo** (não altera a política do Windows; políticas definidas por Group Policy continuam valendo) e grava relatórios e logs na pasta `dados` ao lado da ferramenta. Assim, usado em pendrive, nada fica no computador atendido.

Pelo terminal:

```powershell
.\Start-SouzasDesk.ps1
```

Para gravar relatórios e logs em outra pasta:

```powershell
.\Start-SouzasDesk.ps1 -DataFolder 'D:\Suporte\SouzasDesk'
```

Para identificar o técnico ou a empresa no relatório HTML e ajustar a retenção (padrão: 90 dias; `0` desativa):

```powershell
.\Start-SouzasDesk.ps1 -Technician 'Sua Empresa' -RetentionDays 30
```

O passo a passo para quem vai usar a ferramenta no dia a dia está no [guia do cliente](docs/GUIA-DO-CLIENTE.md).

Se a política de execução impedir o script, consulte o [guia de iniciantes](docs/INICIANTES.md). Não contorne políticas de segurança de computadores gerenciados.

---

## 🧭 Interface de terminal

```text
================================================
            SOUZAS DESK | v1.2.0
          Windows Support Toolkit
                By Souzas Dev
================================================

  [1]  Informacoes do sistema
  [2]  Configuracao de rede
  [3]  Teste de conectividade (ping)
  [4]  Exportar relatorio JSON (sem IP/usuario)
  [5]  Diagnostico de conectividade em etapas
  [6]  Teste de resolucao DNS
  [7]  Servicos do Windows
  [8]  Impressoras
  [9]  Drivers e dispositivos
  [10] Armazenamento
  [11] Eventos criticos recentes
  [12] Diagnostico completo + relatorio HTML
  [13] Relatorio consolidado da empresa
  [14] Assistente de reparo (ALTERA o Windows)
  [0]  Sair

------------------------------------------------
Opcoes 1 a 13: somente leitura. Opcao 14: reparos com confirmacao.
Dados locais: %LOCALAPPDATA%\SouzasDesk
------------------------------------------------
By Souzas Dev | Copyright (C) 2026 Eduardo Souza
Software livre sob a GNU GPLv3 com termos adicionais.
SEM QUALQUER GARANTIA. Veja os arquivos LICENSE e NOTICE.

Escolha uma opcao:
```

O menu centraliza as consultas e permite retornar à tela principal após cada diagnóstico.

---

## 🏗️ Arquitetura

O projeto utiliza uma arquitetura modular, separando interface, consultas, relatórios e auditoria.

```text
souzas-desk/
|
|-- Start-SouzasDesk.ps1
|-- Iniciar-SouzasDesk.cmd    (abre com dois cliques; dados ao lado da ferramenta)
|
|-- src/
|   |-- SouzasDesk.psd1        (manifesto: fonte unica da versao)
|   `-- Modules/
|       |-- AppInfo.psm1
|       |-- SystemInfo.psm1
|       |-- NetworkInfo.psm1       (rede, DNS, conectividade em etapas)
|       |-- StorageInfo.psm1
|       |-- ServiceInfo.psm1
|       |-- PrinterInfo.psm1
|       |-- DriverInfo.psm1
|       |-- EventInfo.psm1
|       |-- DiagnosticSummary.psm1 (diagnostico completo + alertas)
|       |-- Reporting.psm1         (JSON)
|       |-- HtmlReport.psm1        (HTML por maquina e da empresa)
|       |-- Audit.psm1
|       |-- DataRetention.psm1
|       |-- Repair.psm1            (assistente de reparo: unico modulo que altera o Windows)
|       `-- MenuAction.psm1
|
|-- build/
|   |-- New-SDPackage.ps1      (gera zip + SHA256)
|   |-- Get-SDReleaseNotes.ps1 (notas da release a partir do CHANGELOG)
|   `-- New-SDRelease.ps1      (prepara os arquivos de uma nova versao)
|
|-- tests/
|   |-- Smoke.Tests.ps1
|   |-- Diagnostics.Tests.ps1
|   |-- Atendimento.Tests.ps1
|   |-- Repair.Tests.ps1
|   |-- Action.Tests.ps1
|   |-- Audit.Integration.Tests.ps1
|   |-- Resilience.Tests.ps1
|   |-- Version.Tests.ps1
|   |-- License.Tests.ps1
|   |-- ReleaseNotes.Tests.ps1
|   |-- Release.Tests.ps1
|   |-- Workflow.Tests.ps1
|   `-- Lint.Tests.ps1
|
|-- docs/
|   |-- INICIANTES.md
|   |-- GUIA-DO-CLIENTE.md
|   |-- ARQUITETURA.md
|   |-- SEGURANCA.md
|   |-- ROADMAP.md
|   |-- DEVLOG.md
|   `-- GIT-GITHUB.md
|
|-- CHANGELOG.md
|-- LICENSE                    (GNU GPLv3)
|-- NOTICE                     (autoria e termos adicionais)
|-- .gitignore
`-- README.md
```

Cada módulo possui uma responsabilidade específica, facilitando manutenção, testes e expansão da ferramenta. O manifesto `src/SouzasDesk.psd1` carrega todos os módulos e define a versão exibida no menu e gravada nos relatórios.

---

## 🧪 Testes

O Souzas Desk possui testes automatizados para Windows PowerShell 5.1.

```powershell
.\tests\Action.Tests.ps1
.\tests\Audit.Integration.Tests.ps1
.\tests\Resilience.Tests.ps1
.\tests\Smoke.Tests.ps1
.\tests\Diagnostics.Tests.ps1
.\tests\Atendimento.Tests.ps1
.\tests\Repair.Tests.ps1
.\tests\Version.Tests.ps1
.\tests\License.Tests.ps1
.\tests\ReleaseNotes.Tests.ps1
.\tests\Release.Tests.ps1
.\tests\Workflow.Tests.ps1
.\tests\Lint.Tests.ps1
```

O teste de lint requer PSScriptAnalyzer 1.25.0.

Os testes verificam a execução das ações, a auditoria CSV real,
a classificação dos diagnósticos com dados simulados, o escape e a
privacidade do relatório HTML, a retenção e a rotação dos logs,
a validação de entradas, falhas de armazenamento, sintaxe,
qualidade estática do PowerShell, a extração das notas de
release do CHANGELOG, a preparação de uma nova versão, os
controles de segurança dos workflows e a sincronização da versão
entre manifesto, README, CHANGELOG e ROADMAP. Nenhum teste grava arquivos dentro do repositório.

**v1.2.0:** os 13 testes foram executados no Windows PowerShell 5.1
(Windows 10 Pro, build 19045) e na CI. Os reparos foram testados com as
ações reais substituídas por um gravador; a opção 14 foi executada como
usuário comum até a confirmação, sem alterar nada. **A execução real de
cada reparo, como administrador, ainda não foi validada** (roteiro em
[docs/VALIDACAO-REPAROS.md](docs/VALIDACAO-REPAROS.md)).

**v1.1.0:** os 12 testes foram executados no Windows PowerShell 5.1
(Windows 10 Pro, build 19045) e na CI, e o fluxo de atendimento foi
executado a partir do pacote gerado, pelo `Iniciar-SouzasDesk.cmd`,
com entradas simuladas (opção 12 em duas máquinas e opção 13). A
validação em um atendimento real ainda está pendente.

**v1.0.0:** os 11 testes foram executados no Windows PowerShell 5.1
(Windows 10 Pro, build 19045) e na CI, e o menu foi executado com
entradas simuladas (opções 7, 8, 10, 12, opção inválida e 0). A
verificação do pacote publicado está registrada no
[DEVLOG](docs/DEVLOG.md): SHA256, atestado de procedência, conteúdo
do zip e execução das opções 1 e 12 a partir do pacote. A validação
manual completa das opções 1 a 12 ainda está pendente.

**Validação manual:** o pacote da v0.1.3 foi validado em
Windows 10 Pro, build 19045, em 2026-12-02: SHA256 conferido,
opções 1 a 4 executadas, JSON e registros CSV conferidos em
`%LOCALAPPDATA%\SouzasDesk`, relatório sem usuário e sem nome do
computador, e `-DataFolder` gravando na pasta indicada. O código do
aplicativo não mudou na v0.1.4, que altera apenas o pipeline de release.

Essa validação representa uma configuração de Windows.
Testes em outros computadores ainda são recomendados.

---

## 🔒 Segurança e privacidade

Os diagnósticos (opções 1 a 13) operam sem privilégios administrativos e sem alterar o sistema. O **assistente de reparo** (opção 14) é o único ponto que altera o Windows, e sempre:

- mostra antes o que vai fazer (simulação) e só executa se você digitar `SIM`;
- cria um ponto de restauração antes dos reparos de maior impacto, quando o Windows permite;
- exige administrador nos reparos que precisam (e oferece reabrir o Souzas Desk elevado);
- registra cada reparo em `logs\reparos.csv`.

Além disso:

- Nunca corrige nada automaticamente, sem pedido.
- Não instala drivers ou programas.
- Não executa comandos remotos.
- Não envia telemetria para servidores externos.
- Realiza ping apenas para um destino informado pelo usuário e, no diagnóstico em etapas, para o gateway e um destino público (`1.1.1.1`), além de uma conexão TCP 443 com `www.microsoft.com`.
- Armazena os logs localmente, com rotação ao passar de 1 MB e remoção dos arquivos do próprio Souzas Desk com mais de 90 dias.
- Omite IP, hostname e usuário dos relatórios JSON e HTML; o HTML também omite nomes de impressora e mensagens de eventos.

Os arquivos gerados ficam em `%LOCALAPPDATA%\SouzasDesk` (`reports\` e `logs\`), fora da pasta do código e gravável por usuário comum. É possível escolher outra pasta com `-DataFolder`.

> **Atualizando da v0.1.1 ou anterior:** essas versões gravavam em `data\` dentro da pasta do projeto. Os arquivos antigos não são movidos automaticamente; copie-os manualmente se quiser mantê-los juntos.

> Os relatórios ainda podem conter características técnicas do computador. Revise os dados antes de compartilhar. Em ambientes corporativos, obtenha autorização antes de executar a ferramenta.

Consulte a [política de segurança](docs/SEGURANCA.md).

---

## 🗺️ Roadmap

| Versão | Objetivo | Status |
|---|---|---|
| v0.1 | Estrutura modular, diagnóstico básico e documentação | Implementada |
| v0.1.1 | Melhorias de estabilidade, erros e testes | Implementada |
| v0.1.2 | Versão centralizada, dados em LOCALAPPDATA e releases empacotadas | Implementada |
| v0.1.3 | Processo de release e documentação | Implementada |
| v0.1.4 | Procedência do pacote | Implementada |
| v1.0.0 | Diagnósticos ampliados e relatório HTML | Implementada |
| v1.1.0 | Atendimento: relatório da empresa e recomendações | Implementada |
| v1.2.0 | Assistente de reparo controlado | Implementada |
| v1.3 | Interface gráfica para Windows | Planejada |
| v1.4 | Integrações opcionais com serviços Microsoft | Planejada |

Acompanhe as próximas entregas no [roadmap técnico](docs/ROADMAP.md).

---

## 📚 Documentação

| Documento | Conteúdo |
|---|---|
| [Guia de iniciantes](docs/INICIANTES.md) | Fundamentos de PowerShell e primeiros passos |
| [Guia do cliente](docs/GUIA-DO-CLIENTE.md) | Uso no dia a dia, leitura do relatório HTML e suporte |
| [Validação dos reparos](docs/VALIDACAO-REPAROS.md) | Roteiro para validar os reparos de verdade antes de uma versão |
| [Arquitetura](docs/ARQUITETURA.md) | Organização e responsabilidades dos módulos |
| [Segurança](docs/SEGURANCA.md) | Privacidade e controles de segurança |
| [Roadmap](docs/ROADMAP.md) | Planejamento das próximas versões |
| [Diário de desenvolvimento](docs/DEVLOG.md) | Decisões e evolução técnica |
| [Git e GitHub](docs/GIT-GITHUB.md) | Comandos de versionamento |

---

## 📦 Publicação de versões

A versão é definida somente em `ModuleVersion` no arquivo `src/SouzasDesk.psd1`. Ao enviar uma tag `vX.Y.Z`, o workflow de release executa o CI, confere se a tag corresponde ao manifesto, gera o zip com SHA256 e publica a release com as notas do CHANGELOG. O passo a passo está no [guia Git e GitHub](docs/GIT-GITHUB.md#9-publicar-uma-nova-versão).

---

## 🤝 Contribuições

Sugestões, relatórios de problemas e propostas de melhoria são bem-vindos por meio das Issues do GitHub.

Antes de contribuir, consulte a documentação e evite incluir dados sensíveis, credenciais ou informações de computadores de terceiros.

---

## 📄 Licença

O Souzas Desk é software livre, licenciado sob a **GNU General Public License v3.0** (`GPL-3.0-only`), com termos adicionais permitidos pela Seção 7 da licença.

**Você pode:** usar, estudar, modificar, redistribuir e vender cópias, inclusive de versões modificadas.

**Condições principais:**

- Manter a mesma licença e disponibilizar o código-fonte ao distribuir (GPLv3).
- **Preservar a atribuição `By Souzas Dev`** nos avisos legais exibidos pela interface do aplicativo, seja de terminal ou gráfica (termo adicional, Seção 7(b)).
- Identificar versões modificadas como diferentes da original (Seção 7(c)).
- Não usar os nomes "Souzas Dev" ou "Souzas Desk" como marca ou endosso de versões modificadas (Seção 7(e)).

O software é fornecido **sem qualquer garantia**. Consulte o texto integral em [LICENSE](LICENSE) e os termos adicionais em [NOTICE](NOTICE).

---

<div align="center">

### Desenvolvido por Souzas Dev

**Build • Learn • Evolve**

*Da ideia ao código. Do código à nuvem.*

[GitHub](https://github.com/Souzas-Dev) |
[Repositório](https://github.com/Souzas-Dev/souzas-desk)

**Souzas Desk — Windows Support Toolkit**

</div>
