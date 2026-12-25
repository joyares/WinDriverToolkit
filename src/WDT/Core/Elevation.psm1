Set-StrictMode -Version 2.0

Import-Module (Join-Path $PSScriptRoot 'Result.psm1')

function Test-WdtElevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-WdtElevated {
    <# Returns a result with code 3 when a privileged operation is attempted without elevation. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Operation,
        [bool]$Elevated = (Test-WdtElevated)
    )
    if ($Elevated) { return New-WdtResult }
    New-WdtResult -Code 3 -Message "The '$Operation' operation requires administrator rights."
}

function Get-WdtDataRoot {
    [CmdletBinding()]
    param([bool]$Elevated = (Test-WdtElevated))
    $folder = 'LocalApplicationData'
    if ($Elevated) { $folder = 'CommonApplicationData' }
    Join-Path ([Environment]::GetFolderPath($folder)) 'WinDriverToolkit'
}
