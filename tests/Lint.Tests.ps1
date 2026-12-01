#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

Import-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -ErrorAction Stop

$Root = Split-Path -Parent $PSScriptRoot
$Menu = Join-Path $Root 'Start-SouzasDesk.ps1'
$TestsDir = Join-Path $Root 'tests'
$BuildDir = Join-Path $Root 'build'

$Files = @(
    Get-Item -LiteralPath $Menu
    Get-ChildItem -Path (Join-Path $Root 'src') -Recurse -File |
        Where-Object { $_.Extension -in @('.ps1', '.psm1', '.psd1') }
    Get-ChildItem -Path $TestsDir -Recurse -File |
        Where-Object { $_.Extension -in @('.ps1', '.psm1') }
    Get-ChildItem -Path $BuildDir -Recurse -File |
        Where-Object { $_.Extension -in @('.ps1', '.psm1') }
)

$Issues = @(
    foreach ($File in $Files) {
        $Params = @{
            Path = $File.FullName
            Severity = @('Error', 'Warning', 'ParseError')
        }

        # Write-Host e permitido na interface, nos testes e no build.
        # Modulos de aplicacao seguem sem essa excecao.
        if ($File.FullName -eq $Menu -or
            $File.FullName.StartsWith(
                ($TestsDir + '\'),
                [StringComparison]::OrdinalIgnoreCase
            ) -or
            $File.FullName.StartsWith(
                ($BuildDir + '\'),
                [StringComparison]::OrdinalIgnoreCase
            )) {
            $Params.ExcludeRule = @('PSAvoidUsingWriteHost')
        }

        Invoke-ScriptAnalyzer @Params
    }
)

if ($Issues.Count -gt 0) {
    $Issues |
        Select-Object ScriptName, Line, Severity, RuleName |
        Format-Table -AutoSize

    throw "Analise estatica encontrou $($Issues.Count) apontamento(s)."
}

Write-Host 'PASSOU: analise estatica do PowerShell.' -ForegroundColor Green
