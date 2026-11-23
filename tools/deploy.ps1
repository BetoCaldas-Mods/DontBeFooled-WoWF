# Copies the addon into the WoW Forever AddOns folder (only the DontBeFooled folder is touched).
$src = Join-Path $PSScriptRoot "..\DontBeFooled"
$dest = "K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns\DontBeFooled"
robocopy $src $dest /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { Write-Error "robocopy failed ($LASTEXITCODE)"; exit 1 }
Write-Output "Deployed to $dest"
exit 0
