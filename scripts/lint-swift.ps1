param(
    [string]$SwiftLintPath = "$env:TEMP/SwiftLint-0.65.1-portable/swiftlint.exe",
    [switch]$DisableSourceKit
)

$ErrorActionPreference = "Stop"
$repo = (Get-Location).Path
$mirror = Join-Path $env:TEMP "novel-reader-lint-$PID"
$targets = @(
    "App/Sources",
    "Packages/NovelCore",
    "Packages/NovelEngine/Package.swift",
    "Packages/NovelEngine/Tests",
    "Packages/NovelPagination"
)
$cr = [string][char]13
$lf = [string][char]10

function ConvertToLf([string]$text) {
    $text.Replace($cr + $lf, $lf).Replace($cr, $lf)
}

try {
    New-Item -ItemType Directory -Force -Path $mirror | Out-Null
    foreach ($config in @(".swiftlint.yml", ".swiftformat")) {
        $destination = Join-Path $mirror $config
        [IO.File]::WriteAllText(
            $destination,
            (ConvertToLf ([IO.File]::ReadAllText((Join-Path $repo $config))))
        )
    }

    foreach ($target in $targets) {
        Get-ChildItem -LiteralPath (Join-Path $repo $target) -Recurse -File -Filter "*.swift" |
            ForEach-Object {
                $relative = $_.FullName.Substring($repo.Length + 1)
                $destination = Join-Path $mirror $relative
                New-Item -ItemType Directory -Force -Path (Split-Path $destination) | Out-Null
                [IO.File]::WriteAllText(
                    $destination,
                    (ConvertToLf ([IO.File]::ReadAllText($_.FullName)))
                )
            }
    }

    Push-Location $mirror
    if ($DisableSourceKit) {
        $env:SWIFTLINT_DISABLE_SOURCEKIT = "1"
    }
    & $SwiftLintPath lint --strict --no-cache $targets
    exit $LASTEXITCODE
} finally {
    Pop-Location -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $mirror -Recurse -Force -ErrorAction SilentlyContinue
}
