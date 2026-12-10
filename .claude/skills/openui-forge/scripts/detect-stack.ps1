# OpenUI Forge — Stack Detection Script (PowerShell)
# Outputs JSON with project state for the agent to consume
# Always exits 0; the JSON payload conveys the actual state.

$ErrorActionPreference = "SilentlyContinue"

# ── helpers ──────────────────────────────────────────────────────────────────

# Skip generated directories before descending, using names below the scan root.
$excludedDirectories = @("node_modules", ".git", ".next", "dist", "build", "out", ".turbo", ".vercel", "coverage")

function Get-SourceFiles {
    param([string]$Path = ".", [int]$Depth = [int]::MaxValue)
    Get-ChildItem -LiteralPath $Path -File
    if ($Depth -eq 0) { return }
    foreach ($directory in (Get-ChildItem -LiteralPath $Path -Directory)) {
        if ($directory.Name -notin $excludedDirectories -and -not ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Get-SourceFiles -Path $directory.FullName -Depth ($Depth - 1)
        }
    }
}

$sourceFiles = @(Get-SourceFiles)

function Search-SourceFiles {
    param(
        [string]$Pattern,
        [string[]]$Extensions = @(".ts", ".tsx", ".js", ".jsx")
    )
    $paths = @($sourceFiles | Where-Object { $_.Extension -in $Extensions } | ForEach-Object FullName)
    if ($paths.Count -gt 0) {
        Select-String -LiteralPath $paths -Pattern $Pattern
    }
}

# ── 1. package.json ─────────────────────────────────────────────────────────

$hasPackageJson = Test-Path "package.json"

# ── 2. OpenUI dependencies ──────────────────────────────────────────────────

$hasOpenUiDeps = $false
if ($hasPackageJson) {
    $pkgContent = Get-Content "package.json" -Raw -ErrorAction SilentlyContinue
    if ($pkgContent -match '"@openuidev/') {
        $hasOpenUiDeps = $true
    }
}

# ── 3. React version ────────────────────────────────────────────────────────

$reactVersion = $null
if ($hasPackageJson) {
    # Try node_modules first (actual installed version)
    $reactPkg = "node_modules/react/package.json"
    if (Test-Path $reactPkg) {
        $reactContent = Get-Content $reactPkg -Raw -ErrorAction SilentlyContinue
        if ($reactContent -match '"version"\s*:\s*"([^"]+)"') {
            $reactVersion = $Matches[1]
        }
    }
    # Fall back to declared dependency
    if (-not $reactVersion -and $pkgContent) {
        if ($pkgContent -match '"react"\s*:\s*"[\^~]?([0-9][^"]*)"') {
            $reactVersion = $Matches[1]
        }
    }
}

# ── 4. Framework detection ──────────────────────────────────────────────────

$framework = "unknown"
$nextConfigs = Get-ChildItem -Filter "next.config.*" -ErrorAction SilentlyContinue
$viteConfigs = Get-ChildItem -Filter "vite.config.*" -ErrorAction SilentlyContinue

if ($nextConfigs) {
    $framework = "nextjs"
} elseif ($viteConfigs) {
    $framework = "vite"
} elseif ($hasPackageJson -and $pkgContent -match '"react-scripts"') {
    $framework = "cra"
}

# ── 5 & 6. Component library (createLibrary) ────────────────────────────────

$hasComponentLibrary = $false
$libraryPath = $null
$libHits = Search-SourceFiles -Pattern "createLibrary"
if ($libHits) {
    $hasComponentLibrary = $true
    $libraryPath = ($libHits | Select-Object -First 1).Path
    # Normalize to relative path
    $libraryPath = $libraryPath -replace [regex]::Escape((Get-Location).Path + [IO.Path]::DirectorySeparatorChar), "./"
    $libraryPath = $libraryPath -replace '\\', '/'
}

# ── 7 & 8. System prompt ────────────────────────────────────────────────────

$hasSystemPrompt = $false
$promptPath = $null
$promptHits = $sourceFiles | Where-Object Name -eq "system-prompt.txt"

if ($promptHits) {
    $firstPrompt = $promptHits | Select-Object -First 1
    if ($firstPrompt.Length -gt 0) {
        $hasSystemPrompt = $true
        $promptPath = $firstPrompt.FullName -replace [regex]::Escape((Get-Location).Path + [IO.Path]::DirectorySeparatorChar), "./"
        $promptPath = $promptPath -replace '\\', '/'
    }
}

# ── 9 & 10. Backend route ───────────────────────────────────────────────────

