# Cursor RTL Chat Fix — Windows installer
# Usage: .\install.ps1 -CursorOut "D:\programs\cursor\cursor\resources\app\out"

param(
    [string]$CursorOut = "D:\programs\cursor\cursor\resources\app\out"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$RtlSrc = Join-Path $RepoRoot "rtl.js"
$PatchSrc = Join-Path $RepoRoot "main.patch.js"
$AppRoot = Split-Path $CursorOut -Parent
$RtlDst = Join-Path $CursorOut "rtl.js"
$MoltenRenderer = Join-Path $AppRoot "molten\dist\renderer"
$MoltenIndex = Join-Path $MoltenRenderer "index.html"
$MoltenRtlDst = Join-Path $MoltenRenderer "rtl.js"
$MainJs = Join-Path $CursorOut "main.js"
$WorkbenchHtml = Join-Path $CursorOut "vs\code\electron-sandbox\workbench\workbench.html"
$ScriptTag = '<script src="../../../../rtl.js"></script>'
$MoltenScriptTag = '<script src="./rtl.js"></script>'
$MoltenScriptBlock = @"
    <!-- Cursor RTL Chat Fix -->
    $MoltenScriptTag
"@
$PatchMarker = "rtl.js"
$MainPatchMinVersion = "3.29.9"
$patchRegex = [regex]'import\{createRequire\}from"module";[\s\S]*?\}\)\(\);'
$modernMainRegex = [regex]'(?m)\*/\s*\r?\n!function\(\)\{try\{var e="undefined"'

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

function Read-TextStripBom {
    param([string]$Path)
    $text = [System.IO.File]::ReadAllText($Path)
    if ($text.Length -gt 0 -and [int][char]$text[0] -eq 0xFEFF) {
        $text = $text.Substring(1)
    }
    return $text
}

function Test-ModernCursorMain {
    param([string]$Content)
    return $modernMainRegex.IsMatch($Content)
}

function Remove-RtlMainPatch {
    param([string]$Content)

    $m = $patchRegex.Match($Content)
    if ($m.Success) {
        return @{
            Content = $Content.Substring(0, $m.Index) + $Content.Substring($m.Index + $m.Length)
            Removed = $true
        }
    }
    return @{ Content = $Content; Removed = $false }
}

function Get-CursorSemVersion {
    param([string]$OutDir)

    $packageJson = Join-Path (Split-Path $OutDir -Parent) "package.json"
    if (Test-Path $packageJson) {
        $meta = Get-Content $packageJson -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($meta.version) {
            return [string]$meta.version
        }
    }

    $cursor = Get-Command cursor -ErrorAction SilentlyContinue
    if ($cursor) {
        $banner = & cursor -v 2>&1 | Out-String
        if ($banner -match '(\d+\.\d+\.\d+)') {
            return $Matches[1]
        }
    }

    return $null
}

function Test-SemVerAtLeast {
    param(
        [string]$Version,
        [string]$Minimum
    )

    $left = $Version -split '\.'
    $right = $Minimum -split '\.'
    $count = [Math]::Max($left.Count, $right.Count)

    for ($i = 0; $i -lt $count; $i++) {
        $a = 0
        $b = 0
        if ($i -lt $left.Count) { $a = [int]$left[$i] }
        if ($i -lt $right.Count) { $b = [int]$right[$i] }
        if ($a -gt $b) { return $true }
        if ($a -lt $b) { return $false }
    }

    return $true
}

if (-not (Test-Path $CursorOut)) {
    Write-Error "Cursor out folder not found: $CursorOut"
}
if (-not (Test-Path $MainJs)) {
    Write-Error "main.js not found: $MainJs"
}
if (-not (Test-Path $WorkbenchHtml)) {
    Write-Error "workbench.html not found: $WorkbenchHtml"
}

# Backup
$BackupDir = Join-Path $RepoRoot "backup"
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
$Stamp = Get-Date -Format "yyyyMMdd-HHmmss"
Copy-Item $MainJs (Join-Path $BackupDir "main.js.$Stamp.bak") -Force
Copy-Item $WorkbenchHtml (Join-Path $BackupDir "workbench.html.$Stamp.bak") -Force
if (Test-Path $MoltenIndex) {
    Copy-Item $MoltenIndex (Join-Path $BackupDir "molten-index.html.$Stamp.bak") -Force
}
if (Test-Path $RtlDst) {
    Copy-Item $RtlDst (Join-Path $BackupDir "rtl.js.$Stamp.bak") -Force
}

# Copy rtl.js (classic workbench + molten glass UI)
Copy-Item $RtlSrc $RtlDst -Force
$moltenRtlUpdated = $false
if (Test-Path $MoltenRenderer) {
    Copy-Item $RtlSrc $MoltenRtlDst -Force
    $moltenRtlUpdated = $true
    Write-Host "[OK] Copied rtl.js (out + molten renderer)"
} else {
    Write-Host "[OK] Copied rtl.js"
}

# Patch main.js (older Cursor only; 3.29.9+ loads rtl.js from workbench.html only)
$mainContent = Read-TextStripBom -Path $MainJs
$cursorVersion = Get-CursorSemVersion -OutDir $CursorOut
$skipMainPatch = $false

if ($cursorVersion -and (Test-SemVerAtLeast -Version $cursorVersion -Minimum $MainPatchMinVersion)) {
    $skipMainPatch = $true
    Write-Host "[INFO] Cursor $cursorVersion - skipping main.js patch (>= $MainPatchMinVersion)"
} elseif ($cursorVersion) {
    Write-Host "[INFO] Cursor $cursorVersion - main.js patch enabled"
} elseif (Test-ModernCursorMain -Content $mainContent) {
    $skipMainPatch = $true
    Write-Host "[WARN] Could not read version; main.js matches 3.29.9+ layout - skipping main.js patch"
} else {
    Write-Host "[WARN] Could not detect Cursor version; legacy main.js patch enabled"
}

$patch = (Read-TextStripBom -Path $PatchSrc).Trim()
$loaderUpdated = $false
$patchMatch = $patchRegex.Match($mainContent)

if ($skipMainPatch) {
    if ($mainContent -match '(?ms)\*/\s*\r?\n(.*?)(?=!function\(\)\{try\{var e="undefined")') {
        $between = $Matches[1]
        if ($between -match 'rtl\.js|createRequire') {
            Write-Host "[WARN] RTL loader is inserted before the Sentry block (this breaks startup on 3.29.9+)."
            Write-Host "       Run .\restore-main.ps1 with a backup from THIS Cursor version, then install again."
        }
    }

  $removed = Remove-RtlMainPatch -Content $mainContent
  if ($removed.Removed) {
    Write-Utf8NoBom -Path $MainJs -Content $removed.Content
    $loaderUpdated = $true
    Write-Host "[OK] Removed main.js RTL loader"
  } elseif ($mainContent -match 'rtl\.js|import\{createRequire\}from"module"') {
    Write-Error @"
main.js still contains an RTL patch but it could not be removed safely.
Run: .\restore-main.ps1 -CursorOut "$CursorOut"
(use a backup from the SAME Cursor version, not an older main.js)
Then run install.ps1 again.
"@
  } else {
    Write-Host "[SKIP] main.js already clean (no RTL loader)"
  }
} elseif ($patchMatch.Success) {
    if ($patchMatch.Value -eq $patch) {
        Write-Host "[SKIP] main.js patch already current"
    } else {
        $mainContent = $mainContent.Substring(0, $patchMatch.Index) + $patch + $mainContent.Substring($patchMatch.Index + $patchMatch.Length)
        Write-Utf8NoBom -Path $MainJs -Content $mainContent
        $loaderUpdated = $true
        Write-Host "[OK] Updated main.js loader"
    }
} elseif ($mainContent -notmatch [regex]::Escape($PatchMarker)) {
    if (Test-ModernCursorMain -Content $mainContent) {
        Write-Error "This Cursor build needs workbench.html only (>= $MainPatchMinVersion). Refusing to patch main.js."
    }
    if ($mainContent -notmatch '\*/\s*\r?\n') {
        Write-Error "Could not find copyright block end in main.js"
    }
    $mainContent = $mainContent -replace '\*/\s*\r?\n', "*/`r`n$patch"
    Write-Utf8NoBom -Path $MainJs -Content $mainContent
    $loaderUpdated = $true
    Write-Host "[OK] Patched main.js"
} else {
    Write-Error "main.js mentions rtl.js but the loader line was not found. Run .\restore-main.ps1"
}

# Patch workbench.html
$html = Get-Content $WorkbenchHtml -Raw -Encoding UTF8
if ($html -notmatch [regex]::Escape($ScriptTag)) {
    $insert = "`t`t<!-- Cursor RTL Chat Fix -->`r`n`t`t$ScriptTag`r`n"
    $html = $html -replace '(<link rel="stylesheet" href="\.\./\.\./\.\./workbench/workbench\.desktop\.main\.css">)', "`$1`r`n$insert"
    Write-Utf8NoBom -Path $WorkbenchHtml -Content $html
    Write-Host "[OK] Patched workbench.html"
} else {
    Write-Host "[SKIP] workbench.html already patched"
}

# Patch molten renderer (Glass UI / Cursor 3.33+ main window)
$moltenIndexUpdated = $false
if (Test-Path $MoltenIndex) {
    $moltenHtml = Read-TextStripBom -Path $MoltenIndex
    if ($moltenHtml -match [regex]::Escape($MoltenScriptTag)) {
        Write-Host "[SKIP] molten index.html already patched"
    } elseif ($moltenHtml -match '<script type="module"') {
        $moltenHtml = $moltenHtml -replace '(\s*)<script type="module"', "$MoltenScriptBlock`$1<script type=""module"""
        Write-Utf8NoBom -Path $MoltenIndex -Content $moltenHtml
        $moltenIndexUpdated = $true
        Write-Host "[OK] Patched molten index.html (Glass UI)"
    } else {
        Write-Warning "molten index.html layout unknown; could not inject rtl.js"
    }
}

Write-Host ""
if ($skipMainPatch) {
    if ($loaderUpdated) {
        Write-Host "Restart Cursor once (File -> Exit) so the removed main.js patch takes effect."
    }
    if ($moltenIndexUpdated) {
        Write-Host "Glass UI (3.33+): rtl.js loads from molten/dist/renderer/index.html - restart once."
    } else {
        Write-Host "Classic IDE: RTL loads from workbench.html when that window is used."
    }
    Write-Host "After update.bat, Ctrl+Shift+R reloads rtl.js when the page supports it."
} elseif ($loaderUpdated) {
    Write-Host "main.js loader changed. Restart Cursor once (File -> Exit)."
    Write-Host "After that, Ctrl+Shift+R reloads rtl.js without a full restart."
} else {
    Write-Host "Reload Cursor with Ctrl+Shift+R. A full restart is not required."
}
Write-Host "Backups saved in: $BackupDir"
