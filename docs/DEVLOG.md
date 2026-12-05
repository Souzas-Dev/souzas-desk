# Diário de desenvolvimento

Registro técnico da evolução do projeto **Souzas Desk**.

Este documento apresenta decisões de implementação, limitações identificadas, testes e aprendizados.

---

## 2026-11-19 — Estrutura inicial da v0.1

### Objetivo

Desenvolver um toolkit modular para diagnóstico local de computadores Windows utilizando PowerShell 5.1.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| PowerShell 5.1 | Disponível nos ambientes Windows previstos |
| Arquivos `.psm1` | Separação das responsabilidades |
| `PSCustomObject` | Dados estruturados e reutilizáveis |
| JSON | Relatórios legíveis por pessoas e aplicações |
| CSV | Histórico simplificado das operações |
| Sem administrador | Redução de privilégios desnecessários |

### Funcionalidades implementadas

- Menu interativo de diagnóstico.
- Coleta de informações do sistema.
- Consulta de configurações de rede.
- Teste ICMP.
- Exportação JSON.
- Auditoria local.
- Teste básico automatizado.

### Decisões de segurança

A versão inicial realiza consultas sem alterações de configuração.

Relatórios e logs são armazenados localmente.

A pasta `data/` não deve ser versionada.

### Validação

**Status: execução funcional completa no Windows ainda não comprovada neste registro.**

O teste `tests/Smoke.Tests.ps1` está implementado, mas seu resultado em ambiente Windows precisa ser registrado.

---

## 2026-11-19 — Revisão técnica

### Pontos identificados

- Necessidade de separar falhas de diagnóstico de falhas na gravação dos logs.
- Necessidade de ampliar os testes automatizados.
- O diagnóstico de rede pode evoluir para verificações em etapas.
- A configuração da versão poderá ser centralizada.
- A documentação pode ser padronizada e expandida.

### Próxima etapa proposta

Refatoração de estabilidade e testes na versão v0.1.1.

As melhorias citadas ainda não devem ser consideradas implementadas.

---

## 2026-11-19 — Validação funcional da v0.1.1

### Ambiente

- Windows 10 Pro, build 19045.
- Windows PowerShell 5.1.
- Execução local sem elevação administrativa.

### Testes realizados

- Opção 1: informações do sistema exibidas.
- Opção 2: interfaces e configurações de rede exibidas.
- Opção 3: ping para google.com.br com resposta ICMP.
- Opção 4: relatório JSON criado e inspecionado.
- Auditoria: registros SISTEMA, REDE, PING e RELATORIO com status OK.
- Menu: crédito By Souzas Dev exibido e opção 0 funcional.
- GitHub Actions: verificações automatizadas aprovadas.

### Resultado

PASSOU nos cenários executados.

### Limitações

Validação manual em apenas um computador.
Necessários testes adicionais para ampliar a compatibilidade.
A definição da licença de redistribuição permanece pendente.

---

## 2026-11-30 — Distribuição e versão centralizada (v0.1.2)

### Objetivo

Aplicar as melhorias de alta prioridade da avaliação técnica: versão em fonte única, pasta de dados gravável por usuário comum e releases com pacote verificável.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| Manifesto `src/SouzasDesk.psd1` | `ModuleVersion` passa a ser a única fonte da versão; menu e relatório leem por `Get-SDVersion` |
| `%LOCALAPPDATA%\SouzasDesk` | Gravável sem administrador e separado do código, inclusive se instalado em `Program Files` |
| Parâmetro `-DataFolder` | Permite pasta alternativa sem alterar código |
| Imports explícitos entre módulos | Remove dependência implícita de `MenuAction` em `Audit` |
| Zip + SHA256 por tag | Download sem Git e verificação de integridade antes do `Unblock-File` |
| `Version.Tests.ps1` | Impede divergência de versão entre manifesto, README, CHANGELOG e ROADMAP |

### Licenciamento

