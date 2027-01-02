// Fuzzy project/directory picker for Herdr (`C-x C-f`).
// - Enter:       focus an existing space in that directory, or create a new one
// - Alt+Enter:   always create a new space in that directory
// - Arbitrary paths (e.g. ~/Downloads or /tmp/foo) work directly when typed

import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex, InputState, Input } from "gpui-base";
import {
  spaces,
  home,
  exec,
  run,
  theme,
  settings,
  props,
  closeOverlay,
  shared,
} from "herdr";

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

const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = (i << 24) >>> 0;
    for (let j = 0; j < 8; j++) {
      c = c & 0x80000000 ? (((c << 1) >>> 0) ^ 0x04c11db7) >>> 0 : (c << 1) >>> 0;
    }
    table[i] = c;
  }
  return table;
})();

function posixCksum(input) {
  let crc = 0;
  let len = 0;
  for (let i = 0; i < input.length; i++) {
    let cp = input.charCodeAt(i);
    if (cp >= 0xd800 && cp <= 0xdbff && i + 1 < input.length) {
      const next = input.charCodeAt(i + 1);
      if (next >= 0xdc00 && next <= 0xdfff) {
        cp = 0x10000 + ((cp - 0xd800) << 10) + (next - 0xdc00);
        i++;
      }
    }
    const bytes =
      cp < 0x80
        ? [cp]
        : cp < 0x800
          ? [0xc0 | (cp >> 6), 0x80 | (cp & 0x3f)]
          : cp < 0x10000
            ? [0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f)]
            : [
                0xf0 | (cp >> 18),
                0x80 | ((cp >> 12) & 0x3f),
                0x80 | ((cp >> 6) & 0x3f),
                0x80 | (cp & 0x3f),
              ];
    for (const b of bytes) {
      crc = (((crc << 8) >>> 0) ^ CRC_TABLE[((crc >>> 24) ^ b) & 0xff]) >>> 0;
      len++;
    }
  }
  let n = len;
  while (n > 0) {
    crc = (((crc << 8) >>> 0) ^ CRC_TABLE[((crc >>> 24) ^ (n & 0xff)) & 0xff]) >>> 0;
    n = Math.floor(n / 256);
  }
  return (~crc) >>> 0;
}

function hashPick(key, palette) {
  return palette[posixCksum(key) % palette.length];
}

function canonicalProjectPath(dir, userHome) {
  const wtPrefix = `${userHome}/dev/worktrees/`;
  if (dir.startsWith(wtPrefix)) {
    const parts = dir.slice(wtPrefix.length).split("/").filter(Boolean);
    if (parts.length >= 2) {
      const [bucket, repo] = parts;
      if (bucket === "decade" || bucket === "code") {
        return `${userHome}/dev/${bucket}/${repo}`;
      }
    }
  }
  return dir;
}

function resolveDirColor(dir, userHome) {
  const canonical = canonicalProjectPath(dir, userHome);
  if (canonical === `${userHome}/Documents/PKM` || canonical.startsWith(`${userHome}/Documents/PKM/`)) {
    return PKM_COLOR;
  }
  if (canonical.startsWith(`${userHome}/dev/decade/`)) {
    const repo = canonical.slice(`${userHome}/dev/decade/`.length).split("/")[0];
    return hashPick(`decade:${repo}`, DECADE_PALETTE);
  }
  if (canonical.startsWith(`${userHome}/dev/code/`)) {
    const repo = canonical.slice(`${userHome}/dev/code/`.length).split("/")[0];
    return hashPick(`code:${repo}`, CODE_PALETTE);
  }
  return hashPick(`other:${canonical}`, OTHER_PALETTE);
}

function normalizePath(p, userHome) {
  if (!p) return "";
  let out = p.trim();
  if (out === "~") out = userHome;
  else if (out.startsWith("~/")) out = `${userHome}/${out.slice(2)}`;
  if (out.length > 1) out = out.replace(/\/+$/, "");
  return out;
}

