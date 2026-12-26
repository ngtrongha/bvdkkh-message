param(
  [Parameter(Mandatory = $true)]
  [string]$Version,

  [int]$BuildNumber = 1,

  [string]$SourceDir = "apps\client\build\windows\x64\runner\Release",

  [string]$OutputDir = "dist",

  [string]$GithubRepo = "",

  [string]$ReleaseNotes = "",

  [string]$ManifestSignature = "",

  [string]$SigningKeyB64 = "",

  [switch]$SkipExe,

  [switch]$SkipMsi
)

$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$ResolvedSource = if ([System.IO.Path]::IsPathRooted($SourceDir)) { $SourceDir } else { Join-Path $RepoRoot $SourceDir }
$ResolvedOutput = if ([System.IO.Path]::IsPathRooted($OutputDir)) { $OutputDir } else { Join-Path $RepoRoot $OutputDir }
$IconPath = Join-Path $RepoRoot "apps\client\windows\runner\resources\app_icon.ico"

if (-not (Test-Path $ResolvedSource)) {
  throw "Source directory not found: $ResolvedSource"
}

foreach ($required in @("BVDKKH-Message.exe", "flutter_windows.dll", "client_core.dll", "data")) {
  $checkPath = Join-Path $ResolvedSource $required
  if (-not (Test-Path $checkPath)) {
    throw "Missing required release file/folder: $checkPath"
  }
}

$CleanVersion = $Version.TrimStart('v', 'V')
$Tag = "v$CleanVersion"

if (Test-Path $ResolvedOutput) {
  Remove-Item -Recurse -Force $ResolvedOutput
}
New-Item -ItemType Directory -Force -Path $ResolvedOutput | Out-Null