A inclusão de um arquivo `LICENSE` foi mantida fora do PR #18: o requisito de crédito visível `By Souzas Dev` não é atendido por MIT/Apache-2.0 e dependia de uma decisão própria (Issue #11). A decisão está registrada na sessão de 2026-12-02.

### Validação

- Testes locais executados no Windows PowerShell 5.1 (Windows 10 Pro, build 19045): Action, Smoke, Audit.Integration, Resilience e Version — PASSOU.
- Pacote gerado localmente e SHA256 conferido.
- Menu iniciado e encerrado com a opção 0, exibindo v0.1.2 e a pasta de dados.
- Lint (PSScriptAnalyzer) e execução completa conferidos no GitHub Actions.

### Próximos passos

- Rotação de logs, Pester 5 e compatibilidade com PowerShell 7.

---

## 2026-12-02 — Licenciamento GPLv3 com termos adicionais (Issue #11)

### Objetivo

Definir a licença antes de publicar a release v0.1.2, permitindo uso, modificação e comercialização por terceiros com preservação do crédito visível `By Souzas Dev`.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| GNU GPLv3 (`GPL-3.0-only`) | Licença padrão e reconhecida; a Seção 7(b) permite exigir a preservação de atribuição nos avisos legais exibidos pela interface (Seção 5(d)) |
| Termos adicionais 7(b), 7(c) e 7(e) no `NOTICE` | Crédito visível obrigatório, versões modificadas identificadas e nenhum direito sobre nome/marca |
| `-only` em vez de `-or-later` | Evita que versões futuras da GPL alterem as regras sobre os termos adicionais sem decisão do autor |
| Texto da GPLv3 sem alterações em `LICENSE` | Mantém o texto oficial e a detecção automática pelo GitHub; os termos adicionais ficam separados |
| `Get-SDLegalNotice` no rodapé do menu | O próprio aplicativo exibe os Avisos Legais Apropriados que a licença exige preservar |
| Alternativas descartadas | MIT/Apache-2.0 não garantem crédito na interface; licença personalizada não seria open source reconhecida e exigiria redação jurídica própria |

### Validação

- `License.Tests.ps1`: confere `LICENSE`, termos do `NOTICE`, avisos do menu e cabeçalhos SPDX.
- CI confere que o pacote zip contém `LICENSE` e `NOTICE`.

### Limitações

- Os termos adicionais não passaram por revisão jurídica; recomendada antes de uso comercial relevante.
- A exigência de atribuição depende de os avisos legais continuarem sendo exibidos pela interface em versões futuras (inclusive na interface gráfica planejada).

---

## 2026-12-02 — Regras do projeto em CLAUDE.md (Issue #26)

### Objetivo

Reunir em um único arquivo as regras que valem em toda sessão com assistente de IA, para que não dependam do histórico de conversas.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| `CLAUDE.md` na raiz | Arquivo lido automaticamente pelo Claude Code ao iniciar uma sessão no repositório |
| Resumo com links para os documentos | Evita duplicar CONTRIBUTING, ARQUITETURA e GIT-GITHUB, que continuam sendo a referência |
| Prefixo `release/` na lista de branches | O processo de release já usava `release/vX.Y.Z`, mas o prefixo não estava listado |
| Autorização apenas para ações críticas | Merge, tags, exclusões, configurações do repositório e publicação de release exigem confirmação; Issue, branch, commits e PR seguem o fluxo normal |

### Validação

Testes executados localmente no Windows PowerShell 5.1; resultado registrado no PR.

---

## 2026-12-02 — Processo de release da v0.1.3 (Issues #28, #30 e #32)

### Objetivo

