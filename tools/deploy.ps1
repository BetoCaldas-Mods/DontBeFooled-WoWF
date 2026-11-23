# Copies the addon into the WoW Forever AddOns folder, leaving out what .pkgmeta leaves out of releases
# (dev folders, dot-files) and the local-only folders.
$src = Join-Path $PSScriptRoot ".."
$dest = "K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns\DontBeFooled"
robocopy $src $dest /MIR /NFL /NDL /NJH /NJS /NP `
	/XD art docs tests tools .git monitor .superpowers node_modules `
	/XF README.md .pkgmeta .gitignore .gitattributes | Out-Null
if ($LASTEXITCODE -ge 8) { Write-Error "robocopy failed ($LASTEXITCODE)"; exit 1 }
Write-Output "Deployed to $dest"
exit 0
