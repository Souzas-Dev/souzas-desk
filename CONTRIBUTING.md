# Guia de contribuição

Obrigado pelo interesse em contribuir com o Souzas Desk.

## Fluxo de desenvolvimento

1. Consulte as Issues existentes.
2. Crie uma branch para a alteração.
3. Mantenha o código modular e documentado.
4. Execute os testes disponíveis.
5. Revise o diff antes de publicar.
6. Abra um Pull Request para a branch main.

Sessões com assistentes de IA seguem as regras resumidas
em `CLAUDE.md`, na raiz do repositório.

## Padrão de commits

Utilizamos mensagens descritivas:

- feat: nova funcionalidade
- fix: correção de problema
- docs: documentação
- refactor: reorganização de código
- test: testes
- chore: manutenção do projeto

## Testes

Execute no Windows PowerShell 5.1:

    .\tests\Action.Tests.ps1
    .\tests\Audit.Integration.Tests.ps1
    .\tests\Resilience.Tests.ps1
    .\tests\Smoke.Tests.ps1
    .\tests\Version.Tests.ps1
    .\tests\License.Tests.ps1
    .\tests\ReleaseNotes.Tests.ps1
    .\tests\Release.Tests.ps1
    .\tests\Workflow.Tests.ps1
    .\tests\Lint.Tests.ps1

O teste de lint requer PSScriptAnalyzer 1.25.0.

Não declare testes aprovados sem executá-los.

## Versão

A versão fica somente em `ModuleVersion` no arquivo
`src/SouzasDesk.psd1`. Não escreva números de versão
no código.

Durante o desenvolvimento, registre cada mudança na seção
`## [Não lançado]` do topo do `CHANGELOG.md`.

Ao preparar uma nova versão, na branch `release/vX.Y.Z`:

    .\build\New-SDRelease.ps1 -Version X.Y.Z -Focus 'Foco da versao' -WhatIf
    .\build\New-SDRelease.ps1 -Version X.Y.Z -Focus 'Foco da versao'

O script atualiza `ModuleVersion`, o badge, o exemplo do menu,
o aviso de versão atual, os exemplos do zip e a tabela de
roadmap do `README.md`, a tabela do `docs/ROADMAP.md` e
transforma `[Não lançado]` na entrada `## [X.Y.Z] - AAAA-MM-DD`
do CHANGELOG (ou cria um esqueleto com `- TODO`, que as notas
da release recusam até ser preenchido). Depois roda todos os
testes. Ele não faz commit, branch nem tag.

Complete à mão o registro em `docs/DEVLOG.md`.

O `Version.Tests.ps1` falha se a versão divergir entre
manifesto, README, CHANGELOG e ROADMAP. A publicação é descrita em docs/GIT-GITHUB.md.

## Licença das contribuições

O projeto é licenciado sob a GNU GPLv3 (`GPL-3.0-only`) com
os termos adicionais descritos no `NOTICE`. Ao enviar uma
contribuição, você concorda que ela seja distribuída sob
essas mesmas condições.

Não remova nem altere a atribuição `By Souzas Dev`, os
avisos legais do menu (`Get-SDLegalNotice`) ou os
cabeçalhos `SPDX-License-Identifier` dos arquivos.

## Segurança

Não inclua credenciais, dados pessoais ou relatórios
de computadores de terceiros em commits ou Issues.

Consulte SECURITY.md para problemas de segurança.

## Revisão

Pull Requests devem informar objetivo, mudanças,
testes realizados, riscos e limitações conhecidas.

O merge deve ocorrer após revisão e verificações
aplicáveis.
