$ErrorActionPreference = 'Stop'

# azd runs hooks from the project root, but don't rely on it
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

try {
    # write out the .env file with the outputs from the Azure deployment
    Write-Host 'Writing .env file...'
    $template = Join-Path $root '.env.example'
    if (-not (Test-Path $template)) { throw "$template not found." }

    $missing = @()
    $lines = Get-Content $template | ForEach-Object {
        if ($_ -match '^\s*([A-Z0-9_]+)\s*=') {
            $key = $Matches[1]
            $value = [Environment]::GetEnvironmentVariable($key)
            if ([string]::IsNullOrEmpty($value)) { $missing += $key }
            "$key=$value"
        }
        else { $_ }
    }
    if ($missing.Count -gt 0) {
        throw "Missing azd outputs for: $($missing -join ', '). Check the outputs in azure/main.bicep."
    }
    $lines | Set-Content -Path (Join-Path $root '.env') -Encoding utf8

    # agent creation
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
        throw 'uv is not installed. See https://docs.astral.sh/uv/getting-started/installation/'
    }

    # creates .venv and installs the pyproject.toml deps from uv.lock
    Write-Host 'Syncing Python environment with uv...'
    & uv sync
    if ($LASTEXITCODE -ne 0) { throw "uv sync failed with exit code $LASTEXITCODE." }

    Write-Host 'Creating the agent...'
    & uv run create_agent.py
    if ($LASTEXITCODE -ne 0) { throw "create_agent.py failed with exit code $LASTEXITCODE." }

    Write-Host "Agent created with the Bing Custom Search tool. Chat with it using 'uv run run_agent.py'."
}
finally {
    Pop-Location
}
