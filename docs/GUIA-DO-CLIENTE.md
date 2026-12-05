# Guia do cliente — Souzas Desk

Guia de uso para técnicos e empresas que usam o **Souzas Desk** no atendimento a computadores Windows.

O Souzas Desk faz **somente diagnóstico**: ele lê informações do Windows e não altera configurações, não instala nada e não envia dados para servidores.

---

## 1. Requisitos

- Windows 10 ou Windows 11.
- Windows PowerShell 5.1 (já vem no Windows).
- Conta de usuário comum. Não é preciso ser administrador.

## 2. Instalação

1. Baixe `SouzasDesk-vX.Y.Z.zip` e `SouzasDesk-vX.Y.Z.zip.sha256`.
2. Confira o SHA256 e, se tiver o GitHub CLI, o atestado de procedência (veja o [README](../README.md#opção-a--baixar-a-release-recomendado)).
3. Desbloqueie e extraia:

```powershell
Unblock-File .\SouzasDesk-vX.Y.Z.zip
Expand-Archive .\SouzasDesk-vX.Y.Z.zip -DestinationPath .\SouzasDesk
cd .\SouzasDesk
```

Em computadores gerenciados por empresa, peça autorização ao responsável antes de executar.

## 3. Uso rápido

Dê dois cliques em **`Iniciar-SouzasDesk.cmd`**. Escolha a opção **12**, informe a empresa e uma identificação para a máquina (ex.: "Recepção") e aguarde cerca de um minuto. O relatório HTML fica pronto e a ferramenta pergunta se deve abri-lo.

Para colocar o nome do técnico ou da sua empresa no relatório, abra pelo terminal:

```powershell
.\Start-SouzasDesk.ps1 -Technician 'Nome da sua empresa'
```

## 3.1 Atendimento a uma empresa (várias máquinas)

1. Copie a pasta do Souzas Desk para um pendrive.
2. Em cada computador, rode `Iniciar-SouzasDesk.cmd` direto do pendrive e escolha a opção **12**. A empresa digitada na primeira máquina é sugerida nas seguintes; basta informar a identificação de cada máquina.
3. Os relatórios ficam na pasta `dados` do pendrive. Nada é gravado no computador do cliente.
4. Na última máquina (ou no seu computador, com o mesmo pendrive), escolha a opção **13** para gerar o **relatório consolidado da empresa**: visão geral de todas as máquinas, pontos de atenção e o que fazer em cada uma.
5. Se repetir o diagnóstico de uma máquina com a mesma identificação, o consolidado usa o mais recente.

O pendrive passa a guardar dados técnicos de clientes: mantenha-o em local seguro e apague os relatórios depois de entregar.

## 4. Opções do menu

| Opção | O que faz | Quando usar |
|---|---|---|
| 1 | Windows, processador, memória e tempo ligado | Primeiro contato com o computador |
| 2 | Interfaces de rede, IPv4, gateway e DNS | Conferir a configuração de rede |
| 3 | Ping para um destino digitado | Testar um servidor ou site específico |
| 4 | Relatório JSON resumido | Integração com planilhas ou sistemas |
| 5 | Conectividade em etapas com conclusão | "A internet não funciona" |
| 6 | Resolução de um nome no DNS | Sites que não abrem pelo nome |
| 7 | Serviços-chave e automáticos parados | Lentidão, impressão, atualização, áudio |
| 8 | Impressoras, offline e fila parada | "A impressora não imprime" |
| 9 | Dispositivos com erro e drivers | Hardware que não funciona |
| 10 | Espaço livre e saúde dos discos | Lentidão, falta de espaço, disco com defeito |
| 11 | Erros e eventos críticos recentes | Travamentos, reinícios inesperados |
| 12 | Tudo acima + relatório HTML | Atendimento completo e registro para o cliente |
| 13 | Relatório consolidado da empresa | Fechar o atendimento de várias máquinas |

## 5. Como ler o relatório HTML

- **Resumo:** lista os pontos de atenção e a **recomendação** de cada um. Sem alertas, o quadro fica verde.
- **Situação:** OK (verde), alertas (vermelho) e Ignorado/Desativado (cinza, apenas informativo).
- **Detalhes técnicos:** serviços, drivers e eventos ficam no fim do relatório, para o técnico.
- **Serviços automáticos parados:** alguns serviços do Windows iniciam sob demanda e param sozinhos. O número é um indício, não um defeito confirmado.
- **Gateway sem resposta:** alguns roteadores bloqueiam ping. Se o HTTPS estiver `OK`, a conexão funciona.
- **Eventos:** aparecem agrupados por origem e Id, sem as mensagens. Para ver as mensagens, use a opção 11 no próprio computador.

O relatório pode ser impresso ou salvo em PDF pelo navegador (Ctrl+P).

## 6. Onde ficam os arquivos

Com o `Iniciar-SouzasDesk.cmd`, na pasta `dados` ao lado da ferramenta. Pelo terminal, sem `-DataFolder`, em `%LOCALAPPDATA%\SouzasDesk`:

```text
dados\  (ou %LOCALAPPDATA%\SouzasDesk\)
|-- reports\   relatorios HTML, diagnosticos JSON e relatorios da empresa
|-- logs\      acoes.csv (somente codigo da acao, status e horario)
`-- ultima-empresa.txt
```

- Relatórios e logs arquivados com mais de 90 dias são removidos ao iniciar. Para mudar: `-RetentionDays 30`; para desativar: `-RetentionDays 0`.
- Para gravar em outra pasta: `-DataFolder 'D:\Suporte\SouzasDesk'`.

## 7. Privacidade

Os relatórios **não** incluem IP, nome do computador, usuário, nomes de impressora nem mensagens de eventos. Ainda assim, contêm características técnicas do computador: revise antes de enviar a terceiros. Detalhes na [política de segurança](SEGURANCA.md).

## 8. O que o Souzas Desk não faz

- Não corrige problemas automaticamente.
- Não instala, atualiza nem remove drivers ou programas.
- Não para, inicia nem altera serviços.
- Não acessa outros computadores.

## 9. Licença e garantia

O Souzas Desk é software livre sob a GNU GPLv3 com termos adicionais (veja `LICENSE` e `NOTICE`). Você pode usar, estudar, modificar e redistribuir nas condições da licença, preservando a atribuição **By Souzas Dev**. O programa é fornecido **sem qualquer garantia**.

## 10. Suporte

Problemas e sugestões podem ser relatados nas [Issues do repositório](https://github.com/Souzas-Dev/souzas-desk/issues). Não inclua relatórios com dados de clientes nas Issues.
