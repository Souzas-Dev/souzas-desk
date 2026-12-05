# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Exporta relatorios JSON locais com informacoes reduzidas.
#>

Import-Module -Name (Join-Path $PSScriptRoot 'AppInfo.psm1') -ErrorAction Stop

function Export-SDReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject] $SystemInfo,
        [object[]] $NetworkInfo = @(),
        [Parameter(Mandatory = $true)][string] $DataFolder
    )

    if ([string]::IsNullOrWhiteSpace([string]$SystemInfo.Sistema)) {
        throw 'Dados de sistema incompletos: campo Sistema obrigatorio.'
    }

    $ReportsFolder = Join-Path $DataFolder 'reports'
    if (-not (Test-Path -LiteralPath $ReportsFolder -PathType Container)) {
        New-Item -Path $ReportsFolder -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }

    # Nao inclui IP, gateway, DNS, username, hostname nem nome de interface.
    $Report = [pscustomobject][ordered]@{
        Projeto                 = 'Souzas Desk'
        Versao                  = Get-SDVersion
        GeradoEm                = (Get-Date).ToString('o')
        Sistema                 = $SystemInfo.Sistema
        VersaoWindows           = $SystemInfo.Versao
        BuildWindows            = $SystemInfo.Build
        Arquitetura             = $SystemInfo.Arquitetura
        Processador             = $SystemInfo.Processador
        MemoriaGB               = $SystemInfo.MemoriaGB
        HorasLigado             = $SystemInfo.HorasLigado
        InterfacesIPv4Ativas    = @($NetworkInfo).Count
        Aviso                   = 'Dados tecnicos locais; revisar antes de compartilhar.'
    }

    $FileName = 'relatorio-{0}.json' -f (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
    $Path = Join-Path $ReportsFolder $FileName
    $Report | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop

    return $Path
}

function ConvertTo-SDHtmlText {
    # Funcao interna (nao exportada): escapa texto para HTML.
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ''
    }
    return [System.Net.WebUtility]::HtmlEncode([string]$Value)
}

function ConvertTo-SDHtmlTable {
    # Funcao interna (nao exportada): tabela HTML escapada a partir de objetos.
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Rows,
        [string]$EmptyText = 'Nenhum item encontrado.'
    )

    $Items = @($Rows | Where-Object { $null -ne $_ })
    if ($Items.Count -eq 0) {
        return ('<p class="vazio">{0}</p>' -f (ConvertTo-SDHtmlText $EmptyText))
    }

    $Columns = @($Items[0].PSObject.Properties | ForEach-Object { $_.Name })
    $Builder = New-Object System.Text.StringBuilder
    [void]$Builder.Append('<table><thead><tr>')
    foreach ($Column in $Columns) {
        [void]$Builder.AppendFormat('<th>{0}</th>', (ConvertTo-SDHtmlText $Column))
    }
    [void]$Builder.Append('</tr></thead><tbody>')
    foreach ($Item in $Items) {
        [void]$Builder.Append('<tr>')
        foreach ($Column in $Columns) {
            $Cell = $Item.$Column
            $Class = ''
            if ($Column -eq 'Situacao' -or $Column -eq 'Resultado' -or $Column -eq 'Saude') {
                switch -Regex ([string]$Cell) {
                    '^(OK|Healthy)$' { $Class = ' class="ok"' }
                    '^(IGNORADO|DESATIVADO)$' { $Class = ' class="info"' }
                    default { $Class = ' class="alerta"' }
                }
            }
            if ($Cell -is [bool]) {
                $Cell = if ($Cell) { 'Sim' } else { 'Nao' }
            }
            [void]$Builder.AppendFormat('<td{0}>{1}</td>', $Class, (ConvertTo-SDHtmlText $Cell))
        }
        [void]$Builder.Append('</tr>')
    }
    [void]$Builder.Append('</tbody></table>')
    return $Builder.ToString()
}

