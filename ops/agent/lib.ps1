Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function New-IdempotentDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw "Directory path cannot be empty."
    }

    if (-not (Test-Path -LiteralPath $Path)) {
        [void][System.IO.Directory]::CreateDirectory($Path)
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function Get-TextSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Text
    )

    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    $bytes = $utf8NoBom.GetBytes($Text)
    $hashBytes = [System.Security.Cryptography.SHA256]::HashData($bytes)
    return ([System.BitConverter]::ToString($hashBytes) -replace '-', '').ToLowerInvariant()
}

function Get-FileSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "File not found: $Path"
    }

    $stream = [System.IO.File]::OpenRead($Path)
    try {
        $hashBytes = [System.Security.Cryptography.SHA256]::HashData($stream)
        return ([System.BitConverter]::ToString($hashBytes) -replace '-', '').ToLowerInvariant()
    }
    finally {
        $stream.Dispose()
    }
}

function Write-TextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    $parent = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($parent)) {
        [void](New-IdempotentDirectory -Path $parent)
    }

    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    $newHash = Get-TextSha256 -Text $Content

    if (Test-Path -LiteralPath $Path) {
        $existingContent = [System.IO.File]::ReadAllText($Path, $utf8NoBom)
        $existingHash = Get-TextSha256 -Text $existingContent

        if ($existingHash -eq $newHash) {
            return [pscustomobject]@{
                Path      = $Path
                Changed   = $false
                Hash      = $existingHash
                Bytes     = $utf8NoBom.GetByteCount($existingContent)
                Encoding  = 'utf8-no-bom'
            }
        }
    }

    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)

    return [pscustomobject]@{
        Path      = $Path
        Changed   = $true
        Hash      = $newHash
        Bytes     = $utf8NoBom.GetByteCount($Content)
        Encoding  = 'utf8-no-bom'
    }
}

function Read-Utf8TextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "File not found: $Path"
    }

    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    return [System.IO.File]::ReadAllText($Path, $utf8NoBom)
}

function ConvertTo-StableJson {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $InputObject,

        [int]$Depth = 32
    )

    return ($InputObject | ConvertTo-Json -Depth $Depth)
}