function displayPath(p, userHome) {
  if (p === userHome) return "~";
  if (p.startsWith(`${userHome}/`)) return `~/${p.slice(userHome.length + 1)}`;
  return p;
}

function baseName(p) {
  const parts = p.split("/").filter(Boolean);
  return parts[parts.length - 1] ?? p;
}

// Fuzzy subsequence match with simple bonus for consecutive/boundary hits.
function fuzzyScore(needle, haystack) {
  if (!needle) return 1;
  const n = needle.toLowerCase();
  const h = haystack.toLowerCase();
  const idx = h.indexOf(n);
  if (idx >= 0) return 1000 - idx;
  let score = 0;
  let j = 0;
  let prev = -2;
  for (let i = 0; i < h.length && j < n.length; i++) {
    if (h[i] === n[j]) {
      score += i === prev + 1 ? 15 : 5;
      if (i === 0 || h[i - 1] === "/" || h[i - 1] === "-" || h[i - 1] === "_") score += 10;
      prev = i;
      j++;
    }
  }
  return j === n.length ? score : -1;
}

export default class ProjectPicker extends View {
  init(_props, cx) {
    this.userHome = home();
    this.filter = "";
    this.at = 0;
    this.scroll = 0;
    this.listHeight = 360;
    this.error = null;
    this.diskDirs = [];
    this.loading = true;
    this.handle = cx.focus_handle();

    this.input = InputState.new({
      placeholder: "Open project or type a path (~ / ...)…",
    });
    this.input.on("change", (_e, cx) => {
      this.filter = this.input.value();
      this.error = null;
      this.at = 0;
      this.scroll = 0;
      cx.notify();
    });
    this.input.on("submit", (_e, cx) => {
      const list = this.rows();
      this.go(list[this.at], false, cx);
    });
    this.input.focus();
    cx.timer.after(600, () => this.input.focus());

    cx.spawn(async (cx) => {
      const dirs = await this.scanProjectDirs();
      this.diskDirs = dirs;
      this.loading = false;
      cx.notify();
    });
  }

  async scanProjectDirs() {
    const h = this.userHome;
    const decadeRoot = `( [ "$(cat "$HOME/.config/mac-dotfiles/profile" 2>/dev/null)" = decade ] && [ -d "${h}/dev/decade" ] && find "${h}/dev/decade" -mindepth 1 -maxdepth 1 -type d ! -name '.*' 2>/dev/null | sort )`;
    const script = [
      `[ -d "$HOME/Documents/PKM" ] && printf '%s\\n' "$HOME/Documents/PKM"`,
      decadeRoot,
      `[ -d "${h}/dev/code" ] && find "${h}/dev/code" -mindepth 1 -maxdepth 1 -type d ! -name '.*' 2>/dev/null | sort`,
    ].join("; ");
    try {
      const res = await exec("/bin/sh", ["-c", script]);
      if (res.code === 0 && res.stdout) {
        return res.stdout
          .split("\n")
          .map((l) => normalizePath(l, h))
          .filter(Boolean);
      }
    } catch {}
    return [];
  }

  close() {
    closeOverlay(props().overlay);
  }

  openSpacesByDir() {
    const map = new Map();
    for (const s of spaces()) {
      const dir = normalizePath(s.folder, this.userHome);
      if (!dir) continue;
      if (!map.has(dir)) map.set(dir, s);
    }
    return map;
  }

