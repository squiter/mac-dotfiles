---
name: strategic-debug
description: Structured, evidence-first debugging for unfamiliar, intermittent, production, or multi-cause bugs. Treats debugging as a constraint satisfaction problem (CSP): interactive intake, control-vs-variable signal isolation, hypotheses-by-facts matrix, progressive signal discovery, repro signal-parity checks, and adversarial falsification. Use when explicitly invoked or when debugging non-trivial bugs (latency regressions, memory leaks, hangs, distributed failures, or unfamiliar codebases). Skip for trivial syntax/typo fixes.
---

# Strategic Debug (Constraint Satisfaction Loop)

Core premise: **code is an unreliable narrator** — it tells you what *can* happen, not what *did* happen. Treat debugging as a **Constraint Satisfaction Problem (CSP)** with two tiers:

- **Bottom Factual Tier (immutable constraints):** raw evidence from tools/runtime (logs, metrics, configs, feature flags, versions/diffs, stack traces, profiles, packet captures, DNS, process/kernel state, user reports). You may observe or request more; never alter, invent, or wave away a fact.
- **Top Derivative Tier (hypotheses & repros):** inferences, narratives, and synthetic reproductions. A hypothesis is valid **only** if it satisfies *every* fact in the factual tier.

**Fat on facts, thin on hypotheses.**

---

## Phase 0: Smart Intake (Before Reading Source Code)

First, gather whatever is already available locally without bothering the user (git status/diff, recent commits, failing command output, config/flag values already in context).

Then use `ask` with a short, adaptive form covering **only** what you cannot infer:

1. **Bug profile:** regression vs new code; deterministic vs intermittent; environment (local / staging / prod).
2. **Cheapest valid control:** a known-good case *or* a louder known-bad "sad path" (failing in a different, well-understood way) to diff against the broken *variable*.
3. **Observability & access:** which layers you can query directly (logs, telemetry, DB, k8s/SSH, local repro, diagnostics dump) so the user isn't a copy-paste proxy.
4. **Known invariants:** hard constraints the user already knows (flags off, untouched components, last known good version).

**Hard Gate — No Code-First Brainstorming:** Do **not** read application source code to formulate root-cause theories until Phase 1 has recorded concrete facts and a Control vs. Variable diff. (Reading config/flag-gating files strictly to establish factual constraints is allowed.)

Maintain a living ledger in `local://debug-ledger.md` for non-trivial investigations so facts, controls, and eliminated hypotheses survive context compaction.

---

## Phase 1: Isolate High-Fidelity Signals (Control vs. Variable)

1. Collect raw data from the cheapest available layer (Layer 1) for both **variable** (broken) and **control** (working or differently-failing).
   - **Parallel fan-out:** Whenever variable and control live in independent sources — or multiple read-only sources exist at the same layer (e.g., logs, metrics, config/flag state, git range, separate hosts/pods, or two user diagnostic dumps) — **spawn parallel subagents in one batch** (`scout` for repo/log/file inspection; `task` when shell/CLI tools like `kubectl`, `ssh`, or telemetry CLIs are needed) to gather raw facts concurrently rather than serially. Give each subagent one discrete source/side and require raw, cited facts only (no root-cause speculation).
2. Diff them:
   - Present in **variable**, absent in **control** → **high-fidelity signal**.
   - Present in **both** → **noise**. Keep it in the factual tier (it still *eliminates* hypotheses built on it), never use it to steer.
3. **Control sanity check:** Verify the control is not broken in the same way as the variable, and verify data provenance (same host/env, right time window, right version).

---

## Phase 2: Hypotheses × Facts Matrix & Steering

Write out an explicit **Hypotheses × Facts** matrix (in chat and `local://debug-ledger.md`):

| Hypothesis | Fact 1 (Signal) | Fact 2 (Signal) | Fact 3 (Constraint) |
|---|---|---|---|
| H1: ... | ✓ | ✗ | ✓ |
| H2: ... | ✓ | ✓ | ✓ |

### Read Columns First (Signal Strength)
- **Strong signal:** satisfied by ~1 hypothesis. Pursue that hypothesis in Phase 3.
- **Weak signal:** satisfied by many hypotheses (e.g., P99 latency, 500 rate, generic timeout — SLOs/SLIs are symptoms, not steering signals). Do not commit to a theory based on weak signals alone.

### Read Rows Next (When No Hypothesis Fits All Facts)
If **no row is all ✓**, apply these **5 tactics in order** before inventing unrelated theories:

