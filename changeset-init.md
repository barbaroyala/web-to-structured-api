
# changeset-init.md

## Changeset ID
`init-0001`

This changeset initializes the **local repository mirror** and the **project system foundation**.

Actions:
1. Create canonical folder layout
2. Mirror project documents into `/project`
3. Initialize Git repository if missing
4. Run verification checks

---

# changeset-init-0001.yaml

```yaml
id: init-0001
description: Initialize repository mirror and project system foundation
timestamp: 2026-03-16

policies:
  overwrite: safe
  encoding: utf8-no-bom
  idempotent: true

operations:

  directories:
    - ops
    - ops/agent
    - ops/changesets
    - ops/logs
    - ops/packs
    - project
    - sources
    - sources/videos
    - sources/transcripts
    - sources/analysis
    - docs
    - docs/contracts
    - docs/extractors
    - docs/pipeline
    - tests

  mirrored_files:

    - source: project-spec.yaml
      target: project/project-spec.yaml
      sha256: TBD

    - source: project-setup.md
      target: project/project-setup.md
      sha256: TBD

    - source: project-team.md
      target: project/project-team.md
      sha256: TBD

    - source: project-sources.md
      target: project/project-sources.md
      sha256: TBD

    - source: project-execution.md
      target: project/project-execution.md
      sha256: TBD

    - source: project-scale.md
      target: project/project-scale.md
      sha256: TBD

    - source: requirements.md
      target: project/requirements.md
      sha256: TBD

    - source: implementation-plan.md
      target: project/implementation-plan.md
      sha256: TBD

    - source: analysis.md
      target: project/analysis.md
      sha256: TBD

    - source: README.md
      target: project/README.md
      sha256: TBD

    - source: transcript.md
      target: sources/transcripts/transcript.md
      sha256: TBD

    - source: project.json
      target: project/project.json
      sha256: TBD

git:
  init_if_missing: true
  branch: main
  initial_commit_message: "Initialize project system foundation"
```

---

# apply-init-0001.ps1

```powershell
param(
  [string]$Root = (Get-Location).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Ensure-Dir {
  param([string]$Path)
  if (-not (Test-Path $Path)) {
    [System.IO.Directory]::CreateDirectory($Path) | Out-Null
  }
}

$dirs = @(
"ops",
"ops/agent",
"ops/changesets",
"ops/logs",
"ops/packs",
"project",
"sources",
"sources/videos",
"sources/transcripts",
"sources/analysis",
"docs",
"docs/contracts",
"docs/extractors",
"docs/pipeline",
"tests"
)

foreach ($d in $dirs) {
  Ensure-Dir (Join-Path $Root $d)
}

function Copy-Safe {
  param($src,$dst)

  if (-not (Test-Path $src)) { return }

  $dstDir = Split-Path $dst -Parent
  Ensure-Dir $dstDir

  Copy-Item $src $dst -Force
}

Copy-Safe "project-spec.yaml" "project/project-spec.yaml"
Copy-Safe "project-setup.md" "project/project-setup.md"
Copy-Safe "project-team.md" "project/project-team.md"
Copy-Safe "project-sources.md" "project/project-sources.md"
Copy-Safe "project-execution.md" "project/project-execution.md"
Copy-Safe "project-scale.md" "project/project-scale.md"
Copy-Safe "requirements.md" "project/requirements.md"
Copy-Safe "implementation-plan.md" "project/implementation-plan.md"
Copy-Safe "analysis.md" "project/analysis.md"
Copy-Safe "README.md" "project/README.md"
Copy-Safe "transcript.md" "sources/transcripts/transcript.md"
Copy-Safe "project.json" "project/project.json"

if (-not (Test-Path ".git")) {
  git init
  git branch -M main
  git add .
  git commit -m "Initialize project system foundation"
}

Write-Host "Initialization changeset applied."
```

---

# verify-init-0001.ps1

```powershell
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$requiredDirs = @(
"ops",
"ops/changesets",
"ops/logs",
"ops/packs",
"project",
"sources/transcripts"
)

$requiredFiles = @(
"project/project-spec.yaml",
"project/project-setup.md",
"project/project-team.md",
"project/project-sources.md"
)

foreach ($d in $requiredDirs) {
  if (-not (Test-Path $d)) {
    throw "Missing directory: $d"
  }
}

foreach ($f in $requiredFiles) {
  if (-not (Test-Path $f)) {
    throw "Missing file: $f"
  }
}

Write-Host "Repository structure verified."
exit 0
```

---

# Command to run this changeset

```powershell
pwsh -NoLogo -NoProfile -File ops/agent/agent.ps1 -Id init-0001
```

---

## Expected Repository Tree

```
ops/
  agent/
  changesets/
  logs/
  packs/

project/
  project-spec.yaml
  project-setup.md
  project-team.md
  project-sources.md
  project-execution.md
  project-scale.md

sources/
  transcripts/

docs/
  contracts/
  extractors/
  pipeline/

tests/
```