Reduzir o trabalho manual e os pontos de erro na preparação de uma versão, depois das falhas encontradas na publicação da v0.1.2.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| Seção `## [Não lançado]` no CHANGELOG | Cada PR registra sua mudança quando ela acontece; na release a seção só ganha número e data |
| `build/New-SDRelease.ps1` sem operações Git | Fica testável em pasta temporária e não cria branch, commit ou tag sem revisão humana |
| Validar tudo antes de gravar | Se um ponto do README não for encontrado, nenhum arquivo fica pela metade |
| Testes rodando no mesmo processo do script | Se o script pôde ser executado, os testes do mesmo repositório também podem, sem alterar a política de execução |
| Marcador `- TODO` recusado nas notas | Um esqueleto de CHANGELOG não pode virar release por descuido |
| Testes de mutação no `Release.Tests.ps1` | Inserir defeitos de propósito mostrou um caso não detectado (versão igual à atual); o teste passou a conferir o motivo de cada recusa |
| Nome da CI mantido | "CI - Souzas Desk" é o nome do *workflow* e "PowerShell 5.1 - Quality Checks" é o nome do *job*; são níveis diferentes, e regras de proteção de branch usam o nome do job, então renomear tem custo sem ganho |
| Authenticode fora da v0.1.3 | Exige certificado de assinatura de código confiável (custo e chave em hardware); autoassinado não é confiável em outros computadores. O SHA256 publicado detecta download corrompido, mas não publicação adulterada, porque fica na mesma página do zip. Decidido com o autor: atestado de procedência do GitHub na v0.1.4 (Issue #36) |
| Acentos só em Markdown | Strings do console seguem sem acentos (codificação do console no PS 5.1); o `NOTICE` não foi alterado por ser texto jurídico conferido literalmente |

### Testes automatizados

Executados localmente no Windows PowerShell 5.1.19041 (Windows 10 Pro, build 19045), cada um em processo próprio, e na CI de cada PR:

| Teste | O que verifica | Resultado local |
|---|---|---|
| `Action.Tests.ps1` | Execução das ações e separação entre erro de diagnóstico e de auditoria | PASSOU |
| `Audit.Integration.Tests.ps1` | Gravação real do CSV de auditoria | PASSOU |
| `License.Tests.ps1` | `LICENSE`, `NOTICE`, avisos legais do menu e cabeçalhos SPDX | PASSOU |
| `Lint.Tests.ps1` | PSScriptAnalyzer 1.25.0 em todo o código | PASSOU |
| `Release.Tests.ps1` | Preparação de versão pelo `New-SDRelease.ps1` | PASSOU |
| `ReleaseNotes.Tests.ps1` | Extração e formato das notas de release | PASSOU |
| `Resilience.Tests.ps1` | Validação de entradas e falhas de armazenamento | PASSOU |
| `Smoke.Tests.ps1` | Sintaxe, carga do módulo, consultas e relatório | PASSOU |
| `Version.Tests.ps1` | Versão sincronizada entre manifesto e documentação | PASSOU |

O PSScriptAnalyzer 1.25.0 foi instalado localmente (`-Scope CurrentUser`) com a assinatura Authenticode das DLLs conferida, como na CI.

### Validação manual

Executada pelo autor em 2026-12-02, com o pacote `SouzasDesk-v0.1.3.zip` gerado localmente por `build/New-SDPackage.ps1` a partir da branch `release/v0.1.3`, extraído numa pasta fora do repositório. Ambiente: Windows 10 Pro, build 19045, Windows PowerShell 5.1.19041, usuário comum (sem elevação).

| Passo | Verificação | Resultado |
|---|---|---|
| 1 | Pacote copiado para pasta de teste fora do repositório | PASSOU |
| 2 | SHA256 do zip igual ao do arquivo `.sha256` | PASSOU |
| 3 | Menu exibe v0.1.3, pasta de dados e avisos legais; opções 1 a 4 executadas; opção 0 encerra | PASSOU |
| 4 | Relatório JSON em `%LOCALAPPDATA%\SouzasDesk\reports` e quatro ações com status OK no CSV | PASSOU |
| 5 | Relatório JSON sem o nome do usuário e sem o nome do computador | PASSOU |
| 6 | `-DataFolder` grava o relatório na pasta indicada | PASSOU |

**Resultado: PASSOU.** A execução usou `-ExecutionPolicy Bypass` apenas no processo do menu, porque a política efetiva do computador é `Restricted`. O pacote publicado pela release é gerado novamente pela CI (hash diferente, mesmo conteúdo). A validação continua limitada a um computador.

### Próximos passos

- Release v0.1.3 com o próprio `New-SDRelease.ps1`.
- v0.1.4: atestado de procedência do pacote (Issue #36).

---

## 2026-12-03 — Atestado de procedência do pacote (v0.1.4, Issue #36)

### Objetivo

Permitir que quem baixa o zip confirme que ele foi gerado pelo workflow oficial deste repositório. O SHA256 publicado detecta download corrompido, mas não uma publicação adulterada, porque fica na mesma página do zip.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| `actions/attest` em vez de `attest-build-provenance` | Desde a v4, `attest-build-provenance` é só um invólucro; a documentação recomenda `actions/attest` para implementações novas |
| Action fixada pelo SHA do commit (`v4.2.2`) | O job tem `contents: write` e `id-token: write`; uma tag de versão pode ser movida, o SHA não |
| Permissões só `id-token: write` e `attestations: write`, no job de release | São as necessárias para assinar e gravar o atestado. `artifact-metadata: write` ficou de fora: só serve para registro de armazenamento, que exige `push-to-registry` (contêineres) |
| `subject-path: dist/SouzasDesk-v*.zip` | Caminho relativo com `/`; o campo aceita glob, e barras invertidas do caminho absoluto do Windows seriam lidas como escape |
| Verificar o atestado antes de publicar | `gh attestation verify` com `--signer-workflow`, `--source-ref` e `--deny-self-hosted-runners`: se o atestado não for válido, a release não é criada |
| `tests/Workflow.Tests.ps1` | A regra do projeto exige teste em todo PR para lógica que só roda em tag; o teste lê os workflows e confere permissões, credenciais, SHA, caminho e ordem dos passos |
| Authenticode continua como limitação | O atestado prova a origem no pipeline, não a identidade do autor por certificado |

### Testes

- `Workflow.Tests.ps1` detectou, na primeira execução, um defeito real: um `\t` mal escapado no script de edição gravou uma tabulação no `ci.yml`, e a CI não executaria o teste novo.
- Testes de mutação nos workflows: 8 defeitos inseridos de propósito (permissão extra, action por tag, `subject-path` errado, `id-token` no CI, verificação sem `--signer-workflow`, `persist-credentials: true`, escrita no nível do workflow, passo de verificação ausente). Todos detectados.
- Suíte completa no Windows PowerShell 5.1: resultado registrado no PR.
- Na preparação da release, a revisão do diff gerado pelo `New-SDRelease.ps1` mostrou que ele trocaria "o pacote da v0.1.3 foi validado" por v0.1.4 no README. Corrigido antes de qualquer commit (Issue #39), com regressão no `Release.Tests.ps1`.
- `git diff v0.1.3 -- src Start-SouzasDesk.ps1` vazio: o código do aplicativo não mudou, então a validação manual da v0.1.3 continua valendo.

### Limitações

- O atestado só é gerado e verificado de verdade no envio da tag `v0.1.4`; o teste dos workflows confere a configuração, não a execução no GitHub.
- As demais actions (`checkout`, `cache`) seguem fixadas por tag de versão.

---

## 2026-12-05 — Diagnósticos ampliados para a v1.0

### Objetivo

Completar o escopo da v0.2 do ROADMAP como base da v1.0 para venda, mantendo o modo somente leitura e a licença GPLv3.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| Um módulo por área (`StorageInfo`, `ServiceInfo`, `PrinterInfo`, `DriverInfo`, `EventInfo`) | Mantém a separação de responsabilidades da v0.1 |
| Funções internas `ConvertTo-SD*` com a regra de classificação | Permitem testar a lógica com objetos simulados, sem depender do estado da máquina nem do Pester |
| `Win32_Printer` em vez do módulo PrintManagement | Funciona sem administrador e em mais edições do Windows |
| `Win32_Service` em vez de `Get-Service` | No PS 5.1, `Get-Service` não traz o tipo de inicialização |
| Teste TCP 443 além do ping | Muitas redes bloqueiam ICMP; HTTPS mostra se a navegação funciona |
| Seções isoladas no diagnóstico completo | A falha de uma consulta não derruba o relatório inteiro |
| HTML autocontido com `HtmlEncode` e `Content-Security-Policy` | Nomes de dispositivos vêm do sistema e não podem injetar HTML ou scripts |
| Relatório sem nomes de impressora e mensagens de eventos | Podem conter servidor, usuário ou nome do computador |
| Retenção só por padrão de nome do Souzas Desk | Nunca apaga arquivos de outros programas nem o `acoes.csv` atual |

### Testes realizados

Windows 10 Pro, build 19045, Windows PowerShell 5.1, PSScriptAnalyzer 1.25.0:

- Todos os 11 testes de `tests\` executados: exit 0 em todos.
- `Diagnostics.Tests.ps1` (novo): classificação simulada, conclusões de conectividade, alertas, escape do HTML, retenção com `-WhatIf`, rotação do log e consultas reais de leitura.
- Menu executado com entradas simuladas (opções 7, 8, 10, 12, opção inválida e 0): sem erros, auditoria com os novos códigos.
- Diagnóstico em etapas executado com a rede sem acesso externo no momento: conclusão "Rede local OK, mas sem acesso externo", coerente com o estado real.

**Resultado:** PASSOU (local). CI do GitHub ainda não executada neste registro.

### Limitações

- Validação em uma única configuração de Windows; Windows 11 e máquinas com impressoras de rede ainda não testados.
- Serviços automáticos parados incluem serviços de início por gatilho: o número é indício, não defeito confirmado.
- Scripts continuam sem assinatura Authenticode.

---

## 2026-12-05 — Release v1.0.0

### Objetivo

Publicar os diagnósticos ampliados (PR #43) como v1.0.0, primeira versão estável (Issue #44).

### Decisões

| Decisão | Justificativa |
|---|---|
| v1.0.0 em vez de v0.2 | O conjunto de diagnósticos e o relatório HTML formam um produto completo para uso em atendimento |
| Renumerar o ROADMAP (v0.3 → v1.1, v0.4 → v1.2, v0.5 → v1.3) | Evita versões planejadas menores que a já publicada |
| Manter a GPLv3 | Decisão do autor: a venda é do pacote pronto, do suporte e do serviço |

### Testes realizados

- `build\New-SDRelease.ps1 -Version 1.0.0 -WhatIf` e depois sem `-WhatIf`: manifesto, README, CHANGELOG e ROADMAP atualizados.
- Todos os testes de `tests\` executados no PS 5.1: exit 0 em todos.

**Resultado:** PASSOU (local). Validação manual do zip publicado pendente.

---

## 2026-12-05 — Validação do pacote v1.0.0 publicado

### Objetivo

Conferir o pacote da release v1.0.0 como um cliente o receberia (Issue #46).

### Ambiente

Windows 10 Pro, build 19045, Windows PowerShell 5.1. Pacote baixado da página da release com `gh release download v1.0.0`.

### Verificações realizadas

| Verificação | Resultado |
|---|---|
| Workflow de release (run 47555087877): qualidade e publicação | PASSOU |
| Release publicada como versão final (não rascunho nem pré-release) | PASSOU |
| SHA256 do zip baixado igual ao `.sha256` publicado (`7602920e…0440fb`) | PASSOU |
| `gh attestation verify SouzasDesk-v1.0.0.zip --repo Souzas-Dev/souzas-desk` | PASSOU (exit 0) |
| Conteúdo do zip: 27 arquivos, 13 módulos, guia do cliente, LICENSE e NOTICE; sem `tests`, `build` nem `.github` | PASSOU |
| Pacote extraído em pasta temporária e executado com `-DataFolder`: menu exibe `v1.0.0` | PASSOU |
| Opção 1 (sistema) e opção 12 (diagnóstico completo + relatório HTML), com entradas simuladas | PASSOU |
| Auditoria em `logs\acoes.csv` com `SISTEMA,OK` e `RELATORIO_HTML,OK` | PASSOU |

### Não executado nesta validação

- Opções 2 a 11 a partir do pacote baixado (executadas antes, a partir do repositório, nos testes e no menu com entradas simuladas).
- Conferência visual do relatório HTML no navegador.
- Gravação na pasta padrão `%LOCALAPPDATA%\SouzasDesk` a partir do pacote.
- Windows 11 e computadores com impressoras de rede.

**Resultado:** PASSOU nas verificações acima. Validação manual completa (opções 1 a 12 com operador, HTML no navegador) ainda pendente.

---

## 2026-12-05 — Recursos de atendimento (base da v1.1)

### Objetivo

Preparar o Souzas Desk para o atendimento presencial ou remoto de pequenas empresas (Issue #48), a partir da leitura do relatório real da v1.0.0.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| Textos com acentos em uma única fonte e `ConvertTo-SDPlainText` no console | O HTML é para o cliente e precisa de português correto; o console do PS 5.1 segue sem acentos |
| Propriedades técnicas estáveis e tradução só no HTML | O JSON continua estável para integrações; a apresentação muda sem quebrar dados |
| Escape próprio no lugar de `WebUtility.HtmlEncode` | No .NET Framework ele transforma `ó` em `&#243;`; o teste de texto em português revelou isso |
| `diagnostico-*.json` ao lado de cada HTML | O consolidado lê dados estruturados, sem interpretar HTML |
| Rótulo escolhido pelo técnico em vez do hostname | Identifica a máquina no consolidado sem expor o nome do computador |
| `.cmd` com `-ExecutionPolicy Bypass` no processo | A política padrão em computadores comuns bloqueia `.ps1`; o Bypass não altera a máquina e Group Policy continua prevalecendo |
| `set "PSModulePath="` no `.cmd` | Aberto a partir do PowerShell 7, o 5.1 herdava caminhos de módulo do 7 e falhava (`Import-PowerShellDataFile` não encontrado), reproduzido no teste |
| Dados na pasta `dados` ao lado do `.cmd` | Em pendrive, nada fica no computador atendido |

### Testes realizados

Windows 10 Pro, build 19045, Windows PowerShell 5.1:

- Todos os 12 testes de `tests\` executados: exit 0 em todos.
- Pacote gerado com `New-SDPackage.ps1`, extraído em pasta temporária e executado pelo `.cmd` com entradas simuladas: opção 12 em duas máquinas da mesma empresa (a segunda reutilizou a empresa lembrada) e opção 13 gerando o consolidado; todos os arquivos ficaram em `dados`.

**Resultado:** PASSOU (local). Validação em atendimento real pendente.

---

## 2026-12-05 — Release v1.1.0

### Objetivo

Publicar os recursos de atendimento (PR #49) como v1.1.0 (Issue #50).

### Testes realizados

- `build\New-SDRelease.ps1 -Version 1.1.0 -WhatIf` e depois sem `-WhatIf`: manifesto, README, CHANGELOG e ROADMAP atualizados.
- Ajustes manuais: aviso de versão atual, remoção da linha "Em desenvolvimento" da v1.1 nas tabelas e seções de validação e limitações do CHANGELOG.
- Todos os 12 testes de `tests\` executados no PS 5.1: exit 0 em todos.

**Resultado:** PASSOU (local). Validação em atendimento real pendente.

---

## 2026-12-05 — Assistente de reparo controlado (base da v1.2)

### Objetivo

Corrigir os problemas apontados pelo diagnóstico (Issue #52), mantendo o diagnóstico somente leitura e tornando cada reparo explícito, reversível quando possível e registrado.

### Decisões técnicas

| Decisão | Justificativa |
|---|---|
| Um único módulo (`Repair.psm1`) altera o Windows | Facilita revisão e auditoria; os diagnósticos continuam sem efeito colateral |
| `$script:Runner` como ponto único de efeito colateral | Os testes trocam as ações reais por um gravador; nem a CI (que roda como administrador) nem o teste local alteram a máquina |
| Simulação (`-WhatIf`) exibida sempre antes da confirmação | O técnico e o cliente veem exatamente o que será feito |
| Confirmação digitando `SIM` | Evita execução por um Enter distraído |
| Ponto de restauração nos reparos de maior impacto | Permite desfazer pelo Windows; sem ele, nova confirmação |
| Lixeira só sob pedido | Esvaziar a Lixeira apaga arquivos do usuário sem recuperação |
| `ipconfig /renew` sem `/release` | Menos disruptivo; não derruba a conexão antes de pedir o novo endereço |
| DISM antes do SFC | Ordem recomendada: o SFC usa a imagem que o DISM repara |
| Classes de dispositivo bloqueadas (discos, controladoras, sistema, teclado, mouse) | Reiniciar esses dispositivos pode travar o computador ou tirar o controle do usuário |
| IP fixo verificado só em adaptadores físicos | O teste local mostrou adaptadores virtuais (Hyper-V/WSL) que são fixos por natureza |
| `finally` no spooler e no dispositivo | O serviço e o dispositivo voltam mesmo se o passo anterior falhar |

### Testes realizados

Windows 10 Pro, build 19045, Windows PowerShell 5.1, sessão de usuário comum:

- Todos os testes de `tests\` executados (incluindo o novo `Repair.Tests.ps1`): exit 0 em todos.
- Menu, opção 14, como usuário comum: o assistente sugeriu reiniciar o dispositivo de áudio com erro, mostrou a simulação da limpeza (214 arquivos, 226 MB) e, com a confirmação recusada, nada foi apagado (717 arquivos em TEMP antes e depois) nem registrado em `reparos.csv`.
- Reparos que exigem administrador foram recusados sem elevação.

**Resultado:** PASSOU (local). **Nenhum reparo foi executado de verdade** nesta sessão; a validação real de cada reparo, como administrador, em computadores de teste está pendente.

---

## 2026-12-05 — Release v1.2.0

### Objetivo

Publicar o assistente de reparo controlado (PR #53) como v1.2.0 (Issue #54).

### Decisão

O autor pediu a preparação da release antes da validação real dos reparos. O PR de release foi preparado registrando essa validação como pendente em README, CHANGELOG (Limitações) e aqui; a recomendação é rodar `docs/VALIDACAO-REPAROS.md` antes de criar a tag.

### Testes realizados

- `build\New-SDRelease.ps1 -Version 1.2.0 -WhatIf` e depois sem `-WhatIf`.
- Ajustes manuais: aviso de versão atual (deixou de dizer "não executa reparos"), remoção da linha "Em desenvolvimento" da v1.2 nas tabelas e seções de validação e limitações do CHANGELOG.
- Todos os 13 testes de `tests\` executados no PS 5.1: exit 0 em todos.

**Resultado:** PASSOU (local). Validação real dos reparos: **NÃO EXECUTADA**.

---

## Modelo para novas sessões

Copie esta estrutura sempre que registrar uma sessão real de desenvolvimento:

```text
Data:
Versão:
Objetivo:

Alterações realizadas:

Arquivos modificados:

Comandos executados:

Testes realizados:

Resultado: PASSOU / FALHOU / NÃO EXECUTADO

Problemas encontrados:

Próximos passos:
```

## Boas práticas de registro

- Documentar decisões relevantes.
- Registrar resultados reais de testes.
- Não inventar execuções ou resultados.
- Não incluir IPs privados, credenciais ou dados de terceiros.
- Associar mudanças importantes a commits Git.

Consulte também o [histórico de versões](../CHANGELOG.md).
