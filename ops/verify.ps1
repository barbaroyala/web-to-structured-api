param([string]$Id)

Write-Host "verify start"

$dirs=@(
"ops",
"ops/changesets",
"ops/logs",
"ops/packs",
"project"
)

foreach($d in $dirs){
 if(!(Test-Path $d)){throw "missing $d"}
}

Write-Host "verify ok"
exit 0
