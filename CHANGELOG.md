# Histórico de versões

Registro das alterações do **Souzas Desk**, seguindo uma organização por versões.

As alterações são classificadas como adicionadas, modificadas, corrigidas ou removidas, conforme aplicável.

> Este arquivo registra entregas implementadas. Funcionalidades planejadas ficam documentadas em [ROADMAP.md](docs/ROADMAP.md).

---

## [Não lançado]

### Adicionado

- Script `build/New-SDRelease.ps1`: prepara os arquivos de uma nova versão (manifesto, README, CHANGELOG e ROADMAP), valida tudo antes de gravar, suporta `-WhatIf` e roda os testes (#30).
- Teste `Release.Tests.ps1`, executado na CI de todo PR, sobre cópias temporárias do repositório (#30).

### Corrigido

- Notas de release sem linhas em branco extras no início, no fim e antes das seções fixas (#28).
- Notas de release recusam entradas só com títulos de seção ou com o marcador `- TODO` (#28).

---

## [0.1.2] - 2026-12-02

### Adicionado

- Manifesto `src/SouzasDesk.psd1` como fonte unica da versao (#15).
- Modulo `AppInfo.psm1` com `Get-SDVersion` e `Get-SDDefaultDataFolder`.
- Parametro `-DataFolder` em `Start-SouzasDesk.ps1`.
- Linha "Dados locais" no menu, indicando onde relatorios e logs sao gravados.
- Script `build/New-SDPackage.ps1` para gerar o pacote zip e o SHA256 (#17).
- Workflow `release.yml`: publica a release ao enviar uma tag `vX.Y.Z`, apos o CI.
- Teste `Version.Tests.ps1`: valida o manifesto e a sincronizacao da versao com README, CHANGELOG e ROADMAP.
- Instrucoes de download, verificacao SHA256 e `Unblock-File` no README.
- Licenca GNU GPLv3 (`GPL-3.0-only`) no arquivo `LICENSE`, com termos adicionais da Secao 7 no `NOTICE`: atribuicao visivel `By Souzas Dev` (7b), identificacao de versoes modificadas (7c) e nomes/marca (7e) (#11).
- Funcao `Get-SDLegalNotice` e avisos legais (autoria, licenca e ausencia de garantia) no rodape do menu.
- Cabecalhos `SPDX-License-Identifier` e copyright nos scripts e modulos.
- Teste `License.Tests.ps1` e verificacao de `LICENSE`/`NOTICE` dentro do pacote no CI.

### Modificado

- Relatorios e logs passam a ser gravados em `%LOCALAPPDATA%\SouzasDesk`, fora da pasta do codigo (#16).
- O menu e o relatorio JSON leem a versao do manifesto em vez de valores fixos.
- `MenuAction.psm1` e `Reporting.psm1` importam explicitamente os modulos de que dependem.
- O teste de fumaca usa pasta temporaria e nao grava mais em `data/` no repositorio.
- O CI pode ser reutilizado pelo workflow de release e tambem valida o empacotamento.
- PSScriptAnalyzer passa a analisar tambem o manifesto e o script de build.
- CI: cache do PSScriptAnalyzer com verificacao de versao e assinatura digital, limite de 4 min com nova tentativa na instalacao e cancelamento de execucoes antigas do mesmo PR.

### Corrigido

- Workflow de release: a extracao das notas do CHANGELOG nao encontrava a versao porque `-like` trata `[X.Y.Z]` como curinga. A logica foi movida para `build/Get-SDReleaseNotes.ps1`, com comparacao literal, e passou a ser testada em todo PR por `ReleaseNotes.Tests.ps1` (#24).

### Migracao

- Arquivos gerados por versoes anteriores em `data\` (na pasta do projeto) nao sao movidos automaticamente. Copie-os para `%LOCALAPPDATA%\SouzasDesk` se quiser mante-los juntos.

### Limitacoes

- Scripts ainda nao possuem assinatura digital (Authenticode).

---

## [0.1.1] - 2026-11-19

### Adicionado

- Testes automatizados de execucao e auditoria.
- Teste de integracao com gravacao real de CSV.
- Testes de validacao de entradas e falhas de armazenamento.
- PSScriptAnalyzer 1.25.0 integrado ao GitHub Actions.
- Credito "By Souzas Dev" no menu principal.
- Arquivo NOTICE para registrar a autoria original.

### Corrigido

- Separacao entre erros de diagnostico e falhas de auditoria.
- Validacao de destinos IPv4, IPv6 e hostnames.
- Rejeicao de relatorios sem o campo essencial Sistema.
- Tratamento de falhas de gravacao de arquivos.
- Formatacao UTF-8 do workflow de CI.

### Validacao

- Testes automatizados aprovados no Windows PowerShell 5.1.
- Menu e opcoes 1 a 4 testados no Windows 10 Pro, build 19045.
- Teste de ping com resposta ICMP confirmada.
- Exportacao JSON verificada.
- Auditoria CSV validada com status OK nas quatro acoes.

### Limitacoes

- Validacao manual realizada em uma configuracao de Windows.
- Aplicativo ainda sem interface grafica ou reparos automaticos.
- Licenciamento de redistribuicao ainda em definicao (Issue #11).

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
