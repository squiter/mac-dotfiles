// Automatically colors Herdr spaces by their active directory using the exact
// same Shades of Purple buckets + POSIX cksum CRC-32 as dir-color.fish
// and dir-color.ts (OMP).

import { View, div } from "gpui-kit";
import { spaces, panes, home, shared, setShared, checking, exec } from "herdr";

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
];
const CODE_PALETTE = [
  "#00C5C7",
  "#79E8FB",
  "#3AD900",
  "#A5FF90",
  "#43D426",
  "#9EFFFF",
];
const OTHER_PALETTE = ["#6943FF", "#6871FF", "#7E46DF", "#A599E9"];

// POSIX cksum CRC-32 (polynomial 0x04C11DB7, MSB-first, length bytes appended, inverted)
const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = (i << 24) >>> 0;
    for (let j = 0; j < 8; j++) {
      c = (c & 0x80000000) !== 0 ? (((c << 1) ^ 0x04c11db7) >>> 0) : ((c << 1) >>> 0);
    }
    table[i] = c;
  }
  return table;
})();

function utf8Bytes(str) {
  if (typeof TextEncoder !== "undefined") return new TextEncoder().encode(str);
  const out = [];
  for (let i = 0; i < str.length; i++) {
    let code = str.charCodeAt(i);
    if (code < 0x80) out.push(code);
    else if (code < 0x800) out.push(0xc0 | (code >> 6), 0x80 | (code & 0x3f));
    else if (code >= 0xd800 && code <= 0xdbff && i + 1 < str.length) {
      const next = str.charCodeAt(++i);
      const cp = 0x10000 + ((code - 0xd800) << 10) + (next - 0xdc00);
      out.push(
        0xf0 | (cp >> 18),
        0x80 | ((cp >> 12) & 0x3f),
        0x80 | ((cp >> 6) & 0x3f),
        0x80 | (cp & 0x3f),
      );
    } else {
      out.push(0xe0 | (code >> 12), 0x80 | ((code >> 6) & 0x3f), 0x80 | (code & 0x3f));
    }
  }
  return out;
}

function posixCksum(input) {
  const bytes = utf8Bytes(input);
  let crc = 0;
  for (let i = 0; i < bytes.length; i++) {
    crc = (((crc << 8) >>> 0) ^ CRC_TABLE[((crc >>> 24) ^ bytes[i]) & 0xff]) >>> 0;
  }
  let len = bytes.length;
  while (len > 0) {
    crc = (((crc << 8) >>> 0) ^ CRC_TABLE[((crc >>> 24) ^ (len & 0xff)) & 0xff]) >>> 0;
    len = Math.floor(len / 256);
  }
  return (~crc) >>> 0;
}

function hashPick(key, palette) {
  if (palette.length <= 1) return palette[0] ?? PKM_COLOR;
  return palette[posixCksum(key) % palette.length];
}

function canonicalProjectPath(dir, userHome) {
  const wtRoot = `${userHome}/dev/worktrees/`;
  if (!dir.startsWith(wtRoot)) return dir;
  const parts = dir.slice(wtRoot.length).split("/").filter(Boolean);
  if (parts.length >= 2) {
    const [bucket, repo] = parts;
    if (bucket === "decade" || bucket === "code") {
      return `${userHome}/dev/${bucket}/${repo}`;
    }
    return `${userHome}/dev/worktrees/${bucket}/${repo}`;
  }
  return dir;
}

let isDecadeProfile = false;
let lastProfileCheck = 0;

function refreshProfileCache(userHome) {
  const now = Date.now();
  if (now - lastProfileCheck < 10000) return;
  lastProfileCheck = now;
  exec("/bin/cat", [`${userHome}/.config/mac-dotfiles/profile`])
    .then((res) => {
      isDecadeProfile = Boolean(res && res.code === 0 && String(res.stdout || "").trim() === "decade");
    })
    .catch(() => {
      isDecadeProfile = false;
    });
}

function resolveDirColor(dir, userHome) {
  const normalized = canonicalProjectPath((dir || "").replace(/\/+$/, "") || "/", userHome);

  // 1. PKM vault -> signature Shades of Purple violet
  const pkm = `${userHome}/Documents/PKM`;
  if (normalized === pkm || normalized.startsWith(`${pkm}/`)) {
    return PKM_COLOR;
  }

  // 2. Decade work repos -> warm spectrum (Decade profile only)
  const decade = `${userHome}/dev/decade`;
  if (
    isDecadeProfile &&
    (normalized === decade || normalized.startsWith(`${decade}/`))
  ) {
    const rest = normalized.slice(decade.length).replace(/^\/+/, "");
    const seg = rest.split("/")[0] || "decade";
    return hashPick(seg, DECADE_PALETTE);
  }

  // 3. Personal code repos -> cool spectrum
  const code = `${userHome}/dev/code`;
  if (normalized === code || normalized.startsWith(`${code}/`)) {
    const rest = normalized.slice(code.length).replace(/^\/+/, "");
    const seg = rest.split("/")[0] || "code";
    return hashPick(seg, CODE_PALETTE);
  }

  // 4. Everywhere else -> indigo / lavender spectrum, keyed by up to 2 path segments
  if (normalized === userHome) {
    return OTHER_PALETTE[0];
  }
  const rel = normalized.startsWith(`${userHome}/`)
    ? normalized.slice(userHome.length + 1)
    : normalized.replace(/^\/+/, "");
  const segs = rel.split("/").filter(Boolean);
  const key = segs.length >= 2 ? `${segs[0]}/${segs[1]}` : (segs[0] ?? "~");
  return hashPick(key, OTHER_PALETTE);
}

function resolveSpaceCwd(space, allPanes) {
  const tabIds = new Set((space.tabs ?? []).map((t) => t.id));
  const spacePanes = allPanes.filter((p) => tabIds.has(p.tab) && p.cwd);
  // Prefer the focused pane's cwd in this space, else the first pane's cwd, else space.folder
  const focusedPane = spacePanes.find((p) => p.focused);
  return focusedPane?.cwd || spacePanes[0]?.cwd || space.folder || null;
}

export default class SpaceAutoColor extends View {
  sync() {
    if (checking()) return;
    const sp = spaces();
    if (!sp.length) return;
    const ps = panes();
    const userHome = home();
    refreshProfileCache(userHome);
    const current = { ...(shared("space.colors") ?? {}) };
    let changed = false;

    for (const s of sp) {
      const cwd = resolveSpaceCwd(s, ps);
      if (!cwd) continue;
      const color = resolveDirColor(cwd, userHome);
      if (current[s.id] !== color) {
        current[s.id] = color;
        changed = true;
      }
    }

    if (changed) {
      setShared("space.colors", current);
    }
  }

  render() {
    this.sync();
    return div().size(0);
  }
}
