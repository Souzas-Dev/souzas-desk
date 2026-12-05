# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
@{
    # Fonte unica da versao do Souzas Desk.
    # Ao publicar uma nova versao, altere somente ModuleVersion
    # e registre a entrada correspondente no CHANGELOG.md.
    ModuleVersion        = '1.2.0'

    GUID                 = '80602862-435f-4581-8ed6-b079b6e2032d'
    Author               = 'Souzas Dev'
    CompanyName          = 'Souzas Dev'
    Copyright            = '(c) 2026 Eduardo Souza (Souzas Dev). GPL-3.0-only com termos adicionais (Secao 7). By Souzas Dev.'
    Description          = 'Souzas Desk - Windows Support Toolkit. Diagnosticos de leitura (sistema, rede, DNS, servicos, impressoras, drivers, armazenamento e eventos) e assistente de reparo controlado.'

    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop')

    NestedModules        = @(
        'Modules\AppInfo.psm1',
        'Modules\SystemInfo.psm1',
        'Modules\NetworkInfo.psm1',
        'Modules\StorageInfo.psm1',
        'Modules\ServiceInfo.psm1',
        'Modules\PrinterInfo.psm1',
        'Modules\DriverInfo.psm1',
        'Modules\EventInfo.psm1',
        'Modules\DiagnosticSummary.psm1',
        'Modules\Reporting.psm1',
        'Modules\HtmlReport.psm1',
        'Modules\Audit.psm1',
        'Modules\DataRetention.psm1',
        'Modules\Repair.psm1',
        'Modules\MenuAction.psm1'
    )

    FunctionsToExport    = @(
        'Get-SDVersion',
        'Get-SDDefaultDataFolder',
        'Get-SDLegalNotice',
        'ConvertTo-SDPlainText',
        'ConvertTo-SDCommandArgument',
        'Get-SDSystemInfo',
        'Get-SDNetworkInfo',
        'Get-SDNetworkInfoFallback',
        'Test-SDConnectivity',
        'Test-SDValidTarget',
        'Test-SDDnsResolution',
        'Test-SDTcpPort',
        'Resolve-SDConnectivityVerdict',
        'Invoke-SDConnectivityCheck',
        'Get-SDStorageInfo',
        'Get-SDDiskHealth',
        'Get-SDServiceStatus',
        'Get-SDPrinterInfo',
        'Get-SDDeviceProblem',
        'Get-SDDriverSummary',
        'Get-SDRecentEvent',
        'Get-SDEventSummary',
        'Get-SDDiagnosticSummary',
        'Get-SDDiagnosticAlert',
        'Export-SDReport',
        'Export-SDHtmlReport',
        'Export-SDCompanyReport',
        'Get-SDSavedDiagnostic',
        'Write-SDAuditEvent',
        'Clear-SDOldData',
        'Test-SDAdministrator',
        'Get-SDRepairCatalog',
        'Get-SDRepairSuggestion',
        'Get-SDRepairableService',
        'Get-SDRepairableDevice',
        'Test-SDDeviceRepairAllowed',
        'Get-SDStaticIpInterface',
        'Checkpoint-SDRestorePoint',
        'Clear-SDTempFile',
        'Reset-SDPrintQueue',
        'Clear-SDDnsCache',
        'Update-SDIpLease',
        'Reset-SDNetworkStack',
        'Start-SDStoppedService',
        'Restart-SDProblemDevice',
        'Repair-SDWindowsSystem',
        'Write-SDRepairLog',
        'Invoke-SDRepair',
        'Invoke-SDAction'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()

    PrivateData          = @{
        PSData = @{
            Tags         = @('Windows', 'Diagnostics', 'Support', 'Toolkit', 'HelpDesk', 'Printers', 'Drivers')
            ProjectUri   = 'https://github.com/Souzas-Dev/souzas-desk'
            LicenseUri   = 'https://github.com/Souzas-Dev/souzas-desk/blob/main/LICENSE'
            ReleaseNotes = 'https://github.com/Souzas-Dev/souzas-desk/blob/main/CHANGELOG.md'
        }
    }
}
