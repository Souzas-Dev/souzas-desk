@{
    # Fonte unica da versao do Souzas Desk.
    # Ao publicar uma nova versao, altere somente ModuleVersion
    # e registre a entrada correspondente no CHANGELOG.md.
    ModuleVersion        = '0.1.2'

    GUID                 = '80602862-435f-4581-8ed6-b079b6e2032d'
    Author               = 'Souzas Dev'
    CompanyName          = 'Souzas Dev'
    Copyright            = '(c) 2026 Souzas Dev. Licenciamento em definicao (Issue #11).'
    Description          = 'Souzas Desk - Windows Support Toolkit. Diagnosticos locais de leitura para Windows.'

    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop')

    NestedModules        = @(
        'Modules\AppInfo.psm1',
        'Modules\SystemInfo.psm1',
        'Modules\NetworkInfo.psm1',
        'Modules\Reporting.psm1',
        'Modules\Audit.psm1',
        'Modules\MenuAction.psm1'
    )

    FunctionsToExport    = @(
        'Get-SDVersion',
        'Get-SDDefaultDataFolder',
        'Get-SDSystemInfo',
        'Get-SDNetworkInfo',
        'Test-SDConnectivity',
        'Test-SDValidTarget',
        'Export-SDReport',
        'Write-SDAuditEvent',
        'Invoke-SDAction'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()

    PrivateData          = @{
        PSData = @{
            Tags         = @('Windows', 'Diagnostics', 'Support', 'Toolkit')
            ProjectUri   = 'https://github.com/Souzas-Dev/souzas-desk'
            ReleaseNotes = 'https://github.com/Souzas-Dev/souzas-desk/blob/main/CHANGELOG.md'
        }
    }
}
