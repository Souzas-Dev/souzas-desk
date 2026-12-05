#Requires -Version 5.1
<#
.SYNOPSIS
    Testes dos recursos de atendimento: relatorio consolidado da empresa,
    iniciador .cmd e textos do console sem acentos.
.DESCRIPTION
    Usa resumos simulados (sem consultar o Windows) e grava somente em
    pasta temporaria.
#>
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
    throw 'Execute este teste no Windows PowerShell 5.1.'
}

$Root = Split-Path -Parent $PSScriptRoot
Import-Module -Name (Join-Path $Root 'src\SouzasDesk.psd1') -Force -ErrorAction Stop

$Falhas = New-Object System.Collections.ArrayList
function Assert-SD {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        [void]$Falhas.Add($Message)
    }
}

function ConvertTo-TestSummary {
    param([string]$Company, [string]$Label, [object[]]$Alert = @(), [double]$Free = 50)

    [pscustomobject][ordered]@{
        Projeto                 = 'Souzas Desk'
        Empresa                 = $Company
        Rotulo                  = $Label
        Versao                  = Get-SDVersion
        GeradoEm                = (Get-Date).ToString('o')
        Sistema                 = [pscustomobject]@{ Sistema = 'Windows Teste'; MemoriaGB = 8.5; HorasLigado = 2 }
        Conectividade           = [pscustomobject]@{ Etapas = @(); Conclusao = 'Conectividade OK: teste.' }
        Volumes                 = @([pscustomobject]@{ Unidade = 'C:'; PercentLivre = $Free; LivreGB = 10; Situacao = 'OK' })
        Discos                  = @()
        Servicos                = @()
        ServicosAutoParados     = 0
        Impressoras             = [pscustomobject]@{ Total = 1; Offline = 0; ComFilaParada = 0; TemPadrao = $true }
        DispositivosComProblema = @()
        Drivers                 = [pscustomobject]@{ Total = 10; SemAssinatura = 0 }
        DiasEventos             = 7
        Eventos                 = @()
        Erros                   = @()
        Alertas                 = @($Alert)
    }
}

function ConvertTo-TestAlert {
    param([string]$Message, [string]$Advice)
    [pscustomobject]@{ Area = 'Armazenamento'; Mensagem = $Message; Recomendacao = $Advice }
}

