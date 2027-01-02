param(
    [string]$Repo = "cnleen9/ZWRT-auto-build",
    [string]$Ref = "master"
)

$ErrorActionPreference = "Stop"

$token = $env:GITHUB_TOKEN
if (-not $token) {
    $cred = 'protocol=https', 'host=github.com' | git credential fill
    $line = $cred | Where-Object { $_ -like 'password=*' } | Select-Object -First 1
    if (-not $line) {
        throw "无法从环境变量 GITHUB_TOKEN 或 git credential fill 获取 GitHub token"
    }
    $token = $line -replace '^password=', ''
}

$headers = @{
    Authorization          = "Bearer $token"
    Accept                 = "application/vnd.github+json"
    "User-Agent"           = "ZWRT-auto-build-trigger"
    "X-GitHub-Api-Version" = "2022-11-28"
}

$workflows = @(
    "build-zx279133.yml",
    "build-zx279132.yml",
    "build-zx279128s.yml"
)

foreach ($workflow in $workflows) {
    $body = @{ ref = $Ref } | ConvertTo-Json
    Invoke-RestMethod -Method Post `
        -Uri "https://api.github.com/repos/$Repo/actions/workflows/$workflow/dispatches" `
        -Headers $headers `
        -Body $body `
        -ContentType "application/json" | Out-Null
    Write-Output "dispatched $workflow"
}
