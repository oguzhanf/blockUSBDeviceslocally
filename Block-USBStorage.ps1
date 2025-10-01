<#
.SYNOPSIS
    Configures Windows Group Policy to block USB removable storage devices.

.DESCRIPTION
    This script modifies local Group Policy registry settings to prevent access to USB removable storage devices.
    It blocks read, write, and execute access to removable storage for all users on the machine.
    Designed for deployment during WIM image provisioning on enterprise laptops.

.NOTES
    File Name      : Block-USBStorage.ps1
    Author         : IT Security Team
    Prerequisite   : PowerShell 5.1 or higher, Administrator privileges
    Version        : 1.0
    Date           : 2025-10-01

.EXAMPLE
    .\Block-USBStorage.ps1
    Executes the script to block USB removable storage devices.

.EXAMPLE
    .\Block-USBStorage.ps1 -Verbose
    Executes the script with verbose logging output.
#>

[CmdletBinding()]
param()

#Requires -RunAsAdministrator

# Script configuration
$ErrorActionPreference = "Stop"
$ScriptVersion = "1.0"
$LogFile = "$env:SystemRoot\Logs\Block-USBStorage.log"

# Ensure log directory exists
$LogDir = Split-Path -Path $LogFile -Parent
if (-not (Test-Path -Path $LogDir)) {
    New-Item -Path $LogDir -ItemType Directory -Force | Out-Null
}

#region Functions

function Write-Log {
    <#
    .SYNOPSIS
        Writes a message to both the console and log file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        
        [Parameter(Mandatory = $false)]
        [ValidateSet('Info', 'Warning', 'Error', 'Success')]
        [string]$Level = 'Info'
    )
    
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $LogMessage = "[$Timestamp] [$Level] $Message"
    
    # Write to log file
    Add-Content -Path $LogFile -Value $LogMessage -ErrorAction SilentlyContinue
    
    # Write to console with appropriate color
    switch ($Level) {
        'Info'    { Write-Host $LogMessage -ForegroundColor Cyan }
        'Warning' { Write-Host $LogMessage -ForegroundColor Yellow }
        'Error'   { Write-Host $LogMessage -ForegroundColor Red }
        'Success' { Write-Host $LogMessage -ForegroundColor Green }
    }
}

function Test-RegistryPath {
    <#
    .SYNOPSIS
        Tests if a registry path exists and creates it if it doesn't.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    
    if (-not (Test-Path -Path $Path)) {
        Write-Log "Creating registry path: $Path" -Level Info
        New-Item -Path $Path -Force | Out-Null
        return $false
    }
    return $true
}

function Set-RegistryValue {
    <#
    .SYNOPSIS
        Sets a registry value with error handling and logging.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        
        [Parameter(Mandatory = $true)]
        [string]$Name,
        
        [Parameter(Mandatory = $true)]
        [object]$Value,
        
        [Parameter(Mandatory = $true)]
        [Microsoft.Win32.RegistryValueKind]$Type
    )
    
    try {
        Test-RegistryPath -Path $Path
        
        $CurrentValue = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
        
        if ($CurrentValue.$Name -eq $Value) {
            Write-Log "Registry value already set: $Path\$Name = $Value" -Level Info
        } else {
            Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force
            Write-Log "Set registry value: $Path\$Name = $Value" -Level Success
        }
        return $true
    }
    catch {
        Write-Log "Failed to set registry value: $Path\$Name - Error: $($_.Exception.Message)" -Level Error
        return $false
    }
}

function Get-RemovableStorageClasses {
    <#
    .SYNOPSIS
        Returns the list of removable storage device class GUIDs to block.
    #>
    return @(
        @{
            Name = "RemovableDisks"
            GUID = "{53f5630d-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "Removable Disk Drives (USB Flash Drives, External HDDs)"
        },
        @{
            Name = "CDandDVD"
            GUID = "{53f56308-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "CD and DVD Drives"
        },
        @{
            Name = "FloppyDrives"
            GUID = "{53f56311-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "Floppy Disk Drives"
        },
        @{
            Name = "TapeDrives"
            GUID = "{53f5630b-b6bf-11d0-94f2-00a0c91efb8b}"
            Description = "Tape Drives"
        },
        @{
            Name = "WPDDevices"
            GUID = "{6ac27878-a6fa-4155-ba85-f98f491d4f33}"
            Description = "Windows Portable Devices (Smartphones, Tablets, Cameras)"
        }
    )
}

function Block-RemovableStorage {
    <#
    .SYNOPSIS
        Configures Group Policy registry settings to block removable storage devices.
    #>
    [CmdletBinding()]
    param()
    
    $Success = $true
    $BasePath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows"
    
    # Get all removable storage device classes
    $DeviceClasses = Get-RemovableStorageClasses
    
    Write-Log "Starting USB removable storage blocking configuration..." -Level Info
    Write-Log "Total device classes to configure: $($DeviceClasses.Count)" -Level Info
    
    foreach ($DeviceClass in $DeviceClasses) {
        Write-Log "Configuring: $($DeviceClass.Description)" -Level Info
        
        $DevicePath = "$BasePath\RemovableStorageDevices\$($DeviceClass.GUID)"
        
        # Deny Read Access
        $ReadPath = "$DevicePath\Deny_Read"
        if (-not (Set-RegistryValue -Path $ReadPath -Name "Deny_Read" -Value 1 -Type DWord)) {
            $Success = $false
        }
        
        # Deny Write Access
        $WritePath = "$DevicePath\Deny_Write"
        if (-not (Set-RegistryValue -Path $WritePath -Name "Deny_Write" -Value 1 -Type DWord)) {
            $Success = $false
        }
        
        # Deny Execute Access
        $ExecutePath = "$DevicePath\Deny_Execute"
        if (-not (Set-RegistryValue -Path $ExecutePath -Name "Deny_Execute" -Value 1 -Type DWord)) {
            $Success = $false
        }
    }
    
    # Additional global removable storage policy
    $RemovableStoragePath = "$BasePath\RemovableStorageDevices"
    
    # Deny all removable storage access (master switch)
    if (-not (Set-RegistryValue -Path $RemovableStoragePath -Name "Deny_All" -Value 1 -Type DWord)) {
        $Success = $false
    }
    
    return $Success
}