1. **Reverify fact gathering:** wrong host, time window, tool version, or stale dump?
2. **Split coarse-grained hypotheses:** break bundled changes (e.g., "the deploy broke it") into independent mechanisms (e.g., "cache enabled by default" vs "feature flag opt-in").
3. **Merge overly fine-grained hypotheses:** if per-host/per-symptom theories miss a shared failure, merge into a shared entity (AZ, network, upstream, shared cache).
4. **Combine complementary hypotheses (multi-cause / metastable):** keep two+ causes that each explain different facts without contradicting any. Every cause must be **strictly necessary** (removing it leaves at least one fact unexplained).
5. **Formulate a new hypothesis** strictly constrained by existing facts.

### Progressive Signal Discovery (Descend One Layer)
If all signals are weak, or all hypotheses still fall short after the 5 tactics, **do not keep brainstorming**. Return to Phase 1 and collect data **one layer down** (using parallel subagents again whenever variable and control can be probed independently at the new layer):

- **Backend / k8s service:** L1 logs, metrics, config, git diff → L2 DNS, HTTP/gRPC/DB queries, packet traces → L3 CPU/heap/goroutine/lock profiles → L4 pod cgroups, network, syscalls.
- **Web / Frontend:** L1 console, UI state, build/flags → L2 network requests, headers, payloads, timing → L3 framework state, render flamegraph, memory snapshots → L4 browser storage, service worker, TLS/CORS.
- **macOS / CLI / System:** L1 stderr, exit codes, env/config → L2 filesystem/network/process traces (`lsof`, `tcpdump`) → L3 stack samples, heap profiles, spindump → L4 kernel/IPC/Mach ports (`lsmp`).

Stop descending as soon as a **strong signal** emerges. The goal is the *strongest* signal, not the *deepest*.

---

## Phase 3: Validate Candidate & Adversarial Falsification

Once a candidate hypothesis (and, if applicable, a narrow code read guided by the strong signal) fits every row:

1. **Validate against every fact — including noise.** Cite the exact raw fact (log line, metric, frame, config line) for every claim. Any single contradiction kills the hypothesis.
2. **Repro Signal-Parity Gate:** Treat any reproduction as a *hypothesis*. Before claiming "reproduced," verify the repro emits the **same strongest high-fidelity signal** observed in the factual tier — not merely the same top-level symptom (e.g., a timeout or OOM). If signals diverge, discard the repro as a different bug.
3. **Adversarial Falsification (Tiered):**
   - **Quick local bugs:** run a strict self-audit checking citations, control purity, and contradictions.
   - **Production, distributed, intermittent, multi-cause, unfamiliar-code bugs, or synthetic repros:** spawn a fresh-context subagent (`reviewer` or `scout`) given **only** the factual tier + candidate hypothesis/repro (not your reasoning trail). Its sole mandate is **elimination**:
     - Find any uncited claim or contradicting fact.
     - Challenge control purity and signal strength.
     - For multi-cause hypotheses, ablate each cause to prove necessity.
     - Challenge repro signal parity.

If the candidate is falsified, return to Phase 2 with the new constraint.

---

## Phase 4: Fix Decision, Defer/Save Option, Preventive Signal & Optional Obsidian Export

1. **Fix decision point (via `ask`):** Present the validated root cause (with citations), any viable fix options and their tradeoffs (e.g., disable a cache vs make a component re-entrant; rollback vs patch), **and always include an option to defer the fix and save findings for later validation** — especially when confidence is partial, impact is high, or the user wants to double-check before touching code.
   - **If the user chooses to save findings for later:** do not edit application code. Write a concise, self-contained handoff report (to a user-chosen path, `local://debug-findings-<slug>.md`, or Obsidian if approved below) containing:
     - Factual Tier (cited raw signals + control vs. variable diff)
     - Hypotheses × Facts matrix (including eliminated theories so work isn't repeated)
     - Current best candidate(s), open uncertainties, and exact checks/commands needed to finish validating
     - Candidate fix options and tradeoffs
2. **If applying a fix:** verify it against the **strongest signal** (not just a passing unit test).
3. **Preventive Layer-1 signal:** End with one concise recommendation for what telemetry, assertion, or pre-deploy check would surface this bug at Layer 1 next time.
4. **Optional Obsidian export (ask first):** For gnarly or high-learning investigations (or when saving deferred findings), **ask the user** before creating or updating any Obsidian note. If approved:
   - Keep notes succinct and follow the user's vault conventions (e.g., `obsidian` CLI, `ai_generated` + `reviewed_at: null` frontmatter, separating general tech explainers from company/project case studies, and extracting high-signal flashcards if warranted).
