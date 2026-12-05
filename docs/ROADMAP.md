# Roadmap — Souzas Desk

Planejamento da evolução do **Souzas Desk**, desde o MVP até versões com diagnósticos ampliados e interface gráfica.

O roadmap apresenta intenções de desenvolvimento, não prazos ou entregas garantidas.

## Visão por versão

| Versão | Foco | Situação |
|---|---|---|
| v0.1.0 | Diagnósticos básicos e arquitetura modular | Implementada |
| v0.1.1 | Estabilidade, tratamento de erros e testes | Implementada |
| v0.1.2 | Versão centralizada, dados em LOCALAPPDATA e releases empacotadas | Implementada |
| v0.1.3 | Processo de release e documentação | Implementada |
| v0.1.4 | Procedência do pacote | Implementada |
| v1.0.0 | Diagnósticos ampliados e relatório HTML | Implementada |
| v1.1.0 | Atendimento: relatório da empresa e recomendações | Implementada |
| v1.2 | Assistentes de reparo controlados | Em desenvolvimento |
| v1.3 | Interface gráfica para Windows | Planejada |
| v1.4 | Integrações opcionais Microsoft | Planejada |

> A v0.2 planejada foi entregue como v1.0.0, primeira versão estável. Com a inclusão da v1.1 (atendimento), as versões seguintes passaram a ser: reparos v1.2, interface gráfica v1.3 e integrações v1.4.

> Validação funcional das opções 1 a 4, da gravação em `%LOCALAPPDATA%` e do `-DataFolder` registrada na v0.1.3, em Windows 10 Pro, build 19045. Ainda são recomendados testes em outros ambientes.

---

## v0.1.0 — MVP

- [x] Menu interativo.
- [x] Informações do Windows.
- [x] Diagnóstico básico de rede.
- [x] Teste ICMP.
- [x] Relatórios JSON.
- [x] Logs CSV.
- [x] Documentação técnica.
- [x] Smoke test implementado.
- [x] Registrar validação funcional das opções 1 a 4 no Windows 10 Pro.

## v0.1.1 — Qualidade e estabilidade

- [x] Separar erros de diagnóstico e auditoria.
- [x] Melhorar mensagens de falha.
- [x] Criar testes de unidade com mocks.
- [x] Adicionar validação de entradas.
- [x] Configurar execução automatizada de testes.

## v0.1.2 — Distribuição e organização

- [x] Centralizar informações de versão no manifesto `src/SouzasDesk.psd1`.
- [x] Gravar relatórios e logs em `%LOCALAPPDATA%\SouzasDesk`.
- [x] Permitir pasta de dados personalizada (`-DataFolder`).
- [x] Gerar pacote zip com SHA256.
- [x] Publicar releases automaticamente a partir de tags.
- [x] Testar a sincronização da versão na documentação.
- [x] Definir licença de redistribuição: GPLv3 com termos adicionais da Seção 7 (Issue #11).

### Pendências para versões futuras

- [x] Melhorar gerenciamento de logs (rotação e retenção).
- [ ] Revisão jurídica dos termos adicionais da licença.
- [ ] Migrar testes para Pester 5 com mocks.
- [ ] Validar também no PowerShell 7.
- [ ] Assinar scripts com Authenticode (exige certificado de assinatura de código confiável).

## v0.1.3 — Processo de release e documentação

- [x] Regras do projeto para sessões com IA em `CLAUDE.md` (Issue #26).
- [x] Notas de release sem linhas em branco extras e com bloqueio de esqueleto `- TODO` (Issue #28).
- [x] Script `build/New-SDRelease.ps1` para preparar os arquivos de uma nova versão (Issue #30).
- [x] Seção `[Não lançado]` no CHANGELOG, registrada a cada PR.
- [x] Acentuação padronizada na documentação (Issue #32).
- [x] Validação manual do pacote: opções 1 a 4, gravação em `%LOCALAPPDATA%` e `-DataFolder`.

## v0.1.4 — Procedência do pacote

- [x] Gerar atestado de procedência do zip no workflow de release (Issue #36).
- [x] Verificar o atestado antes de publicar a release.
- [x] Testar em todo PR os controles de segurança dos workflows.
- [x] Documentar a verificação para quem baixa o pacote.

## v1.0.0 — Diagnósticos ampliados (antiga v0.2)

- [x] Diagnóstico de conectividade em etapas.
- [x] Testes de resolução DNS.
- [x] Consulta de serviços Windows.
- [x] Diagnóstico de impressoras.
- [x] Inventário de drivers.
- [x] Informações de armazenamento.
- [x] Consulta de eventos relevantes do sistema.
- [x] Relatório HTML para o cliente, com alertas.
- [x] Rotação e retenção dos relatórios e logs.

As rotinas operam somente em modo de leitura.

## v1.1.0 — Atendimento

- [x] Relatório HTML com acentos, rótulos e estados em português.
- [x] Recomendação ("o que fazer") em cada ponto de atenção.
- [x] Eventos, serviços e drivers em "Detalhes técnicos".
- [x] Identificação da máquina e da empresa no relatório, sem usar o nome do computador.
- [x] Relatório consolidado da empresa com várias máquinas.
- [x] `Iniciar-SouzasDesk.cmd`: dois cliques, sem alterar a política de execução, dados ao lado da ferramenta.
- [ ] Validar o fluxo completo em um atendimento real.

## v1.2 — Manutenção controlada

- [x] Integrar SFC e DISM (DISM /RestoreHealth seguido de SFC /scannow).
- [x] Limpeza de temporários (Lixeira só sob pedido) e destravamento da fila de impressão.
- [x] Rede: limpar cache DNS, renovar IP e redefinir Winsock/TCP-IP.
- [x] Iniciar serviço automático parado e reiniciar dispositivo com erro (classes críticas bloqueadas).
- [x] Criar modo de simulação (`-WhatIf`, exibida antes de cada reparo).
- [x] Verificar privilégios necessários e reabrir como administrador.
- [x] Exigir confirmação antes de mudanças (digitar `SIM`).
- [x] Ponto de restauração antes dos reparos de maior impacto.
- [x] Registrar resultados e falhas (`logs\reparos.csv`).
- [x] Documentar riscos e procedimentos de recuperação.
- [ ] Validar cada reparo em computadores reais (Windows 10 e 11), seguindo `docs/VALIDACAO-REPAROS.md`.

## v1.3 — Interface gráfica

- [ ] Avaliar WPF e alternativas.
- [ ] Definir identidade visual do aplicativo.
- [ ] Criar painel de navegação.
- [ ] Integrar funções PowerShell existentes.
- [ ] Exibir resultados visualmente.
- [ ] Facilitar exportação de relatórios.

## v1.4 — Integrações

- [ ] Estudar integração com Microsoft 365.
- [ ] Avaliar Microsoft Entra ID.
- [ ] Avaliar Microsoft Intune.
- [ ] Definir autenticação e autorização.
- [ ] Implementar controles de privacidade.

As integrações dependerão dos requisitos técnicos, permissões e licenças dos serviços envolvidos.

---

## Critérios para concluir uma versão

Uma entrega deve considerar:

1. Código implementado.
2. Documentação atualizada.
3. Testes executados e resultados registrados.
4. Verificação de segurança.
5. Revisão das alterações Git.
6. Atualização do changelog.

## Acompanhamento

O progresso técnico pode ser acompanhado no [diário de desenvolvimento](DEVLOG.md) e no [histórico de versões](../CHANGELOG.md).
