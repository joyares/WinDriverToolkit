Set-StrictMode -Version 2.0

function New-WdtResult {
    <# Standard result of a public engine command. Codes match docs/CLI_Reference.md. #>
    [CmdletBinding()]
    param(
        [int]$Code = 0,
        [string]$Message = '',
        [AllowNull()][AllowEmptyCollection()][object[]]$Data = @(),
        [string]$LogId = ''
    )
    $items = [object[]]@()
    if ($null -ne $Data) { $items = [object[]]$Data }
    [pscustomobject]@{
        Success        = ($Code -eq 0 -or $Code -eq 3010)
        Code           = $Code
        Message        = $Message
        Data           = $items
        RebootRequired = ($Code -eq 3010)
        LogId          = $LogId
    }
}
