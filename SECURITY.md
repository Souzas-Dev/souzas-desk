# Política de segurança

## Versões

| Versão | Situação |
|---|---|
| 1.2.x | Versão estável atual (diagnóstico + reparo controlado) |
| 1.0.x - 1.1.x | Versões anteriores (somente leitura) |

A inclusão de uma versão nesta tabela não
representa homologação de segurança.

## Comunicação de vulnerabilidades

Não publique credenciais, informações privadas
ou detalhes exploráveis em Issues públicas.

Utilize o Private Vulnerability Reporting do GitHub
se estiver habilitado para o repositório.

Se não estiver disponível, solicite ao mantenedor
um canal privado sem revelar os detalhes da falha.

## Princípios

- Privilégios mínimos.
- Revisão antes de executar scripts.
- Diagnósticos seguros por padrão.
- Proteção de informações locais.
- Reparos só com simulação prévia, confirmação digitada e registro (opção 14).

## Limitações

A ferramenta ainda não possui auditoria de segurança independente nem validação completa de campo em todos os ambientes Windows 10 e 11. Os reparos da v1.2 (opção 14) ainda aguardam validação manual completa como administrador conforme `docs/VALIDACAO-REPAROS.md`.

Consulte docs/SEGURANCA.md para detalhes técnicos.
