# CLAUDE.md — Souzas Desk

Regras do projeto para sessões com assistentes de IA. Valem em toda sessão.
Detalhes ficam em [CONTRIBUTING.md](CONTRIBUTING.md), [docs/ARQUITETURA.md](docs/ARQUITETURA.md) e [docs/GIT-GITHUB.md](docs/GIT-GITHUB.md).

## Contexto

- **Souzas Desk:** Windows Support Toolkit em **Windows PowerShell 5.1**, modular. Diagnóstico somente de leitura (opções 1 a 13) e assistente de reparo controlado (opção 14, desde a v1.2), o único ponto que altera o Windows.
- Autor humano único: Eduardo Souza. A IA é apoio e isso não é escondido. **Souzas Dev** é marca pessoal, não empresa.
- O autor está em formação rumo a Cloud Engineer: **explique o porquê** das decisões.
- Licença GPLv3 (`GPL-3.0-only`) com termos da Seção 7 no `NOTICE`. O crédito **"By Souzas Dev"** é obrigatório e não pode ser removido.

## Fluxo Git

1. Issue → branch → commits em Conventional Commits → PR para a `main` (use `.github/PULL_REQUEST_TEMPLATE.md`, com `Closes #N`). **Nada direto na `main`.**
2. Prefixos de branch: `feature/`, `fix/`, `refactor/`, `docs/`, `ci/`, `test/`, `chore/` e `release/` (só para `release/vX.Y.Z`).
3. O repositório apaga a branch remota automaticamente no merge.
4. Depois de cada merge:

   ```powershell
   git switch main
   git pull --ff-only
   git branch -d <branch>
   git fetch --prune
   ```

## Pedir autorização no chat antes de

Ações críticas ou difíceis de desfazer. O restante do fluxo (Issue, branch, commits, push da branch, PR) segue sem pedir.

**Merge:** autorizado sem perguntar quando tudo estiver OK: CI verde no commit de cabeça do PR, todos os testes locais executados e aprovados no PS 5.1, PR sem conflitos e o commit testado igual ao da cabeça (`gh pr merge <N> --merge --match-head-commit <sha>`). Com qualquer pendência (teste não executado, CI vermelha ou pendente, conflito), peça autorização.

- Criar, apagar ou mover tag.
- Apagar branch ou arquivo do repositório.
- Alterar configurações do repositório (proteção de branch, permissões, segredos).
- Publicar release.

## PowerShell e arquivos

- **PowerShell 5.1 estrito.** Nada exclusivo do PS7 (`??`, `?.`, ternário, `ForEach-Object -Parallel`, `&&`/`||`) sem justificar.
- `.ps1/.psm1/.psd1`: UTF-8 **com BOM** + **CRLF**. `.md/.yml`: UTF-8 sem BOM + **LF** (veja `.editorconfig` e `.gitattributes`).
- Todo script em `src/`, `build/` e na raiz começa com o cabeçalho SPDX + copyright (conferido por `tests/License.Tests.ps1`):

  ```powershell
  #Requires -Version 5.1
  # SPDX-License-Identifier: GPL-3.0-only
  # Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
  ```

