# Builds dist\DontBeFooled-<version>.zip for a manual CurseForge upload.
# The zip holds one DontBeFooled folder with only the addon files; @project-version@ in the .toc becomes <version>.
# Usage: powershell -File tools\package.ps1 -Version 0.1.0
param([Parameter(Mandatory = $true)][string]$Version)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = Resolve-Path (Join-Path $PSScriptRoot "..")
$include = @("DontBeFooled.toc", "LICENSE", "THIRD_PARTY_LICENSES.txt", "Core", "Data", "Locales", "Media", "Sources", "UI")
$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$zipPath = Join-Path $dist "DontBeFooled-$Version.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath }

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, "Create")
try {
	foreach ($item in $include) {
		$full = Join-Path $root $item
		if (-not (Test-Path $full)) { throw "missing $item" }
		$files = if ((Get-Item $full).PSIsContainer) { Get-ChildItem $full -Recurse -File } else { Get-Item $full }
		foreach ($f in $files) {
			# forward slashes: Windows PowerShell's Compress-Archive writes backslashes, which other tools misread
			$rel = $f.FullName.Substring($root.Path.Length + 1).Replace("\", "/")
			$entry = $zip.CreateEntry("DontBeFooled/$rel", "Optimal")
			$out = $entry.Open()
			try {
				if ($f.Name -eq "DontBeFooled.toc") {
					$text = [System.IO.File]::ReadAllText($f.FullName).Replace("@project-version@", $Version)
					$bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($text)
					$out.Write($bytes, 0, $bytes.Length)
				} else {
					$in = [System.IO.File]::OpenRead($f.FullName)
					try { $in.CopyTo($out) } finally { $in.Dispose() }
				}
			} finally { $out.Dispose() }
		}
	}
} finally { $zip.Dispose() }
Write-Output "Built $zipPath"
