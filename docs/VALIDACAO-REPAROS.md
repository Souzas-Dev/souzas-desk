# Roteiro de validação dos reparos — Souzas Desk

Roteiro para validar o assistente de reparo (opção 14) **de verdade**, como administrador, antes de publicar uma versão ou de usar em clientes.

Os testes automáticos (`tests/Repair.Tests.ps1`) não executam nenhum reparo real: eles trocam as ações por um gravador. Este roteiro cobre o que eles não cobrem, ou seja, o efeito real no Windows.

---

## 0. Antes de começar

| Item | Como conferir |
|---|---|
| Computador de teste (de preferência o seu, não o de um cliente) | — |
| Arquivos importantes com backup | — |
| Código da branch ou do pacote a validar | `git log --oneline -1` |
| Proteção do Sistema ativa no disco C: (para o ponto de restauração) | Painel de Controle > Sistema > Proteção do Sistema |

Abra o **Windows PowerShell 5.1 como administrador** (botão direito em "Windows PowerShell" > Executar como administrador) e vá até a pasta do projeto:

```powershell
cd "C:\Users\<seu usuario>\Desktop\Souzas Dev\Github\souzas-desk"
```

Use uma pasta de dados só para a validação, para o registro ficar separado:

```powershell
$Dados = "$env:TEMP\SD-Validacao"
powershell -NoProfile -ExecutionPolicy Bypass -File .\Start-SouzasDesk.ps1 -DataFolder $Dados
```

O `-ExecutionPolicy Bypass` vale só para esse processo; não muda a política da máquina.

**Confira no menu:** deve aparecer `Sessao: ADMINISTRADOR`. Se aparecer `usuario comum`, feche e abra o PowerShell como administrador.

---

## 1. Ordem recomendada

Do mais seguro ao mais demorado. Em todos: escolha a opção **14**, confira a **simulação**, digite **SIM** e responda **s** em "Rodar o diagnóstico de novo".

| # | Reparo | Por que nesta máquina | Risco aqui |
|---|---|---|---|
| 1 | Limpar o cache DNS | Seguro e rápido | Nenhum |
| 2 | Limpar arquivos temporários (responda **N** para a Lixeira) | Há arquivos antigos no TEMP | Nenhum: só temporários com mais de 24 h |
| 3 | Destravar a fila de impressão | Valida parar e iniciar o spooler | Trabalhos na fila são apagados |
| 4 | Reiniciar dispositivo com erro | O áudio está com erro (código 10) | O áudio pode continuar sem funcionar |
| 5 | Renovar o endereço IP | Valida o `ipconfig /renew` | A internet cai por alguns segundos |
| 6 | Iniciar serviço automático parado (opcional) | Escolha um serviço de atualização (ex.: `edgeupdate`, `gupdate`) | Baixo |
| 7 | Reparar arquivos do Windows (opcional) | Valida DISM e SFC | Demora de 15 a 60 minutos |

**Não valide nesta máquina:** "Redefinir Winsock e TCP/IP". Ele pode apagar configurações de rede (inclusive as dos adaptadores virtuais do Hyper-V/WSL). Valide em uma máquina virtual ou em um computador sem configurações manuais de rede.

---

## 2. O que conferir em cada reparo

### 2.1 Limpar o cache DNS

- **Simulação:** `What if: ... "Limpar" no destino "Cache DNS"`.
- **Resultado esperado:** `OK - Cache DNS limpo.`
- **Conferir no Windows:**

  ```powershell
  (Get-DnsClientCache | Measure-Object).Count
  ```

  O número deve ser pequeno logo após o reparo (o cache volta a encher com o uso).

### 2.2 Limpar arquivos temporários

- **Simulação:** mostra a quantidade e o tamanho (ex.: `Apagar 214 arquivo(s) temporario(s), 226,4 MB`).
- **Resultado esperado:** `OK - N arquivo(s) apagado(s), X MB liberados; M em uso ignorado(s).` Arquivos em uso são normais.
- **Conferir no Windows:**

  ```powershell
  @(Get-ChildItem $env:TEMP -Recurse -File -Force -ErrorAction SilentlyContinue |
      Where-Object { $_.LastWriteTime -lt (Get-Date).AddHours(-24) }).Count
  ```

  O número deve ser próximo da quantidade "em uso ignorado(s)".
- **A Lixeira não deve ter mudado** (você respondeu N).

### 2.3 Destravar a fila de impressão

