# omp-memory environment variables.
# Sets user identity and observer/dream model so turns are recorded under
# Brunno rather than the extension's default author name.
set -gx OMP_MEMORY_MODEL openrouter/z-ai/glm-5.3-flash
set -gx OMP_MEMORY_STORE $HOME/workspace/agent-memory
set -gx LAB_STORE $HOME/workspace/agent-memory
set -gx LAB_USER Brunno
set -gx LAB_HANDLES "squiter,Brunno dos Santos"
