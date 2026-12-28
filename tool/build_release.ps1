param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot
try {
    $configPath = Join-Path $repoRoot 'supabase.local.json'
    if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
        throw '发布已阻止：缺少 supabase.local.json。请从模板创建并填入 Project URL 与公开 anon/publishable key；禁止无配置打包。'
    }

    try {
        $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    }
    catch {
        throw '发布已阻止：supabase.local.json 不是有效 JSON。'
    }

    $fieldNames = @($config.PSObject.Properties.Name | Sort-Object)
    $expectedNames = @('SUPABASE_ANON_KEY', 'SUPABASE_URL')
    if ((Compare-Object -ReferenceObject $expectedNames -DifferenceObject $fieldNames -SyncWindow 0).Count -ne 0) {
        throw '发布已阻止：配置必须且只能包含 SUPABASE_URL 与 SUPABASE_ANON_KEY；不要放入服务端密钥。'
    }

    $supabaseUrl = [string]$config.SUPABASE_URL
    $publicKey = [string]$config.SUPABASE_ANON_KEY
    if ($supabaseUrl -notmatch '^https://[^/\s]+/?$') {
        throw '发布已阻止：SUPABASE_URL 必须是有效的 HTTPS Project URL。'
    }

    $isPublicKey = $publicKey -match '^sb_publishable_[A-Za-z0-9_-]+$'
    if ($publicKey -match '^eyJ') {
        try {
            $payload = $publicKey.Split('.')[1].Replace('-', '+').Replace('_', '/')
            switch ($payload.Length % 4) {
                2 { $payload += '==' }
                3 { $payload += '=' }
            }
            $claimsJson = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload))
            $claims = $claimsJson | ConvertFrom-Json
            $isPublicKey = $claims.role -eq 'anon'
            if ($claims.role -eq 'service_role') {
                throw 'server-role key'
            }
        }
        catch {
            throw '发布已阻止：SUPABASE_ANON_KEY 不是可识别的公开 anon key。'
        }
    }
    if (-not $isPublicKey -or $publicKey -match '^sb_secret_') {
        throw '发布已阻止：仅允许公开 anon/publishable key，禁止 service_role/secret key。'
    }

    $pubspec = Get-Content -LiteralPath (Join-Path $repoRoot 'pubspec.yaml') -Raw
    if ($pubspec -notmatch "(?m)^version:\s*$([regex]::Escape($Version))\+") {
        throw "发布已阻止：pubspec.yaml 版本与请求的 v$Version 不一致。"
    }

    Write-Output 'Supabase 发布配置已通过检查（仅公开 URL/key；配置值不输出）。'
    Write-Output "开始构建 PinDou v$Version Android 与 Windows Release。"

    & flutter build apk --release "--dart-define-from-file=$configPath"
    if ($LASTEXITCODE -ne 0) { throw "Android Release 构建失败，退出码 $LASTEXITCODE。" }

    & flutter build windows --release "--dart-define-from-file=$configPath"
    if ($LASTEXITCODE -ne 0) { throw "Windows Release 构建失败，退出码 $LASTEXITCODE。" }

    $releaseDir = Join-Path $repoRoot "build\release-v$Version"
    New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
    $apkSource = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-release.apk'
    $windowsSource = Join-Path $repoRoot 'build\windows\x64\runner\Release'
    if (-not (Test-Path -LiteralPath $apkSource -PathType Leaf)) {
        throw '发布已阻止：找不到 Android APK 构建产物。'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $windowsSource 'pindou.exe') -PathType Leaf)) {
        throw '发布已阻止：找不到 Windows Release 主程序。'
    }

    $apkTarget = Join-Path $releaseDir 'PinDou-android.apk'
    $windowsTarget = Join-Path $releaseDir 'PinDou-windows-x64.zip'
    Copy-Item -LiteralPath $apkSource -Destination $apkTarget -Force
    if (Test-Path -LiteralPath $windowsTarget) {
        Remove-Item -LiteralPath $windowsTarget -Force
    }
    Compress-Archive -Path (Join-Path $windowsSource '*') -DestinationPath $windowsTarget -CompressionLevel Optimal

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    function Test-ArchiveText {
        param(
            [Parameter(Mandatory = $true)][string]$ArchivePath,
            [Parameter(Mandatory = $true)][string]$Needle
        )
        $archive = [System.IO.Compression.ZipFile]::OpenRead($ArchivePath)
        try {
            foreach ($entry in $archive.Entries) {
                if ($entry.Length -eq 0) { continue }
                $stream = $entry.Open()
                $memory = [System.IO.MemoryStream]::new()
                try {
                    $stream.CopyTo($memory)
                    $text = [Text.Encoding]::ASCII.GetString($memory.ToArray())
                    if ($text.IndexOf($Needle, [StringComparison]::Ordinal) -ge 0) { return $true }
                }
                finally {
                    $memory.Dispose()
                    $stream.Dispose()
                }
            }
            return $false
        }
        finally {
            $archive.Dispose()
        }
    }

    foreach ($archivePath in @($apkTarget, $windowsTarget)) {
        if (-not (Test-ArchiveText -ArchivePath $archivePath -Needle $supabaseUrl)) {
            throw "发布已阻止：$([IO.Path]::GetFileName($archivePath)) 未检测到编译后的 Project URL。"
        }
        if (-not (Test-ArchiveText -ArchivePath $archivePath -Needle $publicKey)) {
            throw "发布已阻止：$([IO.Path]::GetFileName($archivePath)) 未检测到编译后的公开 anon/publishable key。"
        }
        if ((Test-ArchiveText -ArchivePath $archivePath -Needle 'service_role') -or
            (Test-ArchiveText -ArchivePath $archivePath -Needle 'SUPABASE_SERVICE_ROLE_KEY')) {
            throw "发布已阻止：$([IO.Path]::GetFileName($archivePath)) 命中禁止的高权限凭据标记。"
        }
    }

    $apkHash = (Get-FileHash -LiteralPath $apkTarget -Algorithm SHA256).Hash.ToLowerInvariant()
    $windowsHash = (Get-FileHash -LiteralPath $windowsTarget -Algorithm SHA256).Hash.ToLowerInvariant()
    $sumPath = Join-Path $releaseDir 'SHA256SUMS.txt'
    $sumLines = @(
        "$apkHash  PinDou-android.apk",
        "$windowsHash  PinDou-windows-x64.zip"
    )
    [IO.File]::WriteAllLines($sumPath, $sumLines, [Text.UTF8Encoding]::new($false))

    Write-Output '产物检查通过：APK 与 Windows ZIP 均含已配置的 Project URL/公开 key；未命中高权限密钥标记。'
    Write-Output "APK SHA-256: $apkHash"
    Write-Output "Windows ZIP SHA-256: $windowsHash"
    Write-Output "发布目录：$releaseDir"
}
finally {
    Pop-Location
}