  rows() {
    const h = this.userHome;
    const openMap = this.openSpacesByDir();
    const seen = new Set();
    const items = [];

    const add = (dir, space) => {
      if (!dir || seen.has(dir)) return;
      seen.add(dir);
      const disp = displayPath(dir, h);
      const label = space ? `${disp} ${space.name}` : disp;
      items.push({
        kind: "dir",
        dir,
        display: disp,
        name: baseName(dir),
        space: space ?? null,
        searchText: label,
      });
    };

    // 1. Open spaces first
    for (const s of spaces()) {
      const dir = normalizePath(s.folder, h);
      if (dir) add(dir, s);
    }

    // 2. Known project directories
    for (const dir of this.diskDirs) {
      add(dir, openMap.get(dir) ?? null);
    }

    const q = this.filter.trim();
    let filtered = items;
    if (q) {
      filtered = items
        .map((item) => ({ item, score: fuzzyScore(q, item.searchText) }))
        .filter((x) => x.score >= 0)
        .sort((a, b) => b.score - a.score)
        .map((x) => x.item);
    }

    // 3. Allow arbitrary path entry when query looks like a path or has no exact match
    if (q) {
      const custom = normalizePath(q, h);
      if (custom && !seen.has(custom) && (q.startsWith("~") || q.startsWith("/") || filtered.length === 0)) {
        filtered.push({
          kind: "custom",
          dir: custom,
          display: displayPath(custom, h),
          name: baseName(custom),
          space: openMap.get(custom) ?? null,
          searchText: custom,
        });
      }
    }

    return filtered;
  }

  go(row, forceNew, cx) {
    if (!row) return;
    const target = row.dir;

    if (row.kind === "custom") {
      cx.spawn(async (cx) => {
        const res = await exec("/bin/test", ["-d", target]);
        if (res.code !== 0) {
          this.error = `Directory not found: ${displayPath(target, this.userHome)}`;
          cx.notify();
          return;
        }
        this.activate(target, row.space, forceNew);
      });
      return;
    }

    this.activate(target, row.space, forceNew);
  }

  activate(dir, existingSpace, forceNew) {
    this.close();
    if (!forceNew && existingSpace) {
      run("space.select", { id: existingSpace.id });
    } else {
      run("space.new", { folder: dir, name: baseName(dir) });
    }
  }

