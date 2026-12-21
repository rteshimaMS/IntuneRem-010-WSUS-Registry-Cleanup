<#
.SYNOPSIS
Elimina registros de WSUS en dispositivos Windows 10/11.

.DESCRIPTION
Elimina valores típicos de WSUS sin borrar toda la configuración de Windows Update.
Deja log local en:
C:\ProgramData\Microsoft\IntuneManagementExtension\Logs\WSUSCleanup\Remediate-WSUSRegistry.log

Exit 0 = Remediación correcta
Exit 1 = Persisten valores de WSUS o hubo error crítico
#>

$ErrorActionPreference = "Continue"

$LogRoot = "$env:ProgramData\Microsoft\IntuneManagementExtension\Logs\WSUSCleanup"
$LogFile = Join-Path $LogRoot "Remediate-WSUSRegistry.log"

if (-not (Test-Path $LogRoot)) {
    New-Item -Path $LogRoot -ItemType Directory -Force | Out-Null
}

function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO"
    )

    $TimeStamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$TimeStamp [$Level] - $Message" | Out-File -FilePath $LogFile -Append -Encoding UTF8
}

Write-Log "Starting WSUS registry remediation."

try {
    $OS = Get-CimInstance -ClassName Win32_OperatingSystem
    if ($OS.ProductType -ne 1) {
        Write-Log "Device is not a Windows client OS. ProductType: $($OS.ProductType). Exiting."
        Write-Output "Not a Windows client OS. No remediation required."
        exit 0
    }
}
catch {
    Write-Log "Could not validate OS type. Continuing remediation. Error: $($_.Exception.Message)" "WARN"
}

$RegistryItems = @(
    @{
        Path   = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
        Values = @(
            "WUServer",
            "WUStatusServer",
            "UpdateServiceUrlAlternate",
            "TargetGroup",
            "TargetGroupEnabled",
            "DoNotConnectToWindowsUpdateInternetLocations",
            "AcceptTrustedPublisherCerts"
        )
    },
    @{
        Path   = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
        Values = @(
            "UseWUServer"
        )
    },
    @{
        Path   = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate"
        Values = @(
            "SusClientId",
            "SusClientIdValidation",
            "PingID",
            "AccountDomainSid"
        )
    }
)

$RemovedItems = New-Object System.Collections.Generic.List[string]
$FailedItems = New-Object System.Collections.Generic.List[string]

foreach ($Item in $RegistryItems) {
    $Path = $Item.Path

    if (Test-Path $Path) {
        foreach ($ValueName in $Item.Values) {
            try {
                $CurrentProperties = Get-ItemProperty -Path $Path -ErrorAction SilentlyContinue

                if ($CurrentProperties.PSObject.Properties.Name -contains $ValueName) {
                    Remove-ItemProperty -Path $Path -Name $ValueName -Force -ErrorAction Stop
                    $RemovedItems.Add("$Path\$ValueName")
                    Write-Log "Removed registry value: $Path\$ValueName"
                }
            }
            catch {
                $FailedItems.Add("$Path\$ValueName")
                Write-Log "Failed to remove registry value: $Path\$ValueName. Error: $($_.Exception.Message)" "ERROR"
            }
        }
    }
    else {
        Write-Log "Registry path does not exist: $Path"
    }
}

# Reinicio no crítico de servicios relacionados con Windows Update
$ServicesToRestart = @(
    "wuauserv",
    "bits",
    "UsoSvc"
)

foreach ($ServiceName in $ServicesToRestart) {
    try {
        $Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue

        if ($null -ne $Service) {
            Write-Log "Attempting to restart service: $ServiceName"
            Restart-Service -Name $ServiceName -Force -ErrorAction Stop
            Write-Log "Service restarted successfully: $ServiceName"
        }
    }
    catch {
        Write-Log "Could not restart service $ServiceName. Error: $($_.Exception.Message)" "WARN"
    }
}

# Validación posterior
$RemainingItems = New-Object System.Collections.Generic.List[string]

foreach ($Item in $RegistryItems) {
    $Path = $Item.Path

    if (Test-Path $Path) {
        $Properties = Get-ItemProperty -Path $Path -ErrorAction SilentlyContinue

        foreach ($ValueName in $Item.Values) {
            if ($Properties.PSObject.Properties.Name -contains $ValueName) {
                $ValueData = $Properties.PSObject.Properties[$ValueName].Value
                $RemainingItems.Add("$Path\$ValueName = $ValueData")
            }
        }
    }
}

if ($RemainingItems.Count -gt 0) {
    Write-Log "WSUS registry entries still present after remediation:" "ERROR"

    foreach ($RemainingItem in $RemainingItems) {
        Write-Log "Remaining: $RemainingItem" "ERROR"
    }

    Write-Output "WSUS registry entries still present after remediation."
    exit 1
}

Write-Log "WSUS registry remediation completed successfully."
Write-Log "Removed items count: $($RemovedItems.Count)"

Write-Output "WSUS registry remediation completed successfully. Removed items: $($RemovedItems.Count)"
exit 0