Set-StrictMode -Version 2.0

# Administrators, SYSTEM, TrustedInstaller
$script:Trusted = @('S-1-5-32-544', 'S-1-5-18', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')

function Test-WdtUserWritable {
    <# True when anyone other than Windows or the administrators can change the item. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    # WriteData, AppendData, DeleteChildren, Delete, ChangePermissions, TakeOwnership, GENERIC_WRITE, GENERIC_ALL
    $write = 0x2 -bor 0x4 -bor 0x40 -bor 0x10000 -bor 0x40000 -bor 0x80000 -bor 0x40000000 -bor 0x10000000
    $rules = (Get-Acl -LiteralPath $Path).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
    foreach ($rule in $rules) {
        if ($rule.AccessControlType -eq 'Allow' -and $script:Trusted -notcontains $rule.IdentityReference.Value -and
            -not ($rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -and
            (([int]$rule.FileSystemRights) -band $write)) { return $true }
    }
    $false
}

function Get-WdtAdminOnlySecurity {
    <# Administrators and SYSTEM write, users read. Inheritance is removed. #>
    $security = New-Object Security.AccessControl.DirectorySecurity
    $security.SetAccessRuleProtection($true, $false)
    $security.SetOwner((New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'))
    $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    foreach ($entry in @(@('S-1-5-32-544', 'FullControl'), @('S-1-5-18', 'FullControl'), @('S-1-5-32-545', 'ReadAndExecute'))) {
        $sid = New-Object Security.Principal.SecurityIdentifier $entry[0]
        $security.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($sid, $entry[1], $inherit, 'None', 'Allow')))
    }
    $security
}

function Initialize-WdtDataFolder {
    <# Creates a data folder. Elevated runs only use a machine-wide folder that ordinary users never controlled. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [bool]$Elevated,
        [string]$MachineRoot = (Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'WinDriverToolkit'),
        [Security.AccessControl.DirectorySecurity]$Security = (Get-WdtAdminOnlySecurity)
    )
    $inside = "$Path\".StartsWith("$($MachineRoot.TrimEnd('\'))\", [StringComparison]::OrdinalIgnoreCase)
    if ($Elevated -and $inside) {
        $item = Get-Item -LiteralPath $MachineRoot -Force -ErrorAction SilentlyContinue
        if ($item -and (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Test-WdtTrustedPath -Path $MachineRoot))) {
            # Someone else prepared this folder: keep it for inspection, but never write into it.
            [IO.Directory]::Move($MachineRoot, "$MachineRoot.untrusted-$([guid]::NewGuid().ToString('N'))")
            $item = $null
        }
        # Created with its permissions in one step, so there is no moment when others can write to it.
        if (-not $item) { [void][IO.Directory]::CreateDirectory($MachineRoot, $Security) }
        if (-not (Test-WdtTrustedPath -Path $MachineRoot)) { throw "Cannot trust the data folder $MachineRoot. Nothing was written." }
    }
    [void][IO.Directory]::CreateDirectory($Path)
}

function Invoke-WdtLocked {
    <# Only one operation that writes runs at a time, across GUI and CLI. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][scriptblock]$Action)
    $mutex = New-Object Threading.Mutex($false, 'Global\WinDriverToolkit.Operation')
    $owned = $false
    try {
        try { $owned = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
        if (-not $owned) { throw 'Another WinDriver Toolkit operation is running.' }
        & $Action
    } finally {
        if ($owned) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}

function Test-WdtTrustedPath {
    <# True when Windows or an administrator owns the item and nobody else can change it. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $owner = (Get-Acl -LiteralPath $Path).GetOwner([Security.Principal.SecurityIdentifier]).Value
    ($script:Trusted -contains $owner) -and -not (Test-WdtUserWritable -Path $Path)
}
