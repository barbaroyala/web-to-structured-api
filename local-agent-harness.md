# Local Agent Harness

Design a local execution harness that reproduces a Codex-style loop:

1. assistant emits a versioned changeset
2. local harness applies the changeset
3. local harness runs verification
4. local harness writes a run log and a context pack for the next turn

This design follows the project source of truth and keeps the workflow reproducible, modular, and testable. It aligns with the requirement for stable contracts, idempotent execution, versioned artifacts, smoke-test verification, and operational logging.

## Directory Layout

```text
ops/
  agent/
    lib.ps1
    agent.ps1
  changesets/
    <id>.changeset.json
  logs/
    <id>.runlog.json
  packs/
    <id>.context-pack.json

project/
  local-state.yaml
```

## Conventions

- Every run is keyed by a single `<id>`.
- All outputs are written only under:
  - `ops/changesets`
  - `ops/logs`
  - `ops/packs`
- File writes must use explicit UTF-8 behavior.
- Structured content must not be written with `Out-File`.
- Directory creation must be idempotent.
- Verification must be a first-class step in every run.
- The harness must be safe to rerun for the same `<id>` without duplicating directories or silently drifting file contents.

---

## File: `ops/agent/lib.ps1`

```powershell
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
```

### Notes

- Uses `[System.IO.File]::WriteAllText(...)` instead of `Out-File`.
- Forces UTF-8 without BOM explicitly to avoid PowerShell-version-dependent defaults.
- Computes hashes from UTF-8 bytes, so idempotence is based on actual written content.
- Creates parent directories safely and repeatedly.

---

## File: `ops/agent/agent.ps1`