$hasBackendRoute = $false
$backendPath = $null
$routeHits = $sourceFiles |
    Where-Object { $_.Name -in @("route.ts", "route.js") -and $_.FullName -match '[\\\/]api[\\\/]chat[\\\/]' }

if ($routeHits) {
    $hasBackendRoute = $true
    $backendPath = ($routeHits | Select-Object -First 1).FullName -replace [regex]::Escape((Get-Location).Path + [IO.Path]::DirectorySeparatorChar), "./"
    $backendPath = $backendPath -replace '\\', '/'
}

# ── 11. Frontend page with AgentInterface or legacy chat components ──────────────

$hasFrontendPage = $false
$pageHits = Search-SourceFiles -Pattern "(AgentInterface|FullScreen|Copilot|ChatProvider|Renderer.*@openuidev/react-lang)"
if ($pageHits) {
    $hasFrontendPage = $true
}

# ── 12. CSS imports ─────────────────────────────────────────────────────────

$hasCssImports = $false
$cssHits = Search-SourceFiles -Pattern "@openuidev/react-ui" -Extensions @(".ts", ".tsx", ".js", ".jsx", ".css")
if ($cssHits) {
    $hasCssImports = $true
}

# ── 13. Backend language ────────────────────────────────────────────────────

$backendLanguage = "typescript"
$shallowFiles = @(Get-SourceFiles -Depth 3)

$pyFiles = $shallowFiles | Where-Object Extension -eq ".py"
if ($pyFiles) {
    $pyHits = $pyFiles | Select-String -Pattern "(fastapi|flask|openai|anthropic|langchain)" -ErrorAction SilentlyContinue
    if ($pyHits) { $backendLanguage = "python" }
}

$goFiles = $shallowFiles | Where-Object Extension -eq ".go"
if ($goFiles) {
    $goHits = $goFiles | Select-String -Pattern "(net/http|gin|echo|fiber)" -ErrorAction SilentlyContinue
    if ($goHits) { $backendLanguage = "go" }
}

$rsFiles = $shallowFiles | Where-Object Extension -eq ".rs"
if ($rsFiles) {
    $rsHits = $rsFiles | Select-String -Pattern "(actix|axum|rocket|hyper)" -ErrorAction SilentlyContinue
    if ($rsHits) { $backendLanguage = "rust" }
}

# ── 14. LLM provider ────────────────────────────────────────────────────────

$llmProvider = "unknown"

$openaiHits = Search-SourceFiles -Pattern "from ['\x22]openai['\x22]|require\(['\x22]openai['\x22]\)"
if ($openaiHits) {
    $llmProvider = "openai"
} else {
    $anthropicHits = Search-SourceFiles -Pattern "@anthropic-ai/sdk"
    if ($anthropicHits) {
        $llmProvider = "anthropic"
    } else {
        $langchainHits = Search-SourceFiles -Pattern "@langchain/"
        if ($langchainHits) {
            $llmProvider = "langchain"
        } else {
            $vercelHits = Search-SourceFiles -Pattern "from ['\x22]ai['\x22]|require\(['\x22]ai['\x22]\)"
            if ($vercelHits) {
                $llmProvider = "vercel-ai"
            }
        }
    }
}

# ── Emit JSON ────────────────────────────────────────────────────────────────

function To-JsonValue($val) {
    if ($null -eq $val) { return "null" }
    # NB: `return if (...) {...}` is not valid here — it silently fails under
    # SilentlyContinue and falls through to the string branch, emitting "False".
    if ($val -is [bool]) {
        if ($val) { return "true" } else { return "false" }
    }
    return "`"$($val -replace '\\', '\\\\' -replace '"', '\"')`""
}

$json = @"
{
  "has_package_json": $(To-JsonValue $hasPackageJson),
  "has_openui_deps": $(To-JsonValue $hasOpenUiDeps),
  "react_version": $(To-JsonValue $reactVersion),
  "framework": $(To-JsonValue $framework),
  "has_component_library": $(To-JsonValue $hasComponentLibrary),
  "library_path": $(To-JsonValue $libraryPath),
  "has_system_prompt": $(To-JsonValue $hasSystemPrompt),
  "prompt_path": $(To-JsonValue $promptPath),
  "has_backend_route": $(To-JsonValue $hasBackendRoute),
  "backend_path": $(To-JsonValue $backendPath),
  "has_frontend_page": $(To-JsonValue $hasFrontendPage),
  "has_css_imports": $(To-JsonValue $hasCssImports),
  "backend_language": $(To-JsonValue $backendLanguage),
  "llm_provider": $(To-JsonValue $llmProvider)
}
"@

Write-Output $json
exit 0
