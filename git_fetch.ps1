param (
    [Parameter(Mandatory = $true)]
    [string]$OrgName
)

$ErrorActionPreference = "Stop"

$BaseDir = "${OrgName}_repos_zip"
$PerPage = 100
$ApiSleep = 2
$DownloadSleep = 2

New-Item -ItemType Directory -Force -Path $BaseDir | Out-Null

# Headers for GitHub API (list only)
$Headers = @{
    "User-Agent" = "PowerShell"
}
if ($env:GITHUB_TOKEN) {
    $Headers["Authorization"] = "Bearer $($env:GITHUB_TOKEN)"
}

Write-Host "[+] Fetching repository list for org: $OrgName"

$Repos = @()
$Page = 1

while ($true) {
    $Uri = "https://api.github.com/orgs/$OrgName/repos?type=all&per_page=$PerPage&page=$Page"
    $Response = Invoke-RestMethod -Uri $Uri -Headers $Headers

    if (-not $Response -or $Response.Count -eq 0) {
        break
    }

    foreach ($Repo in $Response) {
        # store only what we need
        $Repos += [PSCustomObject]@{
            Name          = $Repo.name
            DefaultBranch = $Repo.default_branch
        }
    }

    $Page++
    Start-Sleep -Seconds $ApiSleep
}

Write-Host "[+] Found $($Repos.Count) repositories"

# ---- Download ZIPs (NO API, NO GIT) ----

foreach ($Repo in $Repos) {
    $RepoName = $Repo.Name
    $Branch   = $Repo.DefaultBranch

    $ZipUrl  = "https://github.com/$OrgName/$RepoName/archive/refs/heads/$Branch.zip"
    $OutFile = Join-Path $BaseDir "$RepoName.zip"

    if (Test-Path $OutFile) {
        Write-Host "[=] Skipping $RepoName (already downloaded)"
        continue
    }

    Write-Host "[+] Downloading $RepoName ($Branch)"

    try {
        Invoke-WebRequest `
            -Uri $ZipUrl `
            -OutFile $OutFile `
            -UseBasicParsing
    }
    catch {
        Write-Host "[-] Failed to download $RepoName"
        Add-Content -Path "failed_repos.txt" -Value $RepoName
    }

    Start-Sleep -Seconds $DownloadSleep
}

Write-Host "Done. ZIP files saved in: $BaseDir"
