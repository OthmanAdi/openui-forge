#!/usr/bin/env bash
# OpenUI Forge — Stack Detection Script
# Outputs JSON with project state for the agent to consume
# Always exits 0; the JSON payload conveys the actual state.

set -euo pipefail

# ── helpers ──────────────────────────────────────────────────────────────────

json_bool()  { [[ "$1" == "true" ]] && echo "true" || echo "false"; }
json_str()   { printf '"%s"' "${1//\"/\\\"}"; }
json_null()  { echo "null"; }

# Build products contain bundled copies of source. Prune them before searching.
excluded_dirs=(node_modules .git .next dist build out .turbo .vercel coverage)
grep_excludes=("${excluded_dirs[@]/#/--exclude-dir=}")
prune_dirs=(-type d \( -name "${excluded_dirs[0]}")
for dir in "${excluded_dirs[@]:1}"; do
    prune_dirs+=(-o -name "$dir")
done
prune_dirs+=(\) -prune -o)

sgrep() { grep -r "${grep_excludes[@]}" "$@" 2>/dev/null || true; }
first_source() { find . "${prune_dirs[@]}" -type f \( "$@" \) -print -quit 2>/dev/null || true; }

has_shallow_source() {
    [[ -n "$(find . -maxdepth 3 "${prune_dirs[@]}" -type f -name "$1" -print -quit 2>/dev/null)" ]]
}

# ── 1. package.json ─────────────────────────────────────────────────────────

has_package_json=false
[[ -f "package.json" ]] && has_package_json=true

# ── 2. OpenUI dependencies ──────────────────────────────────────────────────

has_openui_deps=false
if [[ "$has_package_json" == "true" ]]; then
    if grep -qE '"@openuidev/' package.json 2>/dev/null; then
        has_openui_deps=true
    fi
fi

# ── 3. React version ────────────────────────────────────────────────────────

react_version="null"
if [[ "$has_package_json" == "true" ]]; then
    # Try node_modules first (actual installed version)
    if [[ -f "node_modules/react/package.json" ]]; then
        ver=$(grep -oE '"version"[[:space:]]*:[[:space:]]*"[^"]+"' node_modules/react/package.json 2>/dev/null | head -n1 | sed -E 's/.*"([^"]+)"$/\1/' || true)
        [[ -n "$ver" ]] && react_version="\"$ver\""
    fi
    # Fall back to declared dependency
    if [[ "$react_version" == "null" ]]; then
        ver=$(grep -oE '"react"[[:space:]]*:[[:space:]]*"[~^]?[0-9][^"]*"' package.json 2>/dev/null | head -n1 | sed -E 's/.*"([~^]?[0-9][^"]*)"$/\1/; s/^[~^]//' || true)
        [[ -n "$ver" ]] && react_version="\"$ver\""
    fi
fi

# ── 4. Framework detection ──────────────────────────────────────────────────

framework="unknown"
if ls next.config.* 1>/dev/null 2>&1; then
    framework="nextjs"
elif ls vite.config.* 1>/dev/null 2>&1; then
    framework="vite"
elif [[ "$has_package_json" == "true" ]] && grep -q '"react-scripts"' package.json 2>/dev/null; then
    framework="cra"
fi

# ── 5 & 6. Component library (createLibrary) ────────────────────────────────

has_component_library=false
library_path="null"
lib_hit=$(sgrep -l "createLibrary" --include="*.ts" --include="*.tsx" --include="*.js" --include="*.jsx" . | head -n1)
if [[ -n "$lib_hit" ]]; then
    has_component_library=true
    library_path=$(json_str "$lib_hit")
fi

# ── 7 & 8. System prompt ────────────────────────────────────────────────────

has_system_prompt=false
prompt_path="null"
prompt_hit=$(first_source -name "system-prompt.txt")
if [[ -n "$prompt_hit" && -s "$prompt_hit" ]]; then
    has_system_prompt=true
    prompt_path=$(json_str "$prompt_hit")
fi

# ── 9 & 10. Backend route ───────────────────────────────────────────────────

has_backend_route=false
backend_path="null"
route_hit=$(first_source -path "*/api/chat/route.*")
if [[ -n "$route_hit" ]]; then
    has_backend_route=true
    backend_path=$(json_str "$route_hit")
fi

# ── 11. Frontend page with AgentInterface or legacy chat components ──────────────

has_frontend_page=false
page_hit=$(sgrep -lE "(AgentInterface|FullScreen|Copilot|ChatProvider|Renderer.*@openuidev/react-lang)" --include="*.tsx" --include="*.jsx" --include="*.ts" --include="*.js" . | head -n1)
if [[ -n "$page_hit" ]]; then
    has_frontend_page=true
fi

# ── 12. CSS imports ─────────────────────────────────────────────────────────

has_css_imports=false
css_hit=$(sgrep -l "@openuidev/react-ui" --include="*.ts" --include="*.tsx" --include="*.js" --include="*.jsx" --include="*.css" . | head -n1)
if [[ -n "$css_hit" ]]; then
    has_css_imports=true
fi

# ── 13. Backend language ────────────────────────────────────────────────────

backend_language="typescript"  # default assumption for Node projects
if has_shallow_source "*.py"; then
    py_hit=$(sgrep -lE "(fastapi|flask|openai|anthropic|langchain)" --include="*.py" . | head -n1)
    [[ -n "$py_hit" ]] && backend_language="python"
fi
if has_shallow_source "*.go"; then
    go_hit=$(sgrep -lE "(net/http|gin|echo|fiber)" --include="*.go" . | head -n1)
    [[ -n "$go_hit" ]] && backend_language="go"
fi
if has_shallow_source "*.rs"; then
    rs_hit=$(sgrep -lE "(actix|axum|rocket|hyper)" --include="*.rs" . | head -n1)
    [[ -n "$rs_hit" ]] && backend_language="rust"
fi

# ── 14. LLM provider ────────────────────────────────────────────────────────

# Use a real grep here (not sgrep): sgrep ends in `|| true` and always returns 0,
# which would make every branch below match. ts_has returns non-zero on no match.
ts_has() { grep -rqE "${grep_excludes[@]}" --include="*.ts" --include="*.tsx" --include="*.js" --include="*.jsx" "$1" . 2>/dev/null; }

llm_provider="unknown"
if ts_has "from ['\"]openai['\"]|require\(['\"]openai['\"]"; then
    llm_provider="openai"
elif ts_has "@anthropic-ai/sdk"; then
    llm_provider="anthropic"
elif ts_has "@langchain/"; then
    llm_provider="langchain"
elif ts_has "from ['\"]ai['\"]|require\(['\"]ai['\"]"; then
    llm_provider="vercel-ai"
fi

# ── Emit JSON ────────────────────────────────────────────────────────────────

cat <<EOJSON
{
  "has_package_json": $has_package_json,
  "has_openui_deps": $has_openui_deps,
  "react_version": $react_version,
  "framework": "$framework",
  "has_component_library": $has_component_library,
  "library_path": $library_path,
  "has_system_prompt": $has_system_prompt,
  "prompt_path": $prompt_path,
  "has_backend_route": $has_backend_route,
  "backend_path": $backend_path,
  "has_frontend_page": $has_frontend_page,
  "has_css_imports": $has_css_imports,
  "backend_language": "$backend_language",
  "llm_provider": "$llm_provider"
}
EOJSON

exit 0
