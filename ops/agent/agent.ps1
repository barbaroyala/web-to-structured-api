param([string]$Id)

$changeset="ops/changesets/$Id.changeset.json"
if(!(Test-Path $changeset)){throw "changeset not found"}

Write-Host "Running changeset $Id"

$runlog="ops/logs/$Id.runlog.json"
$pack="ops/packs/$Id.context-pack.json"

New-Item -ItemType File -Force $runlog | Out-Null
New-Item -ItemType File -Force $pack | Out-Null

Write-Host "Run complete"
