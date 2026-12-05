# Segurança e privacidade — Souzas Desk

Política técnica de segurança do **Souzas Desk** (atualizada com o assistente de reparo da v1.2).

## 1. Princípios

O projeto segue os princípios de:

- Privilégios mínimos.
- Diagnóstico antes de intervenção.
- Execução local e transparente.
- Proteção de informações técnicas.
- Registro controlado das operações.
- Consentimento explícito antes de qualquer ação que modifique o sistema.

## 2. Escopo

As opções 1 a 13 realizam somente consultas e diagnósticos, sem privilégios administrativos.

A opção 14 (assistente de reparo, v1.2) pode, **somente quando o usuário escolhe e digita `SIM`**:

- Apagar arquivos temporários com mais de 24 horas e, se pedido, esvaziar a Lixeira.
- Parar o spooler, apagar trabalhos de impressão travados e iniciar o spooler.
- Limpar o cache DNS, renovar o IP (DHCP) e redefinir Winsock e TCP/IP.
- Iniciar um serviço automático parado.
- Desativar e reativar um dispositivo com erro.
- Executar DISM /RestoreHealth e SFC /scannow.

Nunca executa: instalação de programas ou drivers, reparos em disco (chkdsk), alterações diretas no registro do Windows nem execução remota de comandos.

## 3. Coleta de informações

### Informações consultadas

O programa pode consultar:

- Versão e build do Windows.
- Processador e memória.
- Tempo de atividade.
- Interfaces de rede.
- IPv4, gateway e DNS.

As informações de rede podem aparecer diretamente no terminal.

### Relatórios JSON

Os relatórios omitem IP, gateway, DNS, hostname, usuário, MAC e nome de interface.

Entretanto, ainda contêm características técnicas do computador e não devem ser considerados completamente anônimos.

### Relatório HTML

O relatório HTML (opção 12) segue as mesmas regras e também omite nomes de impressora (impressoras de rede costumam incluir o nome do servidor) e mensagens de eventos (podem conter usuário ou nome do computador). Os eventos aparecem apenas agrupados por origem e Id.

Nomes de dispositivos, modelos de disco e letras de unidade aparecem, porque são necessários para o diagnóstico. Todo texto é escapado antes de entrar no HTML, e o arquivo não carrega scripts nem recursos externos.

### Diagnósticos salvos e relatório da empresa

Cada relatório HTML vem acompanhado de `diagnostico-*.json` com o mesmo conteúdo, usado pelo relatório consolidado da empresa. O nome da empresa e a identificação da máquina são digitados pelo técnico; o nome do computador nunca é usado. Em pendrive, esses arquivos são dados técnicos de clientes: guarde o pendrive com cuidado e apague os relatórios depois da entrega.

### Iniciador `.cmd` e política de execução

O `Iniciar-SouzasDesk.cmd` executa `powershell.exe -ExecutionPolicy Bypass -File Start-SouzasDesk.ps1`. O `Bypass` vale **somente para aquele processo**: a política de execução do Windows não é alterada e, quando definida por Group Policy (computadores gerenciados), continua prevalecendo. A política de execução não é uma barreira de segurança contra código malicioso; ela evita a execução acidental de scripts. Por isso confira o SHA256 e o atestado do pacote antes de usar.

### Testes de rede automáticos

O diagnóstico em etapas (opção 5 e opção 12) envia ping ao gateway e a `1.1.1.1`, consulta o DNS configurado e abre uma conexão TCP na porta 443 com `www.microsoft.com`. Nenhum dado do computador é enviado nessas conexões.

## 4. Auditoria local

O arquivo:

```text
%LOCALAPPDATA%\SouzasDesk\logs\acoes.csv
```

Registra apenas:

- Data e horário.
- Código da operação.
- Status da operação.

O registro não inclui nomes de usuário, IPs ou destino do ping.

## 5. Armazenamento

Os arquivos de saída são criados, por padrão, em:

```text
%LOCALAPPDATA%\SouzasDesk\
|-- reports\
`-- logs\
```

A pasta fica no perfil do usuário, fora da pasta do código, e não exige privilégios administrativos. O parâmetro `-DataFolder` permite indicar outro local; escolha uma pasta com acesso restrito a quem deve ler os relatórios.

Versões até a v0.1.1 gravavam em `data\` dentro do projeto; essa pasta continua excluída do Git pelo `.gitignore`.

Isso não equivale a criptografia ou controle de acesso.

Quem possuir acesso autorizado aos arquivos locais poderá visualizar seu conteúdo.

## 6. Operações de rede

O teste de conectividade envia pacotes ICMP ao destino informado pelo usuário.

O código realiza uma validação básica do texto recebido, mas não oferece garantia completa de validade de nomes ou endereços.

O teste não implementa varredura de rede.

Uma falha de ping pode ocorrer por filtros de firewall, indisponibilidade de ICMP ou problemas de conectividade.

## 7. Execução de scripts

Revise o conteúdo dos scripts antes de executá-los.

Consulte a política do PowerShell:

```powershell
Get-ExecutionPolicy -List
```

Não contorne políticas de execução definidas por empresas, escolas ou administradores de TI.

A política de execução não substitui auditoria do código.

### Pacotes da release

Cada release publica `SouzasDesk-vX.Y.Z.zip` e o arquivo `.sha256` correspondente, gerados pelo GitHub Actions a partir da tag.

Antes de executar:

1. Baixe apenas da página oficial de releases do repositório.
2. Compare o hash: `(Get-FileHash .\SouzasDesk-vX.Y.Z.zip -Algorithm SHA256).Hash.ToLower()` deve ser igual ao conteúdo do `.sha256`.
3. A partir da v0.1.4, confira o atestado de procedência com o GitHub CLI: `gh attestation verify .\SouzasDesk-vX.Y.Z.zip --repo Souzas-Dev/souzas-desk`.
4. Só então use `Unblock-File` no zip e extraia.

O SHA256 detecta download corrompido, mas fica na mesma página do zip: quem conseguisse trocar o zip publicado também trocaria o hash.

O atestado de procedência cobre esse caso. Ele é assinado pelo Sigstore com a identidade OIDC do workflow de release e prova que o zip foi gerado por `.github/workflows/release.yml`, neste repositório, a partir da tag da versão. O workflow verifica o atestado antes de publicar a release.

O atestado não identifica o autor por certificado de assinatura de código: os scripts ainda não são assinados com Authenticode.

### Controles do pipeline

- Permissões padrão `contents: read` nos workflows; escrita (`contents`, `id-token`, `attestations`) somente no job que publica a release.
- `actions/checkout` sem persistir credenciais.
- Action de atestado fixada pelo SHA do commit da versão.
- PSScriptAnalyzer verificado por versão e assinatura Authenticode das DLLs.
- `tests/Workflow.Tests.ps1` confere esses controles em todo PR.

## 8. Uso corporativo

Antes de executar a ferramenta em dispositivos gerenciados:

1. Solicite autorização da equipe responsável.
2. Verifique as políticas de segurança locais.
3. Evite expor informações internas.
4. Revise relatórios antes de compartilhar.
5. Não publique dados de clientes, pacientes ou funcionários.

## 9. Limitações conhecidas

- Não há criptografia específica para os arquivos gerados.
- Não existe gerenciamento de permissões dentro do aplicativo.
- A retenção remove somente arquivos do próprio Souzas Desk; arquivos copiados para outros locais não são controlados.
- Os scripts não possuem assinatura digital (Authenticode).
- A validação do destino ICMP é básica.
- Os testes automatizados ainda precisam de maior cobertura.
- A validação funcional foi registrada em uma configuração de Windows (ver DEVLOG).

## 10. Controles do assistente de reparo

| Controle | Como funciona |
|---|---|
| Separação | Toda ação que altera o Windows está em `Repair.psm1`; os diagnósticos não importam nada que altere o sistema |
| Simulação | Cada reparo suporta `-WhatIf`; o menu mostra a simulação antes de pedir confirmação |
| Confirmação | É preciso digitar `SIM` (maiúsculas); qualquer outra resposta cancela |
| Privilégios | Reparos que exigem administrador recusam rodar sem elevação; o menu oferece reabrir elevado (UAC) |
| Ponto de restauração | Criado antes de redefinir a rede, reiniciar dispositivo e reparar o sistema; sem ele, é preciso confirmar de novo |
| Riscos | Cada reparo informa risco, necessidade de reinício e tempo; avisos extras para IP fixo, acesso remoto e Lixeira |
| Limites | Só serviços automáticos parados; nunca reinicia discos, controladoras, teclado, mouse ou dispositivos do sistema |
| Falhas | O spooler e o dispositivo são reativados mesmo se o passo anterior falhar (`finally`) |
| Registro | `logs\reparos.csv` com data, reparo, alvo, resultado e detalhe (sem IP, usuário ou nome do computador) |
| Testes | `tests/Repair.Tests.ps1` substitui as ações reais por um gravador; a CI nunca altera o Windows |

### Recuperação

- **Ponto de restauração:** `rstrui.exe` ou Painel de Controle > Recuperação > Abrir a Restauração do Sistema. O Windows cria no máximo um ponto a cada 24 horas; nesse caso vale o mais recente.
- **Rede redefinida:** reconfigure IP fixo, proxy e VPN anotados antes; o assistente lista os adaptadores físicos com IP fixo antes de executar.
- **Não recuperável:** arquivos temporários apagados, Lixeira esvaziada e trabalhos de impressão removidos.

## 11. Comunicação de problemas

Problemas gerais podem ser relatados nas Issues do repositório:

https://github.com/Souzas-Dev/souzas-desk/issues

Não inclua senhas, tokens, dados pessoais ou informações de ambientes de terceiros em Issues públicas.

---

**Aviso:** o Souzas Desk é um projeto em desenvolvimento. A documentação descreve o comportamento previsto da versão atual, não representa certificação de segurança nem homologação em todos os ambientes Windows.