$StageDir = Join-Path ([System.IO.Path]::GetTempPath()) ("bvdkkh_stage_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $StageDir | Out-Null

$MarkerFile = Join-Path ([System.IO.Path]::GetTempPath()) ("bvdkkh_msi_flag_" + [System.Guid]::NewGuid().ToString("N") + ".flag")
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

try {
  # Stage clean copy excluding any local runtime app_data folder
  Get-ChildItem -Path $ResolvedSource -Force | Where-Object { $_.Name -ne "app_data" } | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination $StageDir -Recurse -Force
  }

  $ArtifactsMap = [ordered]@{}
  $ShaLines = New-Object System.Collections.Generic.List[string]

  function Add-ArtifactEntry {
    param(
      [string]$Key,
      [string]$FilePath
    )
    if (-not (Test-Path $FilePath)) { return }
    $fileInfo = Get-Item $FilePath
    $hash = (Get-FileHash -Path $FilePath -Algorithm SHA256).Hash.ToLowerInvariant()
    $url = if (-not [string]::IsNullOrWhiteSpace($GithubRepo)) {
      "https://github.com/$GithubRepo/releases/download/$Tag/$($fileInfo.Name)"
    } else {
      "/api/v1/releases/download/$($fileInfo.Name)"
    }
    $ArtifactsMap[$Key] = [ordered]@{
      filename   = $fileInfo.Name
      url        = $url
      sha256     = $hash
      size_bytes = [int64]$fileInfo.Length
    }
    $ShaLines.Add("$hash  $($fileInfo.Name)")
  }

  # 1. Portable ZIP
  $ZipName = "BVDKKH-Message-v$CleanVersion-windows-x64-portable.zip"
  $ZipPath = Join-Path $ResolvedOutput $ZipName
  Write-Host "Creating portable ZIP: $ZipPath"
  Compress-Archive -Path (Join-Path $StageDir "*") -DestinationPath $ZipPath -CompressionLevel Optimal -Force
  Add-ArtifactEntry -Key "windows_zip" -FilePath $ZipPath

  # 2. Inno Setup installer (.exe)
  if (-not $SkipExe) {
    $IsccCmd = Get-Command "ISCC.exe" -ErrorAction SilentlyContinue
    $IsccPath = if ($IsccCmd) {
      $IsccCmd.Source
    } elseif (Test-Path "C:\Program Files (x86)\Inno Setup 6\ISCC.exe") {
      "C:\Program Files (x86)\Inno Setup 6\ISCC.exe"
    } elseif (Test-Path "C:\Program Files\Inno Setup 6\ISCC.exe") {
      "C:\Program Files\Inno Setup 6\ISCC.exe"
    } else {
      throw "Inno Setup compiler (ISCC.exe) not found. Install Inno Setup 6 or pass -SkipExe."
    }

    $IssPath = Join-Path $PSScriptRoot "bvdkkh_setup.iss"
    Write-Host "Building Inno Setup EXE via $IsccPath"
    & $IsccPath `
      "/DMyAppVersion=$CleanVersion" `
      "/DMySourceDir=$StageDir" `
      "/DMyOutputDir=$ResolvedOutput" `
      "/DMyIconPath=$IconPath" `
      $IssPath
    if ($LASTEXITCODE -ne 0) {
      throw "ISCC.exe failed with exit code $LASTEXITCODE"
    }
    $ExePath = Join-Path $ResolvedOutput "BVDKKH-Message-Setup-v$CleanVersion-windows-x64.exe"
    Add-ArtifactEntry -Key "windows_exe" -FilePath $ExePath
  }

  # 3. WiX v5 Windows Installer (.msi)
  if (-not $SkipMsi) {
    $WixCmd = Get-Command "wix" -ErrorAction SilentlyContinue
    if (-not $WixCmd) {
      throw "WiX v5 CLI (wix) not found. Install via 'dotnet tool install --global wix --version 5.0.2' or pass -SkipMsi."
    }

    [System.IO.File]::WriteAllText($MarkerFile, "msi`n", $Utf8NoBom)
    $MsiVersion = "$CleanVersion.$BuildNumber"
    $MsiPath = Join-Path $ResolvedOutput "BVDKKH-Message-v$CleanVersion-windows-x64.msi"
    $WxsPath = Join-Path $PSScriptRoot "bvdkkh_installer.wxs"
    Write-Host "Building WiX MSI ($MsiVersion): $MsiPath"
    & $WixCmd.Source build $WxsPath `
      -arch x64 `
      -d "SourceDir=$StageDir" `
      -d "AppVersion=$MsiVersion" `
      -d "IconPath=$IconPath" `
      -d "MarkerFile=$MarkerFile" `
      -o $MsiPath
    if ($LASTEXITCODE -ne 0) {
      throw "wix build failed with exit code $LASTEXITCODE"
    }
    Add-ArtifactEntry -Key "windows_msi" -FilePath $MsiPath
  }

  # Write SHA256SUMS.txt
  $ShaFile = Join-Path $ResolvedOutput "SHA256SUMS.txt"
  [System.IO.File]::WriteAllText($ShaFile, ($ShaLines -join "`n") + "`n", $Utf8NoBom)

  # Write latest.json manifest
  $Manifest = [ordered]@{
    version       = $CleanVersion
    build_number  = $BuildNumber
    tag           = $Tag
    published_at  = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    release_notes = $ReleaseNotes
    signature     = $ManifestSignature
    artifacts     = $ArtifactsMap
  }
  $ManifestJson = $Manifest | ConvertTo-Json -Depth 6
  $ManifestPath = Join-Path $ResolvedOutput "latest.json"
  [System.IO.File]::WriteAllText($ManifestPath, $ManifestJson + "`n", $Utf8NoBom)

  $EffectiveSigningKey = if (-not [string]::IsNullOrWhiteSpace($SigningKeyB64)) {
    $SigningKeyB64
  } else {
    $env:UPDATE_SIGNING_PRIVATE_KEY_B64
  }
  if ([string]::IsNullOrWhiteSpace($ManifestSignature) -and -not [string]::IsNullOrWhiteSpace($EffectiveSigningKey)) {
    $prevKey = $env:UPDATE_SIGNING_PRIVATE_KEY_B64
    try {
      $env:UPDATE_SIGNING_PRIVATE_KEY_B64 = $EffectiveSigningKey
      $SignExe = Join-Path $RepoRoot "target\release\sign_release.exe"
      if (Test-Path $SignExe) {
        Write-Host "Signing latest.json using $SignExe"
        & $SignExe sign $ManifestPath
      } else {
        Write-Host "Signing latest.json using cargo run --bin sign_release"
        & cargo run --quiet --package hospital-chat-server --bin sign_release -- sign $ManifestPath
      }
      if ($LASTEXITCODE -ne 0) {
        throw "sign_release failed with exit code $LASTEXITCODE"
      }
    } finally {
      $env:UPDATE_SIGNING_PRIVATE_KEY_B64 = $prevKey
    }
  }

  Write-Host "Release packaging complete:"
  Get-ChildItem -Path $ResolvedOutput | Select-Object Name, Length | Format-Table -AutoSize
} finally {
  if (Test-Path $StageDir) {
    Remove-Item -Recurse -Force $StageDir -ErrorAction SilentlyContinue
  }
  if (Test-Path $MarkerFile) {
    Remove-Item -Force $MarkerFile -ErrorAction SilentlyContinue
  }
}