- **Simulação:** `Parar o spooler, apagar N arquivo(s) da fila e iniciar o spooler`.
- **Resultado esperado:** `OK - Spooler reiniciado; N arquivo(s) da fila apagado(s).`
- **Conferir no Windows:** o spooler tem que estar rodando.

  ```powershell
  Get-Service Spooler | Select-Object Status, StartType
  ```

  Esperado: `Running` e `Automatic`. Imprima uma página no "Microsoft Print to PDF" para confirmar.

### 2.4 Reiniciar dispositivo com erro

- Na lista, escolha **Dispositivo de High Definition Audio**.
- **Simulação:** `Desativar e reativar o dispositivo`.
- **Resultados possíveis (os dois são válidos para a validação):**
  - `OK - Dispositivo reiniciado e funcionando.`
  - `FALHA - O dispositivo continua com erro...`: o reparo rodou, mas o problema é de driver ou hardware. Isso também valida o caminho de falha.
- **Ponto de restauração:** antes de executar deve aparecer `Ponto de restauração criado.` (ou o aviso de que já existe um das últimas 24 horas). Se aparecer falha, a ferramenta deve pedir **SIM** de novo.
- **Conferir no Windows:**

  ```powershell
  Get-CimInstance Win32_PnPEntity -Filter "ConfigManagerErrorCode <> 0" |
      Select-Object Name, ConfigManagerErrorCode
  Get-ComputerRestorePoint | Select-Object -Last 1 Description, CreationTime
  ```

  O dispositivo **não pode ficar desativado** (código 22). Se ficar, reative pelo Gerenciador de Dispositivos e anote como falha da validação.

### 2.5 Renovar o endereço IP

- A ferramenta avisa que a conexão pode cair.
- **Resultado esperado:** `OK - Endereço IP renovado.`
- **Conferir no Windows:** a internet volta em alguns segundos (abra um site).

### 2.6 Iniciar serviço automático parado (opcional)

- **Resultado esperado:** `OK - Serviço iniciado.` Alguns serviços param sozinhos logo depois; isso é normal e não é falha da ferramenta.

### 2.7 Reparar arquivos do Windows (opcional)

- Não feche a janela. A saída do DISM e do SFC aparece no próprio console.
- **Resultado esperado:** `OK - DISM terminou com código 0 e SFC com código 0.`
- Sem internet, o DISM pode falhar: isso valida o caminho de `FALHA`.

---

## 3. Testes de segurança (obrigatórios)

| Teste | Como fazer | Esperado |
|---|---|---|
| Cancelar | Em qualquer reparo, digite `sim` (minúsculo) ou só Enter | `Reparo cancelado. Nada foi alterado.` |
| Sem administrador | Abra o menu num PowerShell comum, opção 14, recuse reabrir | Reparos com "admin" não executam; só a limpeza do usuário |
| Reabrir elevado | No PowerShell comum, opção 14, responda **s** | Aparece o aviso do Windows (UAC) e abre uma nova janela com `Sessao: ADMINISTRADOR` |
| Classe protegida | (não há como forçar pelo menu) | Discos, teclado e mouse nunca aparecem na lista de dispositivos |

---

## 4. Registro e resultado

Ao terminar, rode e guarde a saída:

```powershell
Import-Csv "$Dados\logs\reparos.csv" | Format-Table -AutoSize
Get-Content "$Dados\logs\acoes.csv"
```

Preencha e envie para registro no DEVLOG:

| # | Reparo | Resultado (OK/FALHA/NÃO EXECUTADO) | Observação |
|---|---|---|---|
| 1 | Cache DNS | | |
| 2 | Temporários | | |
| 3 | Fila de impressão | | |
| 4 | Dispositivo com erro | | |
| 5 | Renovar IP | | |
| 6 | Serviço parado (opcional) | | |
| 7 | DISM + SFC (opcional) | | |
| — | Cancelar | | |
| — | Sem administrador | | |
| — | Reabrir elevado | | |

Ambiente: Windows ______, build ______, data ______.

---

## 5. Se algo der errado

- **Desfazer pelo Windows:** `rstrui.exe` > escolha o ponto "Souzas Desk - antes de ...".
- **Spooler parado:** `Start-Service Spooler` (PowerShell como administrador).
- **Dispositivo desativado:** Gerenciador de Dispositivos > botão direito > Habilitar dispositivo.
- **Sem internet após renovar o IP:** `ipconfig /renew` de novo ou reinicie o roteador.
- Registre o problema em uma Issue, **sem** colar IPs, nomes de computador ou usuários.
