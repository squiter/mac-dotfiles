#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"
export OMP_MEMORY_MODEL="${OMP_MEMORY_MODEL:-openrouter/z-ai/glm-5.3-flash}"
export LAB_USER="${LAB_USER:-Brunno}"
export LAB_HANDLES="${LAB_HANDLES:-squiter,Brunno dos Santos}"
export OMP_MEMORY_STORE="${OMP_MEMORY_STORE:-${HOME}/workspace/agent-memory}"
export LAB_STORE="${LAB_STORE:-${OMP_MEMORY_STORE}}"

resolve_ext_dir() {
    local candidates=()
    if [[ -n "${OMP_MEMORY_EXT_DIR:-}" ]]; then
        candidates+=("${OMP_MEMORY_EXT_DIR}")
    fi
    candidates+=(
        "${HOME}/dev/decade/omp-extensions/harness-plugins/omp-memory"
        "${HOME}/dev/code/omp-extensions/harness-plugins/omp-memory"
    )
    for dir in "${candidates[@]}"; do
        if [[ -f "${dir}/index.ts" ]]; then
            printf '%s\n' "${dir}"
            return 0
        fi
    done
    return 1
}

if ! ext_dir="$(resolve_ext_dir)"; then
    echo "$(date -u +%FT%TZ) skipping dream: omp-memory not found" >&2
    exit 0
fi

# Source OPENROUTER_API_KEY from ~/.secrets.fish if not already set in env
if [[ -z "${OPENROUTER_API_KEY:-}" && -f "${HOME}/.secrets.fish" ]] && command -v fish >/dev/null 2>&1; then
    OPENROUTER_API_KEY="$(fish -c 'source "$HOME/.secrets.fish"; printf %s "$OPENROUTER_API_KEY"')"
    export OPENROUTER_API_KEY
fi

mkdir -p "${LAB_STORE}/journal"

bridge="${HOME}/.omp/agent/extensions/00-omp-memory-runtime.ts"
ext="${ext_dir}/index.ts"
cmd="/recall-lab dream"
if [[ "${1:-}" == "--if-failed" ]]; then
    cmd="/recall-lab dream --if-failed"
fi

echo "$(date -u +%FT%TZ) starting ${cmd} (model=${OMP_MEMORY_MODEL}, store=${LAB_STORE})"
exec "$(command -v omp)" -p --no-session --no-extensions --no-lsp \
    -e "${bridge}" \
    -e "${ext}" \
    "${cmd}"