```powershell
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Id,

    [string]$Root = (Get-Location).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$libPath = Join-Path $Root 'ops/agent/lib.ps1'
if (-not (Test-Path -LiteralPath $libPath)) {
    throw "Missing library: $libPath"
}

. $libPath

$changesetDir = Join-Path $Root 'ops/changesets'
$logsDir      = Join-Path $Root 'ops/logs'
$packsDir     = Join-Path $Root 'ops/packs'
$projectDir   = Join-Path $Root 'project'
$statePath    = Join-Path $projectDir 'local-state.yaml'
$changesetPath = Join-Path $changesetDir "$Id.changeset.json"
$runlogPath    = Join-Path $logsDir "$Id.runlog.json"
$packPath      = Join-Path $packsDir "$Id.context-pack.json"

[void](New-IdempotentDirectory -Path $changesetDir)
[void](New-IdempotentDirectory -Path $logsDir)
[void](New-IdempotentDirectory -Path $packsDir)
[void](New-IdempotentDirectory -Path $projectDir)

if (-not (Test-Path -LiteralPath $changesetPath)) {
    throw "Missing changeset file: $changesetPath"
}

$startedAt = [DateTimeOffset]::UtcNow
$applied = @()
$verifyExitCode = $null
$verifyStdout = ''
$verifyStderr = ''
$status = 'ok'

try {
    $changesetRaw = Read-Utf8TextFile -Path $changesetPath
    $changeset = $changesetRaw | ConvertFrom-Json -Depth 64

    if ($null -eq $changeset.id -or [string]::IsNullOrWhiteSpace([string]$changeset.id)) {
        throw "Changeset must include .id"
    }

    if ([string]$changeset.id -ne $Id) {
        throw "Changeset id '$($changeset.id)' does not match supplied id '$Id'"
    }

    if ($null -eq $changeset.files) {
        throw "Changeset must include .files"
    }

    foreach ($file in $changeset.files) {
        if ([string]::IsNullOrWhiteSpace($file.path)) {
            throw "Each file entry must include .path"
        }

        if ($null -eq $file.content) {
            throw "Each file entry must include .content"
        }

        $targetPath = Join-Path $Root $file.path
        $writeResult = Write-TextFile -Path $targetPath -Content ([string]$file.content)

        $applied += [pscustomobject]@{
            path     = $file.path
            changed  = $writeResult.Changed
            sha256   = $writeResult.Hash
            bytes    = $writeResult.Bytes
            encoding = $writeResult.Encoding
        }
    }

    $verifyCommand = 'pwsh'
    $verifyArgs = @(
        '-NoLogo'
        '-NoProfile'
        '-File'
        'ops/verify.ps1'
        '-Id'
        $Id
    )

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $verifyCommand
    foreach ($arg in $verifyArgs) {
        [void]$psi.ArgumentList.Add($arg)
    }
    $psi.WorkingDirectory = $Root
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false

    $proc = [System.Diagnostics.Process]::new()
    $proc.StartInfo = $psi

    [void]$proc.Start()
    $verifyStdout = $proc.StandardOutput.ReadToEnd()
    $verifyStderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    $verifyExitCode = $proc.ExitCode

    if ($verifyExitCode -ne 0) {
        $status = 'verify_failed'
    }
}
catch {
    $status = 'apply_failed'
    $verifyStderr = $_.Exception.ToString()
}
finally {
    $finishedAt = [DateTimeOffset]::UtcNow
    $durationMs = [int][Math]::Max(0, ($finishedAt - $startedAt).TotalMilliseconds)

    $runlog = [ordered]@{
        id = $Id
        started_at = $startedAt.ToString('o')
        finished_at = $finishedAt.ToString('o')
        duration_ms = $durationMs
        status = $status
        changeset_path = "ops/changesets/$Id.changeset.json"
        applied_files = $applied
        verify = [ordered]@{
            command = 'pwsh -NoLogo -NoProfile -File ops/verify.ps1 -Id <id>'
            exit_code = $verifyExitCode
            stdout = $verifyStdout
            stderr = $verifyStderr
        }
    }

    $runlogJson = ConvertTo-StableJson -InputObject $runlog -Depth 64
    [void](Write-TextFile -Path $runlogPath -Content $runlogJson)

    $pack = [ordered]@{
        id = $Id
        project = 'web-to-structured-api'
        source_of_truth = 'project-spec.yaml'
        status = $status
        last_runlog = "ops/logs/$Id.runlog.json"
        last_changeset = "ops/changesets/$Id.changeset.json"
        state_file = 'project/local-state.yaml'
        files_written = $applied
        verify_summary = [ordered]@{
            exit_code = $verifyExitCode
            stdout_tail = if ([string]::IsNullOrEmpty($verifyStdout)) { '' } else { ($verifyStdout.Substring([Math]::Max(0, $verifyStdout.Length - [Math]::Min(4000, $verifyStdout.Length)))) }
            stderr_tail = if ([string]::IsNullOrEmpty($verifyStderr)) { '' } else { ($verifyStderr.Substring([Math]::Max(0, $verifyStderr.Length - [Math]::Min(4000, $verifyStderr.Length)))) }
        }
        next_turn_instructions = @(
            'Read project-spec.yaml first.'
            'Use ops/logs/<id>.runlog.json and ops/packs/<id>.context-pack.json as the latest local state.'
            'Preserve stable contracts and idempotent behavior.'
            'Do not expand scope beyond infrastructure for structured web-to-API extraction.'
        )
    }

    $packJson = ConvertTo-StableJson -InputObject $pack -Depth 64
    [void](Write-TextFile -Path $packPath -Content $packJson)

    $stateYaml = @"
env:
  project_slug: web-to-structured-api
  root: $Root
  verify_script: ops/verify.ps1
last_changeset_id: $Id
policies:
  source_of_truth: project-spec.yaml
  require_explicit_utf8: true
  disallow_out_file_for_structured_content: true
  version_all_artifacts_by_id: true
  require_verify_step: true
"@
    [void](Write-TextFile -Path $statePath -Content $stateYaml)
}

if ($status -eq 'ok') {
    Write-Host "Run completed: $Id"
    exit 0
}

Write-Error "Run failed: $status"
exit 1
```

### Expected changeset shape

The harness expects each file in `ops/changesets/<id>.changeset.json` to look like this:

```json
{
  "id": "chg-0001",
  "files": [
    {
      "path": "pipeline/example.txt",
      "content": "example content"
    }
  ]
}
```

### What the command does

- Loads `ops/changesets/<id>.changeset.json`
- Applies each file change through `Write-TextFile`
- Runs `ops/verify.ps1 -Id <id>`
- Writes `ops/logs/<id>.runlog.json`
- Writes `ops/packs/<id>.context-pack.json`
- Updates `project/local-state.yaml`

---

## File: `project/local-state.yaml`

```yaml
env:
  project_slug: web-to-structured-api
  root: .
  verify_script: ops/verify.ps1
  shell: pwsh
  encoding: utf-8-no-bom

last_changeset_id: null

policies:
  source_of_truth: project-spec.yaml
  require_explicit_utf8: true
  disallow_out_file_for_structured_content: true
  version_all_artifacts_by_id: true
  changeset_dir: ops/changesets
  runlog_dir: ops/logs
  context_pack_dir: ops/packs
  require_verify_step: true
  require_id_match_between_cli_and_changeset: true
  preserve_scope_boundaries: true
  stable_contracts_only: true
  idempotent_directory_creation: true
```