function Update-GroupPolicy {
    <#
    .SYNOPSIS
        Forces a Group Policy update to apply changes immediately.
    #>
    [CmdletBinding()]
    param()
    
    try {
        Write-Log "Forcing Group Policy update..." -Level Info
        $Process = Start-Process -FilePath "gpupdate.exe" -ArgumentList "/force" -Wait -PassThru -NoNewWindow
        
        if ($Process.ExitCode -eq 0) {
            Write-Log "Group Policy updated successfully" -Level Success
            return $true
        } else {
            Write-Log "Group Policy update returned exit code: $($Process.ExitCode)" -Level Warning
            return $false
        }
    }
    catch {
        Write-Log "Failed to update Group Policy: $($_.Exception.Message)" -Level Warning
        return $false
    }
}

function Test-Configuration {
    <#
    .SYNOPSIS
        Verifies that the USB blocking configuration is correctly applied.
    #>
    [CmdletBinding()]
    param()
    
    Write-Log "Verifying USB blocking configuration..." -Level Info
    
    $AllValid = $true
    $BasePath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices"
    $DeviceClasses = Get-RemovableStorageClasses
    
    foreach ($DeviceClass in $DeviceClasses) {
        $DevicePath = "$BasePath\$($DeviceClass.GUID)"
        
        # Check Read Deny
        $ReadValue = Get-ItemProperty -Path "$DevicePath\Deny_Read" -Name "Deny_Read" -ErrorAction SilentlyContinue
        if ($ReadValue.Deny_Read -ne 1) {
            Write-Log "Verification failed: Deny_Read not set for $($DeviceClass.Name)" -Level Warning
            $AllValid = $false
        }
        
        # Check Write Deny
        $WriteValue = Get-ItemProperty -Path "$DevicePath\Deny_Write" -Name "Deny_Write" -ErrorAction SilentlyContinue
        if ($WriteValue.Deny_Write -ne 1) {
            Write-Log "Verification failed: Deny_Write not set for $($DeviceClass.Name)" -Level Warning
            $AllValid = $false
        }
        
        # Check Execute Deny
        $ExecuteValue = Get-ItemProperty -Path "$DevicePath\Deny_Execute" -Name "Deny_Execute" -ErrorAction SilentlyContinue
        if ($ExecuteValue.Deny_Execute -ne 1) {
            Write-Log "Verification failed: Deny_Execute not set for $($DeviceClass.Name)" -Level Warning
            $AllValid = $false
        }
    }
    
    if ($AllValid) {
        Write-Log "Configuration verification: PASSED" -Level Success
    } else {
        Write-Log "Configuration verification: FAILED" -Level Error
    }
    
    return $AllValid
}

#endregion

#region Main Script Execution

try {
    Write-Log "========================================" -Level Info
    Write-Log "USB Removable Storage Blocking Script v$ScriptVersion" -Level Info
    Write-Log "========================================" -Level Info
    Write-Log "Execution started by: $env:USERNAME" -Level Info
    Write-Log "Computer name: $env:COMPUTERNAME" -Level Info
    Write-Log "OS Version: $([System.Environment]::OSVersion.VersionString)" -Level Info
    Write-Log "PowerShell Version: $($PSVersionTable.PSVersion.ToString())" -Level Info
    Write-Log "========================================" -Level Info
    
    # Check if running as Administrator
    $CurrentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $IsAdmin = $CurrentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    
    if (-not $IsAdmin) {
        Write-Log "ERROR: This script must be run as Administrator!" -Level Error
        exit 1
    }
    
    # Apply USB blocking configuration
    $BlockResult = Block-RemovableStorage
    
    if (-not $BlockResult) {
        Write-Log "USB blocking configuration completed with errors. Check log for details." -Level Warning
    }
    
    # Update Group Policy
    Update-GroupPolicy | Out-Null
    
    # Verify configuration
    $VerifyResult = Test-Configuration
    
    if ($VerifyResult) {
        Write-Log "========================================" -Level Success
        Write-Log "USB removable storage blocking has been successfully configured!" -Level Success
        Write-Log "All users on this machine will be unable to access USB removable storage devices." -Level Success
        Write-Log "Log file location: $LogFile" -Level Info
        Write-Log "========================================" -Level Success
        exit 0
    } else {
        Write-Log "========================================" -Level Error
        Write-Log "Configuration completed but verification failed!" -Level Error
        Write-Log "Please review the log file: $LogFile" -Level Error
        Write-Log "========================================" -Level Error
        exit 1
    }
}
catch {
    Write-Log "========================================" -Level Error
    Write-Log "CRITICAL ERROR: $($_.Exception.Message)" -Level Error
    Write-Log "Stack Trace: $($_.ScriptStackTrace)" -Level Error
    Write-Log "========================================" -Level Error
    exit 1
}

#endregion