function Export-SDHtmlReport {
    <#
    .SYNOPSIS
        Gera um relatorio HTML legivel para o cliente a partir do resumo de diagnostico.
    .DESCRIPTION
        O arquivo e autocontido (CSS embutido, sem scripts nem recursos externos)
        e nao contem IP, nome do computador, usuario nem mensagens de eventos.
    .PARAMETER Summary
        Objeto retornado por Get-SDDiagnosticSummary.
    .PARAMETER DataFolder
        Pasta de dados; o arquivo vai para a subpasta reports.
    .PARAMETER Technician
        Nome opcional do tecnico ou empresa responsavel, exibido no cabecalho.
    .OUTPUTS
        System.String (caminho do arquivo)
    .EXAMPLE
        Export-SDHtmlReport -Summary (Get-SDDiagnosticSummary) -DataFolder $env:TEMP
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true)][psobject] $Summary,
        [Parameter(Mandatory = $true)][string] $DataFolder,
        [ValidateLength(0, 80)][string] $Technician
    )

    if ($null -eq $Summary.PSObject.Properties['Alertas'] -or $null -eq $Summary.PSObject.Properties['Erros']) {
        throw 'Resumo de diagnostico invalido: use Get-SDDiagnosticSummary.'
    }

    $ReportsFolder = Join-Path $DataFolder 'reports'
    if (-not (Test-Path -LiteralPath $ReportsFolder -PathType Container)) {
        New-Item -Path $ReportsFolder -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }
    # Caminho absoluto: metodos .NET usam a pasta do processo, nao a do PowerShell.
    $ReportsFolder = (Resolve-Path -LiteralPath $ReportsFolder -ErrorAction Stop).ProviderPath

    $Generated = Get-Date
    $Alerts = @($Summary.Alertas | Where-Object { $_ })
    $Body = New-Object System.Text.StringBuilder

    # Visao geral
    if ($Alerts.Count -eq 0) {
        [void]$Body.Append('<section class="resumo ok"><h2>Resumo</h2><p>Nenhum alerta encontrado nos diagnosticos executados.</p></section>')
    }
    else {
        [void]$Body.AppendFormat('<section class="resumo alerta"><h2>Resumo: {0} ponto(s) de atencao</h2><ul>', $Alerts.Count)
        foreach ($Alert in $Alerts) {
            [void]$Body.AppendFormat('<li>{0}</li>', (ConvertTo-SDHtmlText $Alert))
        }
        [void]$Body.Append('</ul></section>')
    }

    [void]$Body.Append('<h2>Sistema</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Sistema) -EmptyText 'Nao consultado.'))

    if ($null -ne $Summary.Conectividade) {
        [void]$Body.Append('<h2>Conectividade</h2>')
        [void]$Body.AppendFormat('<p>{0}</p>', (ConvertTo-SDHtmlText $Summary.Conectividade.Conclusao))
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Conectividade.Etapas)))
    }

    [void]$Body.Append('<h2>Armazenamento</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Volumes)))
    if (@($Summary.Discos).Count -gt 0) {
        [void]$Body.Append('<h3>Saude dos discos</h3>')
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Discos)))
    }

    [void]$Body.Append('<h2>Servicos principais</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Servicos)))
    if ($null -ne $Summary.ServicosAutoParados) {
        [void]$Body.AppendFormat('<p class="nota">Servicos automaticos parados no total: {0}. Alguns iniciam sob demanda e param sozinhos; o numero e um indicio, nao um defeito confirmado.</p>',
            (ConvertTo-SDHtmlText $Summary.ServicosAutoParados))
    }

    [void]$Body.Append('<h2>Impressoras</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Impressoras) -EmptyText 'Nao consultado.'))

    [void]$Body.Append('<h2>Dispositivos com problema</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.DispositivosComProblema) -EmptyText 'Nenhum dispositivo com problema.'))

    [void]$Body.Append('<h2>Drivers</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Drivers) -EmptyText 'Nao consultado.'))

    [void]$Body.AppendFormat('<h2>Eventos criticos e de erro (ultimos {0} dias)</h2>', (ConvertTo-SDHtmlText $Summary.DiasEventos))
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Eventos) -EmptyText 'Nenhum evento critico ou de erro no periodo.'))

    if (@($Summary.Erros).Count -gt 0) {
        [void]$Body.Append('<h2>Secoes nao consultadas</h2>')
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Erros)))
    }

    $TechnicianLine = ''
    if (-not [string]::IsNullOrWhiteSpace($Technician)) {
        $TechnicianLine = '<p>Responsavel: {0}</p>' -f (ConvertTo-SDHtmlText $Technician.Trim())
    }

    $Notice = (@(Get-SDLegalNotice) | ForEach-Object { ConvertTo-SDHtmlText $_ }) -join '<br>'

    $Html = @"
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
<title>Souzas Desk - Relatorio de diagnostico</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;color:#1f2933;margin:0;background:#f5f7fa}
header{background:#0b3d5c;color:#fff;padding:24px 32px}
header h1{margin:0 0 4px;font-size:24px}
header p{margin:2px 0;opacity:.9}
main{max-width:1000px;margin:0 auto;padding:16px 32px 32px}
h2{font-size:18px;margin:28px 0 8px;color:#0b3d5c;border-bottom:1px solid #d9e2ec;padding-bottom:4px}
h3{font-size:15px;margin:16px 0 6px}
table{border-collapse:collapse;width:100%;background:#fff;font-size:13px}
th,td{border:1px solid #d9e2ec;padding:6px 8px;text-align:left;vertical-align:top}
th{background:#e4ecf3}
td.ok{color:#1b7a3a;font-weight:600}
td.alerta{color:#b42318;font-weight:600}
td.info{color:#52606d}
.resumo{border-radius:6px;padding:12px 20px;margin-top:20px}
.resumo h2{border:0;margin:4px 0 8px}
.resumo.ok{background:#e3f7e8}
.resumo.alerta{background:#fdecea}
.vazio,.nota{color:#52606d;font-size:13px}
footer{max-width:1000px;margin:0 auto;padding:16px 32px 40px;color:#52606d;font-size:12px}
@media print{body{background:#fff}header{background:#fff;color:#000;border-bottom:2px solid #000}}
</style>
</head>
<body>
<header>
<h1>Relatorio de diagnostico</h1>
<p>Souzas Desk v$(ConvertTo-SDHtmlText $Summary.Versao) | Gerado em $(ConvertTo-SDHtmlText $Generated.ToString('dd/MM/yyyy HH:mm'))</p>
$TechnicianLine
</header>
<main>
$($Body.ToString())
<p class="nota">Diagnostico somente de leitura: nenhuma configuracao do Windows foi alterada. Este relatorio omite IP, nome do computador, usuario e mensagens de eventos.</p>
</main>
<footer>$Notice</footer>
</body>
</html>
"@

    $FileName = 'relatorio-{0}.html' -f $Generated.ToString('yyyyMMdd-HHmmss-fff')
    $Path = Join-Path $ReportsFolder $FileName
    # UTF-8 sem BOM, padrao para HTML.
    [System.IO.File]::WriteAllText($Path, $Html, (New-Object System.Text.UTF8Encoding($false)))

    return $Path
}

Export-ModuleMember -Function Export-SDReport, Export-SDHtmlReport
