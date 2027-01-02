#Requires -Version 5.1
<#
.SYNOPSIS
  Generates WWWCRevision.h from git metadata (same format as cd-manipulator-kai).

.DESCRIPTION
  Writes revision macros and WWWC_GENERATED_APP_VERSION to OutputFile.
  The file is only rewritten when its contents change so incremental builds
  do not recompile unnecessarily.
#>
param(
  [Parameter(Mandatory)][string]$SourceDir,
  [Parameter(Mandatory)][string]$OutputFile
)

$ErrorActionPreference = "Stop"

$revDescribe = "unknown"
$revDate = "0"
$revBranch = "LOCAL"
$revHash = "0"
$revTag = ""
$revNum = 0
$revHasGit = $false

$git = Get-Command git -ErrorAction SilentlyContinue
if ($git) {
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    $describeOut = (& $git.Source -C $SourceDir describe --long --tags 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -eq 0 -and $describeOut -match '^(.+)-([0-9]+)-g([0-9a-fA-F]+)$') {
      $revDescribe = $describeOut
      $revTag = $Matches[1]
      $revNum = [int]$Matches[2]
      $revHash = $Matches[3]
    } else {
      $hashOut = (& $git.Source -C $SourceDir rev-parse --short HEAD 2>$null | Out-String).Trim()
      if ($LASTEXITCODE -eq 0 -and $hashOut) {
        $revHash = $hashOut
        $revDescribe = $hashOut
      }
    }

    $branchOut = (& $git.Source -C $SourceDir symbolic-ref --short HEAD 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -eq 0 -and $branchOut) {
      $revBranch = $branchOut
    }

    $dateOut = (& $git.Source -C $SourceDir log -1 --date=format:%Y-%m-%d --pretty=format:%ad 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -eq 0 -and $dateOut) {
      $revDate = $dateOut
    }
  } finally {
    $ErrorActionPreference = $prevEap
  }

  if ($revHash -ne "0" -and $revDate -ne "0") {
    $revHasGit = $true
  }
}

# Clamp to 16-bit unsigned range for Windows VS_VERSION_INFO FILEVERSION.
if ($revNum -gt 65535) {
  $revFileNum = 65535
} else {
  $revFileNum = $revNum
}

# Read WWWC_VERSION_STR from version.h so WWWC_GENERATED_APP_VERSION can be
# emitted as a single string literal (rc.exe does not reliably concatenate).
$baseVersion = ""
$versionHeader = Join-Path $SourceDir "version.h"
if (Test-Path $versionHeader) {
  $verText = [IO.File]::ReadAllText($versionHeader)
  if ($verText -match '#define[ \t]+WWWC_VERSION_STR[ \t]+"([^"]+)"') {
    $baseVersion = $Matches[1]
  }
}

$branchSuffix = ""
if ($revBranch -ne "main" -and $revBranch -ne "master" -and $revBranch -ne "LOCAL") {
  $branchSuffix = ".$revBranch"
}

$generatedAppVersion = ""
if ($revHasGit -and $baseVersion) {
  $generatedAppVersion = "$baseVersion$branchSuffix (git-$revDate-$revHash)"
} elseif ($baseVersion) {
  $generatedAppVersion = $baseVersion
}

function Escape-CString([string]$s) {
  return $s.Replace('\', '\\').Replace('"', '\"')
}

$lines = @(
  "#pragma once"
  "// $revDescribe"
  "#define WWWC_REV_DATE `"$(Escape-CString $revDate)`""
  "#define WWWC_REV_BRANCH `"$(Escape-CString $revBranch)`""
  "#define WWWC_REV_HASH `"$(Escape-CString $revHash)`""
  "#define WWWC_REV_TAG `"$(Escape-CString $revTag)`""
  "#define WWWC_REV_NUM $revNum"
  "#define WWWC_REV_FILE_NUM $revFileNum"
)
if ($generatedAppVersion) {
  $lines += "#define WWWC_GENERATED_APP_VERSION `"$(Escape-CString $generatedAppVersion)`""
}
$content = ($lines -join "`r`n") + "`r`n"

$write = $true
if (Test-Path $OutputFile) {
  $existing = [IO.File]::ReadAllText($OutputFile)
  if ($existing -ceq $content) {
    $write = $false
  }
}

if ($write) {
  $outDir = Split-Path -Parent $OutputFile
  if ($outDir) {
    New-Item -ItemType Directory -Force $outDir | Out-Null
  }
  [IO.File]::WriteAllText($OutputFile, $content, (New-Object System.Text.UTF8Encoding $false))
}