---

## Minimal verify script contract

The harness assumes a repository-local verifier exists at:

```text
ops/verify.ps1
```

Recommended behavior:

- exit `0` on success
- exit non-zero on validation failure
- run smoke tests relevant to the current scope
- validate contracts before reporting success

Example stub:

```powershell
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Id
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "verify start: $Id"

# Add project-specific checks here, for example:
# - schema validation
# - smoke tests
# - linting for changed files
# - contract checks against project-spec.yaml

Write-Host "verify ok: $Id"
exit 0
```

---

## One-command install snippet

Run this from the repository root in PowerShell. It creates all required directories and writes the file-ready contents exactly once using explicit UTF-8 behavior.

```powershell
$root = (Get-Location).Path
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

$files = [ordered]@{
    'ops/agent/lib.ps1' = @'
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
'@

    'ops/agent/agent.ps1' = @'
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Id,

    [string]$Root = (Get-Location).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$libPath = Join-Path $Root 'ops/agent/lib.ps1'
if (-not (Test-Path -LiteralPath $libPath)) {
    throw "Missing library: $libPath"
}

. $libPath

$changesetDir = Join-Path $Root 'ops/changesets'
$logsDir      = Join-Path $Root 'ops/logs'
$packsDir     = Join-Path $Root 'ops/packs'
$projectDir   = Join-Path $Root 'project'
$statePath    = Join-Path $projectDir 'local-state.yaml'
$changesetPath = Join-Path $changesetDir "$Id.changeset.json"
$runlogPath    = Join-Path $logsDir "$Id.runlog.json"
$packPath      = Join-Path $packsDir "$Id.context-pack.json"

[void](New-IdempotentDirectory -Path $changesetDir)
[void](New-IdempotentDirectory -Path $logsDir)
[void](New-IdempotentDirectory -Path $packsDir)
[void](New-IdempotentDirectory -Path $projectDir)

if (-not (Test-Path -LiteralPath $changesetPath)) {
    throw "Missing changeset file: $changesetPath"
}

$startedAt = [DateTimeOffset]::UtcNow
$applied = @()
$verifyExitCode = $null
$verifyStdout = ''
$verifyStderr = ''
$status = 'ok'

try {
    $changesetRaw = Read-Utf8TextFile -Path $changesetPath
    $changeset = $changesetRaw | ConvertFrom-Json -Depth 64

    if ($null -eq $changeset.id -or [string]::IsNullOrWhiteSpace([string]$changeset.id)) {
        throw "Changeset must include .id"
    }

    if ([string]$changeset.id -ne $Id) {
        throw "Changeset id ''$($changeset.id)'' does not match supplied id ''$Id''"
    }

    if ($null -eq $changeset.files) {
        throw "Changeset must include .files"
    }

    foreach ($file in $changeset.files) {
        if ([string]::IsNullOrWhiteSpace($file.path)) {
            throw "Each file entry must include .path"
        }

        if ($null -eq $file.content) {
            throw "Each file entry must include .content"
        }

        $targetPath = Join-Path $Root $file.path
        $writeResult = Write-TextFile -Path $targetPath -Content ([string]$file.content)

        $applied += [pscustomobject]@{
            path     = $file.path
            changed  = $writeResult.Changed
            sha256   = $writeResult.Hash
            bytes    = $writeResult.Bytes
            encoding = $writeResult.Encoding
        }
    }

    $verifyCommand = 'pwsh'
    $verifyArgs = @(
        '-NoLogo'
        '-NoProfile'
        '-File'
        'ops/verify.ps1'
        '-Id'
        $Id
    )

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $verifyCommand
    foreach ($arg in $verifyArgs) {
        [void]$psi.ArgumentList.Add($arg)
    }
    $psi.WorkingDirectory = $Root
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false

    $proc = [System.Diagnostics.Process]::new()
    $proc.StartInfo = $psi

    [void]$proc.Start()
    $verifyStdout = $proc.StandardOutput.ReadToEnd()
    $verifyStderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    $verifyExitCode = $proc.ExitCode

    if ($verifyExitCode -ne 0) {
        $status = 'verify_failed'
    }
}
catch {
    $status = 'apply_failed'
    $verifyStderr = $_.Exception.ToString()
}
finally {
    $finishedAt = [DateTimeOffset]::UtcNow
    $durationMs = [int][Math]::Max(0, ($finishedAt - $startedAt).TotalMilliseconds)

    $runlog = [ordered]@{
        id = $Id
        started_at = $startedAt.ToString('o')
        finished_at = $finishedAt.ToString('o')
        duration_ms = $durationMs
        status = $status
        changeset_path = "ops/changesets/$Id.changeset.json"
        applied_files = $applied
        verify = [ordered]@{
            command = 'pwsh -NoLogo -NoProfile -File ops/verify.ps1 -Id <id>'
            exit_code = $verifyExitCode
            stdout = $verifyStdout
            stderr = $verifyStderr
        }
    }

    $runlogJson = ConvertTo-StableJson -InputObject $runlog -Depth 64
    [void](Write-TextFile -Path $runlogPath -Content $runlogJson)

    $pack = [ordered]@{
        id = $Id
        project = 'web-to-structured-api'
        source_of_truth = 'project-spec.yaml'
        status = $status
        last_runlog = "ops/logs/$Id.runlog.json"
        last_changeset = "ops/changesets/$Id.changeset.json"
        state_file = 'project/local-state.yaml'
        files_written = $applied
        verify_summary = [ordered]@{
            exit_code = $verifyExitCode
            stdout_tail = if ([string]::IsNullOrEmpty($verifyStdout)) { '' } else { ($verifyStdout.Substring([Math]::Max(0, $verifyStdout.Length - [Math]::Min(4000, $verifyStdout.Length)))) }
            stderr_tail = if ([string]::IsNullOrEmpty($verifyStderr)) { '' } else { ($verifyStderr.Substring([Math]::Max(0, $verifyStderr.Length - [Math]::Min(4000, $verifyStderr.Length)))) }
        }
        next_turn_instructions = @(
            'Read project-spec.yaml first.'
            'Use ops/logs/<id>.runlog.json and ops/packs/<id>.context-pack.json as the latest local state.'
            'Preserve stable contracts and idempotent behavior.'
            'Do not expand scope beyond infrastructure for structured web-to-API extraction.'
        )
    }

    $packJson = ConvertTo-StableJson -InputObject $pack -Depth 64
    [void](Write-TextFile -Path $packPath -Content $packJson)

    $stateYaml = @"
env:
  project_slug: web-to-structured-api
  root: $Root
  verify_script: ops/verify.ps1
last_changeset_id: $Id
policies:
  source_of_truth: project-spec.yaml
  require_explicit_utf8: true
  disallow_out_file_for_structured_content: true
  version_all_artifacts_by_id: true
  require_verify_step: true
"@
    [void](Write-TextFile -Path $statePath -Content $stateYaml)
}

if ($status -eq 'ok') {
    Write-Host "Run completed: $Id"
    exit 0
}

Write-Error "Run failed: $status"
exit 1
'@

    'project/local-state.yaml' = @'
env:
  project_slug: web-to-structured-api
  root: .
  verify_script: ops/verify.ps1
  shell: pwsh
  encoding: utf-8-no-bom

last_changeset_id: null

policies:
  source_of_truth: project-spec.yaml
  require_explicit_utf8: true
  disallow_out_file_for_structured_content: true
  version_all_artifacts_by_id: true
  changeset_dir: ops/changesets
  runlog_dir: ops/logs
  context_pack_dir: ops/packs
  require_verify_step: true
  require_id_match_between_cli_and_changeset: true
  preserve_scope_boundaries: true
  stable_contracts_only: true
  idempotent_directory_creation: true
'@
}

foreach ($dir in @('ops/agent', 'ops/changesets', 'ops/logs', 'ops/packs', 'project')) {
    [void][System.IO.Directory]::CreateDirectory((Join-Path $root $dir))
}

foreach ($relativePath in $files.Keys) {
    $fullPath = Join-Path $root $relativePath
    $parent = Split-Path -Parent $fullPath
    if ($parent) {
        [void][System.IO.Directory]::CreateDirectory($parent)
    }
    [System.IO.File]::WriteAllText($fullPath, $files[$relativePath], $utf8NoBom)
}

Write-Host 'Installed local agent harness files.'
```

---

## Recommended operating flow

1. Assistant emits `ops/changesets/<id>.changeset.json`
2. Operator runs:

```powershell
pwsh -NoLogo -NoProfile -File ops/agent/agent.ps1 -Id <id>
```

3. Harness writes:
   - `ops/logs/<id>.runlog.json`
   - `ops/packs/<id>.context-pack.json`
   - updated `project/local-state.yaml`

This keeps the loop aligned with the project requirement for reproducible scaffolds, stable contracts, explicit verification, and operational artifacts that can be reused in future runs.