- Funções com prefixo `SD` e verbos aprovados; substantivos no singular; `SupportsShouldProcess` em `New-/Set-/Remove-`. Lint: PSScriptAnalyzer **1.25.0**.
- Strings exibidas no console ficam sem acentos (codificação do console no PS 5.1).
- **Lição aprendida:** em `-like`, `[` e `]` são curingas. Para texto literal use `.StartsWith(..., [StringComparison]::Ordinal)`, `-eq` ou `[regex]::Escape` (Issue #24).

## Versão

- Fonte única: `ModuleVersion` em `src/SouzasDesk.psd1`. Nunca escreva versão fixa no código.
- `tests/Version.Tests.ps1` exige sincronia com o badge e o exemplo de menu do README, a 1ª entrada `## [X.Y.Z]` do CHANGELOG e a tabela do `docs/ROADMAP.md`.

## Testes

- Scripts simples (não Pester) em `tests/*.Tests.ps1`, todos chamados por passos do `.github/workflows/ci.yml`.
- Registre cada mudança na seção `## [Não lançado]` do CHANGELOG.
- Antes de abrir PR, rode **todos** no Windows PowerShell 5.1 e cole o resultado no PR:

  ```powershell
  Get-ChildItem .\tests\*.Tests.ps1 | ForEach-Object {
      powershell -NoProfile -ExecutionPolicy Bypass -File $_.FullName
      '{0}: exit {1}' -f $_.Name, $LASTEXITCODE
  }
  ```

  O `-ExecutionPolicy Bypass` vale só para o processo filho que roda os testes do próprio repositório; não altera a política da máquina. O `Lint.Tests.ps1` exige o PSScriptAnalyzer 1.25.0 instalado localmente.

- **Nunca declare um teste aprovado sem executá-lo.**
- Lógica que só roda em tag/release precisa de um script em `build/` com teste executado em todo PR.
- Testes não gravam dentro do repositório (use pasta temporária).

## Segurança e privacidade

- Relatórios não expõem IP, hostname nem usuário sem necessidade.
- Nada de segredos no código, em commits ou em Issues.
- **Reparos:** toda ação que altera o Windows fica em `src/Modules/Repair.psm1`, passa por `$script:Runner`, suporta `-WhatIf` e é registrada em `logs\reparos.csv`. O menu mostra a simulação e exige digitar `SIM`. Testes **nunca** executam ações reais: substituem o `Runner` por um gravador (`tests/Repair.Tests.ps1`).
- Nunca desabilite controles de segurança: verificação de assinatura do PSScriptAnalyzer, `permissions` mínimas nos workflows (escrita só no job de release), `persist-credentials: false`, atestado de procedência com action fixada por SHA. `tests/Workflow.Tests.ps1` confere esses pontos.

## Comunicação

- Português brasileiro. Trabalhe por etapas.
- Para cada comando: onde executar, para que serve, resultado esperado e como validar.
- Diferencie **fato confirmado / hipótese / sugestão** e **implementado / testado / publicado / planejado**.
- Aponte riscos e discorde quando necessário.

## Documentação

Mantenha coerentes com cada mudança: `README.md`, `CONTRIBUTING.md`, `docs/ARQUITETURA.md`, `docs/DEVLOG.md` e `CHANGELOG.md`. Sem exageros nem resultados inventados.

## Processo de release (versão X.Y.Z)

1. Abra uma Issue e a branch `release/vX.Y.Z`.
2. Rode `.\build\New-SDRelease.ps1 -Version X.Y.Z -Focus '...'` (teste antes com `-WhatIf`): atualiza `ModuleVersion`, README, a entrada `## [X.Y.Z] - AAAA-MM-DD` do CHANGELOG (a partir de `## [Não lançado]`) e o ROADMAP, e roda todos os testes. Complete o DEVLOG à mão.
3. Rode todos os testes, abra o PR e aguarde a CI verde.
4. Merge quando tudo estiver OK (regra acima) → atualize a `main` (rotina pós-merge).
5. **Autorização do autor** → crie e envie a tag a partir da `main` atualizada:

   ```powershell
   git tag -a vX.Y.Z -m "Souzas Desk vX.Y.Z"
   git push origin vX.Y.Z
   ```

6. O push da tag dispara `.github/workflows/release.yml`: reusa o `ci.yml`, confere tag x manifesto, gera o pacote (`build/New-SDPackage.ps1`), extrai as notas (`build/Get-SDReleaseNotes.ps1`) e publica.
7. Acompanhe com `gh run watch <id> --exit-status`.
8. Confira com `gh release view vX.Y.Z`, compare o SHA256 do zip baixado com o `.sha256` publicado e verifique o atestado: `gh attestation verify SouzasDesk-vX.Y.Z.zip --repo Souzas-Dev/souzas-desk`.
9. Se o workflow falhar **antes de publicar**: diagnostique com `gh run view <id> --log-failed`, corrija via PR e recrie a tag **com autorização**.
