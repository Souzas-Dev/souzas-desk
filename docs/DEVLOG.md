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

## 2026-11-19 — Validacao funcional da v0.1.1

### Ambiente

- Windows 10 Pro, build 19045.
- Windows PowerShell 5.1.
- Execucao local sem elevacao administrativa.

### Testes realizados

- Opcao 1: informacoes do sistema exibidas.
- Opcao 2: interfaces e configuracoes de rede exibidas.
- Opcao 3: ping para google.com.br com resposta ICMP.
- Opcao 4: relatorio JSON criado e inspecionado.
- Auditoria: registros SISTEMA, REDE, PING e RELATORIO com status OK.
- Menu: credito By Souzas Dev exibido e opcao 0 funcional.
- GitHub Actions: verificacoes automatizadas aprovadas.

### Resultado

PASSOU nos cenarios executados.

### Limitacoes

Validacao manual em apenas um computador.
Necessarios testes adicionais para ampliar a compatibilidade.
A definicao da licenca de redistribuicao permanece pendente.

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

A inclusão de um arquivo `LICENSE` foi mantida fora desta versão: o requisito de crédito visível `By Souzas Dev` não é atendido por MIT/Apache-2.0 e depende de revisão jurídica (Issue #11).

### Validação

- Testes locais executados no Windows PowerShell 5.1 (Windows 10 Pro, build 19045): Action, Smoke, Audit.Integration, Resilience e Version — PASSOU.
- Pacote gerado localmente e SHA256 conferido.
- Menu iniciado e encerrado com a opção 0, exibindo v0.1.2 e a pasta de dados.
- Lint (PSScriptAnalyzer) e execução completa conferidos no GitHub Actions.

### Próximos passos

- Rotação de logs, Pester 5 e compatibilidade com PowerShell 7.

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