$Temp = Join-Path $env:TEMP ('SD-Atendimento-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Temp -Force | Out-Null

try {
    Write-Host '[1/4] Texto do console sem acentos e argumentos de processo...'
    Assert-SD ((ConvertTo-SDPlainText 'Atenção: serviço não respondeu. Área crítica!') -eq 'Atencao: servico nao respondeu. Area critica!') 'ConvertTo-SDPlainText nao removeu os acentos.'
    Assert-SD ((ConvertTo-SDPlainText '') -eq '') 'Texto vazio deveria continuar vazio.'
    Assert-SD ((ConvertTo-SDPlainText 'Sem acento 123') -eq 'Sem acento 123') 'Texto sem acento deveria ficar igual.'
    Assert-SD ((ConvertTo-SDCommandArgument 'D:\Suporte\') -eq '"D:\Suporte\\"') 'Barra final deveria ser dobrada em argumento.'
    Assert-SD ((ConvertTo-SDCommandArgument 'C:\') -eq '"C:\\"') 'Raiz de unidade deveria dobrar barra final.'
    Assert-SD ((ConvertTo-SDCommandArgument 'Tech "A"') -eq '"Tech \"A\""') 'Aspas internas deveriam ser escapadas.'
    Assert-SD ((ConvertTo-SDCommandArgument '') -eq '""') 'Texto vazio deveria virar aspas vazias.'

    Write-Host '[2/4] Relatorio consolidado da empresa...'
    $Advice = 'Libere espaço em disco.'
    $Older = ConvertTo-TestSummary -Company 'Clínica São José' -Label 'Recepção' -Alert @(ConvertTo-TestAlert 'Versao antiga' 'Nao deve aparecer.')
    $null = Export-SDHtmlReport -Summary $Older -DataFolder $Temp
    Start-Sleep -Milliseconds 20
    $Machines = @(
        (ConvertTo-TestSummary -Company 'Clínica São José' -Label 'Recepção' -Free 5 -Alert @(ConvertTo-TestAlert 'Unidade C: com 5% livre.' $Advice)),
        (ConvertTo-TestSummary -Company 'clínica são josé ' -Label 'Financeiro <b>' -Free 8 -Alert @(ConvertTo-TestAlert 'Unidade C: com 8% livre.' $Advice)),
        (ConvertTo-TestSummary -Company 'Clínica São José' -Label ''),
        (ConvertTo-TestSummary -Company 'Outra Empresa' -Label 'Caixa')
    )
    foreach ($Machine in $Machines) {
        $null = Export-SDHtmlReport -Summary $Machine -DataFolder $Temp
        Start-Sleep -Milliseconds 20
    }

    $Saved = @(Get-SDSavedDiagnostic -DataFolder $Temp -Company 'CLÍNICA SÃO JOSÉ')
    Assert-SD ($Saved.Count -eq 4) "Esperados 4 diagnosticos da empresa (com a versao antiga), obtidos $($Saved.Count)."

    $Path = Export-SDCompanyReport -DataFolder $Temp -Company 'Clínica São José' -Technician 'Souzas Dev'
    Assert-SD ((Split-Path -Leaf $Path) -match '^empresa-clinica-sao-jose-\d{8}-\d{6}-\d{3}\.html$') "Nome do arquivo inesperado: $(Split-Path -Leaf $Path)"
    $Html = [System.IO.File]::ReadAllText($Path)
    Assert-SD $Html.Contains('Relatório consolidado da empresa') 'Titulo do consolidado ausente.'
    Assert-SD $Html.Contains('Clínica São José') 'Nome da empresa ausente.'
    Assert-SD $Html.Contains('3 máquina(s) analisada(s)') 'Deveria contar 3 maquinas (a repetida vale uma vez).'
    Assert-SD (-not $Html.Contains('Versao antiga')) 'Diagnostico antigo da mesma maquina nao deveria aparecer.'
    Assert-SD (-not $Html.Contains('Caixa')) 'Maquina de outra empresa nao deveria aparecer.'
    Assert-SD $Html.Contains('Financeiro &lt;b&gt;') 'Rotulo da maquina nao foi escapado.'
    Assert-SD ($Html -notmatch '<b>') 'HTML contem tag injetada pelo rotulo.'
    Assert-SD $Html.Contains('Sem identificação 1') 'Maquina sem rotulo deveria ser identificada.'
    Assert-SD $Html.Contains('Financeiro &lt;b&gt;, Recepção') 'Recomendacao deveria agrupar as maquinas afetadas.'
    Assert-SD $Html.Contains('8,5') 'Numeros deveriam usar virgula decimal.'
    Assert-SD $Html.Contains('By Souzas Dev') 'Consolidado sem a atribuicao By Souzas Dev.'
    Assert-SD $Html.Contains('Content-Security-Policy') 'Consolidado sem Content-Security-Policy.'

    $Missing = $false
    try { $null = Export-SDCompanyReport -DataFolder $Temp -Company 'Empresa Inexistente' } catch { $Missing = $true }
    Assert-SD $Missing 'Empresa sem diagnosticos deveria gerar erro.'

    $Empty = $false
    try { $null = Export-SDCompanyReport -DataFolder (Join-Path $Temp 'vazia') -Company 'X' } catch { $Empty = $true }
    Assert-SD $Empty 'Pasta sem diagnosticos deveria gerar erro.'

    Write-Host '[3/4] Diagnostico JSON invalido e ignorado...'
    Set-Content -LiteralPath (Join-Path $Temp 'reports\diagnostico-20260101-000000-000.json') -Value '{ invalido'
    $Warnings = @()
    $Again = @(Get-SDSavedDiagnostic -DataFolder $Temp -Company 'Outra Empresa' -WarningVariable Warnings -WarningAction SilentlyContinue)
    Assert-SD ($Again.Count -eq 1) 'Arquivo invalido nao deveria impedir a leitura dos demais.'
    Assert-SD ($Warnings.Count -eq 1) 'Arquivo invalido deveria gerar um aviso.'

    Write-Host '[4/4] Iniciador Iniciar-SouzasDesk.cmd...'
    $CmdPath = Join-Path $Root 'Iniciar-SouzasDesk.cmd'
    Assert-SD (Test-Path -LiteralPath $CmdPath -PathType Leaf) 'Iniciar-SouzasDesk.cmd ausente.'
    if (Test-Path -LiteralPath $CmdPath -PathType Leaf) {
        $Bytes = [System.IO.File]::ReadAllBytes($CmdPath)
        $Cmd = [System.Text.Encoding]::ASCII.GetString($Bytes)
        Assert-SD (-not ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF)) 'O .cmd nao pode ter BOM (o cmd.exe le o BOM como comando).'
        Assert-SD ($Cmd -match "`r`n" -and $Cmd -notmatch "[^`r]`n") 'O .cmd deve usar CRLF.'
        Assert-SD ($Cmd -match 'SPDX-License-Identifier: GPL-3\.0-only') 'O .cmd sem cabecalho SPDX.'
        Assert-SD ($Cmd -match 'By Souzas Dev') 'O .cmd sem a atribuicao By Souzas Dev.'
        Assert-SD ($Cmd -match 'powershell\.exe -NoProfile -ExecutionPolicy Bypass -File "%SD_ROOT%Start-SouzasDesk\.ps1"') 'O .cmd deve abrir o Windows PowerShell 5.1 com Bypass somente no processo.'
        Assert-SD ($Cmd -match '-DataFolder "%SD_ROOT%dados"') 'O .cmd deve gravar na pasta dados ao lado da ferramenta.'
        Assert-SD ($Cmd -match 'set "PSModulePath="') 'O .cmd deve limpar o PSModulePath herdado.'
        Assert-SD ($Cmd -notmatch '(?i)Set-ExecutionPolicy') 'O .cmd nao pode alterar a politica de execucao da maquina.'
        Assert-SD ($Cmd -match '(?i)setlocal') 'O .cmd deve isolar as variaveis com setlocal.'
    }
}
finally {
    Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) de atendimento."
}

Write-Host 'PASSOU: relatorio consolidado, iniciador .cmd e console.' -ForegroundColor Green
