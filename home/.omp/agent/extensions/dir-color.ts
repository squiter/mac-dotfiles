// Displays a colored dot in the OMP status line matching dir-color.fish and
// Herdr's space-auto-color mod. Uses the same Shades of Purple bucket palettes
// and POSIX cksum CRC-32 so the dot in OMP, Fish PS1, and Herdr match.

import * as os from "node:os";
import { readFileSync } from "node:fs";
import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";

const PKM_COLOR = "#B362FF";
const DECADE_PALETTE = [
  "#FAD000",
  "#FF9D00",
  "#FF628C",
  "#FF2C70",
  "#FF77FF",
  "#F1D000",
  "#FF7300",
  "#EC3A37",
] as const;
const CODE_PALETTE = [
  "#00C5C7",
  "#79E8FB",
  "#3AD900",
  "#A5FF90",
  "#43D426",
  "#9EFFFF",
] as const;
const OTHER_PALETTE = ["#6943FF", "#6871FF", "#7E46DF", "#A599E9"] as const;

// POSIX cksum CRC-32 (polynomial 0x04C11DB7, MSB-first, length bytes appended, inverted)
const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i += 1) {
    let c = (i << 24) >>> 0;
    for (let j = 0; j < 8; j += 1) {
      c = (c & 0x80000000) !== 0 ? (((c << 1) ^ 0x04c11db7) >>> 0) : ((c << 1) >>> 0);
    }
    table[i] = c;
  }
  return table;
})();

function posixCksum(input: string): number {
  const bytes = Buffer.from(input, "utf8");
  let crc = 0;
  for (let i = 0; i < bytes.length; i += 1) {
    crc = (((crc << 8) >>> 0) ^ CRC_TABLE[((crc >>> 24) ^ bytes[i]) & 0xff]) >>> 0;
  }
  let len = bytes.length;
  while (len > 0) {
    crc = (((crc << 8) >>> 0) ^ CRC_TABLE[((crc >>> 24) ^ (len & 0xff)) & 0xff]) >>> 0;
    len = Math.floor(len / 256);
  }
  return (~crc) >>> 0;
}

function hashPick(key: string, palette: readonly string[]): string {
  if (palette.length <= 1) return palette[0] ?? PKM_COLOR;
  return palette[posixCksum(key) % palette.length];
}

function canonicalProjectPath(dir: string, home: string): string {
  const wtRoot = `${home}/dev/worktrees/`;
  if (!dir.startsWith(wtRoot)) return dir;
  const parts = dir.slice(wtRoot.length).split("/").filter(Boolean);
  if (parts.length >= 2) {
    const [bucket, repo] = parts;
    if (bucket === "decade" || bucket === "code") {
      return `${home}/dev/${bucket}/${repo}`;
    }
    return `${home}/dev/worktrees/${bucket}/${repo}`;
  }
  return dir;
}

function isDecadeProfile(home: string): boolean {
  try {
    return readFileSync(`${home}/.config/mac-dotfiles/profile`, "utf8").trim() === "decade";
  } catch {
    return false;
  }
}

export function resolveDirColor(dir: string, home = os.homedir()): string {
  const normalized = canonicalProjectPath(dir.replace(/\/+$/, "") || "/", home);

  // 1. PKM vault -> signature Shades of Purple violet
  const pkm = `${home}/Documents/PKM`;
  if (normalized === pkm || normalized.startsWith(`${pkm}/`)) {
    return PKM_COLOR;
  }

  // 2. Decade work repos -> warm spectrum (Decade profile only)
  const decade = `${home}/dev/decade`;
  if ((normalized === decade || normalized.startsWith(`${decade}/`)) && isDecadeProfile(home)) {
    const rest = normalized.slice(decade.length).replace(/^\/+/, "");
    const seg = rest.split("/")[0] || "decade";
    return hashPick(seg, DECADE_PALETTE);
  }

  // 3. Personal code repos -> cool spectrum
  const code = `${home}/dev/code`;
  if (normalized === code || normalized.startsWith(`${code}/`)) {
    const rest = normalized.slice(code.length).replace(/^\/+/, "");
    const seg = rest.split("/")[0] || "code";
    return hashPick(seg, CODE_PALETTE);
  }

  // 4. Everywhere else -> indigo / lavender spectrum, keyed by up to 2 path segments
  if (normalized === home) {
    return OTHER_PALETTE[0];
  }
  const rel = normalized.startsWith(`${home}/`)
    ? normalized.slice(home.length + 1)
    : normalized.replace(/^\/+/, "");
  const segs = rel.split("/").filter(Boolean);
  const key = segs.length >= 2 ? `${segs[0]}/${segs[1]}` : (segs[0] ?? "~");
  return hashPick(key, OTHER_PALETTE);
}

function hexToDot(hex: string): string {
  const r = Number.parseInt(hex.slice(1, 3), 16);
  const g = Number.parseInt(hex.slice(3, 5), 16);
  const b = Number.parseInt(hex.slice(5, 7), 16);
  return `\x1b[38;2;${r};${g};${b}m●\x1b[0m`;
}

function applyStatus(ctx: ExtensionContext): void {
  if (!ctx.hasUI || ctx.agent.kind !== "main") return;
  const color = resolveDirColor(ctx.cwd || process.cwd());
  ctx.ui.setStatus("0-dir-color", hexToDot(color));
}

export default function dirColorExtension(pi: ExtensionAPI): void {
  pi.setLabel("Dir Color");
  pi.on("session_start", (_event, ctx) => applyStatus(ctx));
  pi.on("session_switch", (_event, ctx) => applyStatus(ctx));
  pi.on("agent_view_changed", (_event, ctx) => applyStatus(ctx));
}
