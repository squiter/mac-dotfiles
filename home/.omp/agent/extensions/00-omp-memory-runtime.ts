import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { completeSimple } from "@oh-my-pi/pi-ai";
import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

function resolveBridgePath(): string | undefined {
  const home = homedir();
  const candidates = [
    process.env.OMP_MEMORY_EXT_DIR,
    join(home, "dev/decade/omp-extensions/harness-plugins/omp-memory"),
    join(home, "dev/code/omp-extensions/harness-plugins/omp-memory"),
  ].filter((dir): dir is string => Boolean(dir));

  for (const dir of candidates) {
    const bridge = join(dir, "lab/omp-bridge.ts");
    if (existsSync(bridge)) return bridge;
  }
  return undefined;
}

// Binds compiled omp's ModelRegistry and completeSimple to omp-memory's bridge
// so live observation and headless /recall-lab runs work without a global bun
// @oh-my-pi SDK install. No-op when omp-memory is not present on the machine.
export default async function ompMemoryRuntimeBridge(pi: ExtensionAPI): Promise<void> {
  const bridgePath = resolveBridgePath();
  if (!bridgePath) return;
  // Dynamic import required: omp-memory lives outside this repo and may not exist on every machine.
  const { bindRuntime } = await import(bridgePath);
  pi.on("session_start", async (_event: unknown, ctx: { modelRegistry: unknown }) => {
    bindRuntime(ctx.modelRegistry, completeSimple);
  });
}