  render() {
    const t = theme();
    const rows = this.rows();
    const spaceColors = shared("space.colors") ?? {};

    if (rows.length > 0) {
      this.at = Math.max(0, Math.min(this.at, rows.length - 1));
    } else {
      this.at = 0;
    }
    const sel = rows[this.at] ?? null;

    const ROW_H = 34;
    const total = rows.length * ROW_H;
    const height = Math.min(360, this.listHeight ?? 360);
    const fixed = total > height;
    const maxScroll = Math.max(0, total - height);
    this.scroll = Math.max(0, Math.min(this.scroll, maxScroll));

    if (sel) {
      const top = this.at * ROW_H;
      if (top < this.scroll) this.scroll = top;
      if (top + ROW_H > this.scroll + height) this.scroll = top + ROW_H - height;
    }

    const place = (el, i) =>
      fixed
        ? el
            .absolute()
            .left(0)
            .right(0)
            .top(i * ROW_H - this.scroll)
            .bottom(height - ((i + 1) * ROW_H - this.scroll))
        : el;

    const visible = (i) =>
      !fixed || ((i + 1) * ROW_H > this.scroll && i * ROW_H < this.scroll + height);

    const renderRow = (r, i) => {
      const on = i === this.at;
      const color =
        (r.space && spaceColors[r.space.id]) || resolveDirColor(r.dir, this.userHome);

      return h_flex()
        .id(`pp-${i}`)
        .mx(4)
        .px(10)
        .h(ROW_H)
        .rounded(7)
        .gap(10)
        .items_center()
        .cursor_pointer()
        .when(on, (el) => el.bg(t.hover))
        .hover((s) => s.bg(t.hover))
        .on_click((e, cx) => this.go(r, Boolean(e?.modifiers?.alt), cx))
        .child(
          div()
            .size(8)
            .rounded(4)
            .flex_none()
            .bg(color)
            .when(!r.space, (el) => el.opacity(0.45)),
        )
        .child(
          div()
            .flex_1()
            .truncate()
            .text_color(t.foreground)
            .when(Boolean(r.space), (el) => el.font_semibold())
            .child(r.kind === "custom" ? `Open path: ${r.display}` : r.display),
        )
        .when(Boolean(r.space), (el) =>
          el.child(
            div()
              .px(6)
              .py(1)
              .rounded(4)
              .bg(t.surface)
              .text_size(11)
              .text_color(t.dim)
              .child(r.space.name),
          ),
        );
    };

    return v_flex()
      .id("project-picker")
      .track_focus(this.handle)
      .w_full()
      .min_h(0)
      .p(18)
      .gap(10)
      .bg(t.popover)
      .text_size(13)
      .on_key_down((e, cx) => {
        const k = e.key;
        if (k === "escape" || (k === "g" && e.modifiers.control)) {
          this.close();
          cx.stop_propagation();
          return;
        }
        if (k === "down" || (k === "n" && e.modifiers.control)) {
          if (rows.length > 0) this.at = (this.at + 1) % rows.length;
        } else if (k === "up" || (k === "p" && e.modifiers.control)) {
          if (rows.length > 0) this.at = (this.at + rows.length - 1) % rows.length;
        } else if (k === "enter" && e.modifiers.alt) {
          this.go(sel, true, cx);
          cx.stop_propagation();
          return;
        } else {
          return;
        }
        cx.stop_propagation();
        cx.notify();
      })
      .child(
        h_flex()
          .items_center()
          .child(
            div()
              .flex_1()
              .text_size(15)
              .font_semibold()
              .text_color(t.foreground)
              .child("Open Project"),
          )
          .child(
            div()
              .id("pp-esc")
              .px(6)
              .py(2)
              .rounded(5)
              .text_size(11)
              .text_color(t.dim)
              .cursor_pointer()
              .hover((s) => s.bg(t.hover).text_color(t.foreground))
              .on_click(() => this.close())
              .child("Esc"),
          ),
      )
      .child(
        h_flex()
          .h(36)
          .flex_none()
          .px(10)
          .gap(8)
          .items_center()
          .rounded(9)
          .border_1()
          .border_color(t.accent)
          .bg(t.background)
          .child(svg("mods/workspace-chrome/search.svg").size(15).text_color(t.dim))
          .child(
            Input.new(this.input)
              .flex_1()
              .h_full()
              .text_size(12.8)
              .text_color(t.foreground),
          ),
      )
      .when(Boolean(this.error), (el) =>
        el.child(div().px(4).text_size(11.5).text_color(t.blocked).child(this.error)),
      )
      .child(
        v_flex()
          .id("pp-list")
          .on_size_change((size, cx) => {
            this.listHeight = size.height / settings().zoom;
            cx.notify();
          })
          .h(Math.min(360, Math.max(ROW_H, total)))
          .min_h(0)
          .when(fixed, (el) =>
            el.overflow_hidden().on_scroll_wheel((e, cx) => {
              this.scroll = Math.max(0, Math.min(this.scroll - e.delta.y, maxScroll));
              while (this.at < rows.length - 1 && this.at * ROW_H < this.scroll) this.at++;
              while (this.at > 0 && (this.at + 1) * ROW_H > this.scroll + height) this.at--;
              cx.notify();
            }),
          )
          .children(
            rows.length > 0
              ? rows.map((r, i) => (visible(i) ? place(renderRow(r, i), i) : null)).filter(Boolean)
              : [
                  div()
                    .px(10)
                    .py(8)
                    .text_size(12)
                    .text_color(t.dim)
                    .child(this.loading ? "Scanning project folders…" : "No matching folders"),
                ],
          ),
      )
      .child(
        h_flex()
          .px(4)
          .pt(2)
          .text_size(11)
          .text_color(t.dim)
          .child("Enter: focus/open  ·  Alt+Enter: new space  ·  C-n/C-p: move  ·  C-g/Esc: close"),
      );
  }
}
