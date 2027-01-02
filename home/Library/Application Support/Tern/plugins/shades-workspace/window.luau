--!strict
-- Shades Workspace plugin for Tern:
-- 1. Automatic directory colors for tabs (matching dir-color.fish, dir-color.ts, and Herdr's space-auto-color)
-- 2. Fuzzy project/directory session picker (`C-x C-f`)

local PKM_COLOR = "purple"
local DECADE_PALETTE = { "yellow", "orange", "pink", "red" }
local CODE_PALETTE = { "teal", "green" }
local OTHER_PALETTE = { "blue", "purple" }

-- Exact Shades of Purple hex palettes (same order & POSIX cksum as dir-color.fish / dir-color.ts)
local PKM_HEX = "#B362FF"
local DECADE_HEX = {
	"#FAD000",
	"#FF9D00",
	"#FF628C",
	"#FF2C70",
	"#FF77FF",
	"#F1D000",
	"#FF7300",
	"#EC3A37",
}
local CODE_HEX = {
	"#00C5C7",
	"#79E8FB",
	"#3AD900",
	"#A5FF90",
	"#43D426",
	"#9EFFFF",
}
local OTHER_HEX = { "#6943FF", "#6871FF", "#7E46DF", "#A599E9" }

-- POSIX cksum CRC-32 (polynomial 0x04C11DB7, MSB-first, length bytes appended, inverted)
local CRC_TABLE: { [number]: number } = {}
for i = 0, 255 do
	local c = bit32.lshift(i, 24)
	for _ = 1, 8 do
		if bit32.band(c, 0x80000000) ~= 0 then
			c = bit32.bxor(bit32.lshift(c, 1), 0x04C11DB7)
		else
			c = bit32.lshift(c, 1)
		end
	end
	CRC_TABLE[i] = c
end

local function posix_cksum(input: string): number
	local crc = 0
	local len = #input
	for i = 1, len do
		local b = string.byte(input, i)
		local idx = bit32.band(bit32.bxor(bit32.rshift(crc, 24), b), 0xff)
		crc = bit32.bxor(bit32.lshift(crc, 8), CRC_TABLE[idx])
	end
	local n = len
	while n > 0 do
		local b = bit32.band(n, 0xff)
		local idx = bit32.band(bit32.bxor(bit32.rshift(crc, 24), b), 0xff)
		crc = bit32.bxor(bit32.lshift(crc, 8), CRC_TABLE[idx])
		n = bit32.rshift(n, 8)
	end
	return bit32.bnot(crc)
end

local function hash_pick<T>(key: string, palette: { T }): T
	local idx = (posix_cksum(key) % #palette) + 1
	return palette[idx]
end

local function trim_trailing_slash(p: string): string
	local trimmed = string.gsub(p, "/+$", "")
	if trimmed == "" then
		return "/"
	end
	return trimmed
end

local function normalize_path(p: string, home: string): string
	if p == "~" then
		return home
	elseif string.sub(p, 1, 2) == "~/" then
		p = home .. string.sub(p, 2)
	end
	return trim_trailing_slash(p)
end

local function display_path(p: string, home: string): string
	if p == home then
		return "~"
	elseif string.sub(p, 1, #home + 1) == home .. "/" then
		return "~" .. string.sub(p, #home + 1)
	end
	return p
end

local function basename(p: string): string
	if p == "/" then
		return "/"
	end
	return string.match(p, "([^/]+)$") or p
end

local function canonical_project_path(dir: string, home: string): string
	local norm = trim_trailing_slash(dir)
	local wt_prefix = home .. "/dev/worktrees/"
	if string.sub(norm, 1, #wt_prefix) == wt_prefix then
		local rest = string.sub(norm, #wt_prefix + 1)
		local bucket, repo = string.match(rest, "^([^/]+)/([^/]+)")
		if (bucket == "decade" or bucket == "code") and repo then
			return home .. "/dev/" .. bucket .. "/" .. repo
		end
	end
	return norm
end

local is_decade_profile = false
local last_profile_check = 0.0

local function refresh_profile_cache(force: boolean?)
	local now = os.clock()
	if not force and now - last_profile_check < 10 then
		return
	end
	last_profile_check = now
	local home_dir = tern.getenv("HOME") or ""
	tern.process.run(
		{ "cat", home_dir .. "/.config/mac-dotfiles/profile" },
		{ timeout_ms = 2000 },
		function(r, _cx)
			if r and r.status == 0 then
				is_decade_profile = string.gsub(r.stdout or "", "%s+", "") == "decade"
			else
				is_decade_profile = false
			end
		end
	)
end

local function resolve_dir_info(dir: string, home: string): (string, string, string, string)
	local norm = canonical_project_path(dir, home)

	-- 1. PKM vault -> violet
	local pkm = home .. "/Documents/PKM"
	if norm == pkm or string.sub(norm, 1, #pkm + 1) == pkm .. "/" then
		return "pkm", "PKM", PKM_COLOR, PKM_HEX
	end

	-- 2. Decade repos -> warm spectrum (Decade profile only)
	local decade = home .. "/dev/decade"
	if is_decade_profile and (norm == decade or string.sub(norm, 1, #decade + 1) == decade .. "/") then
		local rest = string.gsub(string.sub(norm, #decade + 1), "^/+", "")
		local seg = string.match(rest, "^([^/]+)") or "decade"
		return "decade", seg, hash_pick(seg, DECADE_PALETTE), hash_pick(seg, DECADE_HEX)
	end

	-- 3. Personal code repos -> cool spectrum
	local code = home .. "/dev/code"
	if norm == code or string.sub(norm, 1, #code + 1) == code .. "/" then
		local rest = string.gsub(string.sub(norm, #code + 1), "^/+", "")
		local seg = string.match(rest, "^([^/]+)") or "code"
		return "code", seg, hash_pick(seg, CODE_PALETTE), hash_pick(seg, CODE_HEX)
	end

	-- 4. Everywhere else -> indigo / lavender
	if norm == home then
		return "other", "~", OTHER_PALETTE[1], OTHER_HEX[1]
	end
	local rel = norm
	if string.sub(norm, 1, #home + 1) == home .. "/" then
		rel = string.sub(norm, #home + 2)
	else
		rel = string.gsub(norm, "^/+", "")
	end
	local s1, s2 = string.match(rel, "^([^/]+)/([^/]+)")
	local key = if s1 and s2 then (s1 .. "/" .. s2) else (string.match(rel, "^([^/]+)") or "~")
	return "other", key, hash_pick(key, OTHER_PALETTE), hash_pick(key, OTHER_HEX)
end

local HOME = tern.getenv("HOME") or ""

-- Cache last applied tab color so we never churn layout calls
local last_tab_color: { [number]: string } = {}
local last_active_hex = ""

local function update_active_accent(hex: string)
	if hex == last_active_hex or hex == "" then
		return
	end
	last_active_hex = hex
	tern.css(
		"dir-color",
		string.format(
			"#widgetbar .wg[data-widget='shades-workspace/dir-color'] .wg-ico { color: %s; }\n"
				.. "#widgetbar .wg[data-widget='shades-workspace/dir-color'] .wg-v { color: %s; }\n",
			hex,
			hex
		)
	)
end

local function sync_tab_color_for_pane(pane_id: number, path: string, cx: any)
	if path == "" then
		return
	end
	local tab_id = cx.session:tab_of(pane_id)
	if not tab_id then
		return
	end
	local _, _, tab_color, hex = resolve_dir_info(path, HOME)
	if last_tab_color[tab_id] ~= tab_color then
		local ok = pcall(function()
			cx.layout:color_tab(tab_id, tab_color)
		end)
		if ok then
			last_tab_color[tab_id] = tab_color
		end
	end
	if cx.session:focused() == pane_id then
		update_active_accent(hex)
	end
end

local function sync_all_tabs(cx: any)
	for _, tab in cx.session:tabs() do
		if tab.cwd and tab.cwd ~= "" then
			local _, _, tab_color = resolve_dir_info(tab.cwd, HOME)
			if last_tab_color[tab.id] ~= tab_color then
				local ok = pcall(function()
					cx.layout:color_tab(tab.id, tab_color)
				end)
				if ok then
					last_tab_color[tab.id] = tab_color
				end
			end
		end
	end
	local focused = cx.session:focused()
	if focused then
		local p = cx.session:pane(focused)
		if p and p.cwd and p.cwd ~= "" then
			local _, _, _, hex = resolve_dir_info(p.cwd, HOME)
			update_active_accent(hex)
		end
	end
end

tern.on("window_start", function(cx)
	refresh_profile_cache(true)
	sync_all_tabs(cx)
end)

tern.on("cwd", function(ev, cx)
	sync_tab_color_for_pane(ev.pane, ev.path, cx)
end)

tern.on("focus", function(ev, cx)
	refresh_profile_cache(false)
	local p = cx.session:pane(ev.pane)
	if p and p.cwd and p.cwd ~= "" then
		sync_tab_color_for_pane(ev.pane, p.cwd, cx)
	end
end)

tern.on("tab_closed", function(ev, _cx)
	last_tab_color[ev.tab] = nil
end)

-- Widget showing the exact Shades of Purple hex color + bucket for the focused directory
tern.chrome.widget("dir-color", {
	name = "Directory Color",
	description = "Active directory bucket and Shades of Purple indicator",
	icon = "folder",
	styles = { "text" },
	render = function(pane)
		if not pane or not pane.cwd or pane.cwd == "" then
			return nil
		end
		local bucket, key, _, hex = resolve_dir_info(pane.cwd, HOME)
		return {
			text = "● " .. key,
			title = string.format("%s (%s) · %s", key, bucket, hex),
			command = "plugin.shades-workspace.project-picker",
		}
	end,
})

-- Helper: collect open sessions with their primary directory
local function list_open_sessions(cx: any): { { id: number, name: string, dir: string, current: boolean } }
	local dir_by_session: { [number]: string } = {}
	for _, tab in cx.session:tabs() do
		if tab.cwd and tab.cwd ~= "" and tab.session and not dir_by_session[tab.session] then
			dir_by_session[tab.session] = normalize_path(tab.cwd, HOME)
		end
	end
	local sessions: { { id: number, name: string, dir: string, current: boolean } } = {}
	for _, s in cx.sessions:list() do
		local dir = dir_by_session[s.id]
		if dir then
			table.insert(sessions, {
				id = s.id,
				name = s.name,
				dir = dir,
				current = not not s.current,
			})
		end
	end
	return sessions
end

local function create_project_session(cx: any, dir: string)
	local name = basename(dir)
	local created = cx.sessions:create({ name = name, cwd = dir })
	if created and created.id then
		cx.sessions:switch(created.id)
	end
end

local function collect_project_dirs(): { string }
	local dirs: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(d: string)
		local norm = normalize_path(d, HOME)
		if not seen[norm] and tern.fs.exists(norm) then
			seen[norm] = true
			table.insert(dirs, norm)
		end
	end

	add(HOME .. "/Documents/PKM")

	local roots = { HOME .. "/dev/code" }
	refresh_profile_cache(false)
	if is_decade_profile then
		table.insert(roots, 1, HOME .. "/dev/decade")
	end

	for _, root in roots do
		if tern.fs.exists(root) then
			local ok, entries = pcall(tern.fs.list, root)
			if ok and entries then
				for _, entry in entries do
					if string.sub(entry, 1, 1) ~= "." then
						local full = root .. "/" .. entry
						local is_dir = pcall(tern.fs.list, full)
						if is_dir then
							add(full)
						end
					end
				end
			end
		end
	end

	return dirs
end

local function open_project_picker(cx: any, force_new: boolean)
	local open_sessions = list_open_sessions(cx)
	local open_count_by_dir: { [string]: number } = {}
	for _, info in open_sessions do
		open_count_by_dir[info.dir] = (open_count_by_dir[info.dir] or 0) + 1
	end

	local items: { any } = {}

	-- 1. Known project directories (always listed so you can open another session in the same project)
	for _, dir in collect_project_dirs() do
		local bucket, _, _, _ = resolve_dir_info(dir, HOME)
		local group_name = if bucket == "pkm"
			then "Vault"
			elseif bucket == "decade" then "Decade"
			else "Code"
		local count = open_count_by_dir[dir] or 0
		local detail = display_path(dir, HOME)
		if count > 0 then
			detail = string.format("%s · %d open", detail, count)
		end
		table.insert(items, {
			label = basename(dir),
			detail = detail,
			group = group_name,
			icon = "folder",
			dir = dir,
		})
	end

	-- 2. Open sessions (switch directly to an existing session)
	if not force_new then
		for _, info in open_sessions do
			local bucket, _, _, _ = resolve_dir_info(info.dir, HOME)
			local label = info.name
			local base = basename(info.dir)
			if string.lower(label) ~= string.lower(base) then
				label = label .. " (" .. base .. ")"
			end
			table.insert(items, {
				label = label,
				detail = display_path(info.dir, HOME) .. " · " .. bucket,
				group = "Open Sessions",
				icon = "terminal",
				current = info.current,
				dir = info.dir,
				session_id = info.id,
			})
		end
	end

	-- 3. Arbitrary directory entry
	table.insert(items, {
		label = "Open custom directory…",
		detail = "Type any path (e.g. ~/Downloads or /tmp)",
		group = "Other",
		icon = "search",
		custom = true,
	})

	cx:pick({
		placeholder = if force_new then "New Session in Project…" else "Open Project Session…",
		icon = "folder",
		action = if force_new then "new session" else "open session",
		items = items,
	}):next(function(choice, _err, cx2)
		if not choice or not cx2 then
			return
		end
		if choice.custom then
			cx2:prompt({
				placeholder = "~/path/to/folder",
				icon = "folder",
				action = "open directory",
			}):next(function(raw, _err2, cx3)
				if not raw or raw == "" or not cx3 then
					return
				end
				local target = normalize_path(raw, HOME)
				if not tern.fs.exists(target) then
					cx3:toast("error", "Directory not found", display_path(target, HOME))
					return
				end
				create_project_session(cx3, target)
			end)
			return
		end
		if not force_new and choice.session_id then
			cx2.sessions:switch(choice.session_id)
			return
		end
		create_project_session(cx2, choice.dir)
	end)
end

tern.command({
	id = "project-picker",
	title = "Open Project Session",
	description = "Create a new session in a project directory or switch to an existing one (C-x C-f)",
	icon = "folder",
	group = "Workspaces",
	run = function(cx)
		open_project_picker(cx, false)
	end,
})

tern.command({
	id = "project-picker-new",
	title = "New Project Session (Always New)",
	description = "Always create a brand-new session in the selected project directory",
	icon = "folder",
	group = "Workspaces",
	run = function(cx)
		open_project_picker(cx, true)
	end,
})

-- Copy URL (browser page, GitHub block PR/issue, or current branch PR)
local last_github_url: string? = nil
local github_url_by_number: { [string]: string } = {}
local github_url_by_pane: { [number]: string } = {}

local function parse_github_item_key(url: string): string?
	local kind, num = string.match(url, "^https?://github%.com/[^/]+/[^/]+/(pull)/(%d+)")
	if kind and num then
		return "#" .. num
	end
	kind, num = string.match(url, "^https?://github%.com/[^/]+/[^/]+/(issues)/(%d+)")
	if kind and num then
		return "#" .. num
	end
	kind, num = string.match(url, "^https?://github%.com/[^/]+/[^/]+/(actions/runs)/(%d+)")
	if kind and num then
		return "run:" .. num
	end
	return nil
end

local function normalize_github_remote(remote: string): string?
	local trimmed = string.gsub(remote, "%s+$", "")
	local owner, repo = string.match(trimmed, "^git@github%.com:([^/]+)/([^/]+)$")
	if not owner then
		owner, repo = string.match(trimmed, "^ssh://git@github%.com/([^/]+)/([^/]+)$")
	end
	if not owner then
		owner, repo = string.match(trimmed, "^https?://github%.com/([^/]+)/([^/]+)$")
	end
	if not owner or not repo then
		return nil
	end
	repo = string.gsub(repo, "%.git$", "")
	return "https://github.com/" .. owner .. "/" .. repo
end

local function copy_and_toast(cx: any, url: string, label: string?)
	cx:copy(url)
	cx:toast("success", label or "Copied URL", url)
end

tern.route.link(function(link, _cx)
	if link.url and string.match(link.url, "^https?://github%.com/") then
		local clean = string.gsub(link.url, "#.*$", "")
		last_github_url = clean
		local key = parse_github_item_key(clean)
		if key then
			github_url_by_number[key] = clean
		end
	end
	return nil
end)

tern.on("pane_created", function(ev, cx)
	local p = cx.session:pane(ev.pane)
	if p and p.kind == "github" and last_github_url then
		github_url_by_pane[ev.pane] = last_github_url
	end
end)

tern.on("pane_closed", function(ev, _cx)
	github_url_by_pane[ev.pane] = nil
end)

local function resolve_github_block_url(pane: any, cx: any)
	local title = pane.title or ""
	local num = string.match(title, "^#(%d+)")

	local cached = github_url_by_pane[pane.pane]
	if cached then
		if not num or parse_github_item_key(cached) == ("#" .. num) then
			copy_and_toast(cx, cached, "Copied GitHub URL")
			return
		end
	end

	if num then
		local by_num = github_url_by_number["#" .. num]
		if by_num then
			copy_and_toast(cx, by_num, "Copied GitHub URL")
			return
		end
	end

	local cwd = pane.cwd
	if not cwd or cwd == "" then
		cx:toast("warning", "Cannot determine GitHub URL", "No URL cached or repository directory available")
		return
	end

	if num then
		local ok = pcall(function()
			tern.process.run(
				{ "gh", "pr", "view", num, "--json", "url", "-q", ".url" },
				{ cwd = cwd, timeout_ms = 5000 },
				function(r, cx2)
					if not cx2 then
						return
					end
					local out = string.gsub(r.stdout or "", "%s+$", "")
					if r.status == 0 and string.match(out, "^https?://") then
						copy_and_toast(cx2, out, "Copied PR URL")
						return
					end
					-- Fallback to issue URL or remote base URL
					tern.process.run(
						{ "git", "remote", "get-url", "origin" },
						{ cwd = cwd, timeout_ms = 3000 },
						function(r2, cx3)
							if not cx3 then
								return
							end
							local base = if r2.status == 0 then normalize_github_remote(r2.stdout or "") else nil
							if base then
								copy_and_toast(cx3, base .. "/pull/" .. num, "Copied PR URL (from origin)")
							else
								cx3:toast("warning", "Could not resolve GitHub URL", "Use the block menu → Copy link")
							end
						end
					)
				end
			)
		end)
		if not ok then
			cx:toast("error", "Failed to run gh", "Is GitHub CLI installed?")
		end
		return
	end

	pcall(function()
		tern.process.run(
			{ "git", "remote", "get-url", "origin" },
			{ cwd = cwd, timeout_ms = 3000 },
			function(r, cx2)
				if not cx2 then
					return
				end
				local base = if r.status == 0 then normalize_github_remote(r.stdout or "") else nil
				if base then
					copy_and_toast(cx2, base, "Copied repository URL")
				else
					cx2:toast("warning", "No URL found for GitHub block")
				end
			end
		)
	end)
end

local function copy_branch_pr_url(cwd: string, cx: any)
	local ok = pcall(function()
		tern.process.run(
			{ "gh", "pr", "view", "--json", "url", "-q", ".url" },
			{ cwd = cwd, timeout_ms = 5000 },
			function(r, cx2)
				if not cx2 then
					return
				end
				local out = string.gsub(r.stdout or "", "%s+$", "")
				if r.status == 0 and string.match(out, "^https?://") then
					copy_and_toast(cx2, out, "Copied PR URL")
				else
					local err = string.gsub(r.stderr or "", "%s+$", "")
					cx2:toast("info", "No PR found for current branch", if err ~= "" then err else display_path(cwd, HOME))
				end
			end
		)
	end)
	if not ok then
		cx:toast("error", "Failed to run gh", "Is GitHub CLI installed?")
	end
end

tern.command({
	id = "copy-url",
	title = "Copy URL (Browser or PR)",
	description = "Copy the current browser page URL, GitHub block URL, or current branch PR URL",
	icon = "link",
	group = "Workspaces",
	run = function(cx)
		local id = cx.session:focused()
		if not id then
			return
		end
		local pane = cx.session:pane(id)
		if not pane then
			return
		end

		if pane.kind == "browser" then
			local url = pane.url
			if not url or url == "" then
				local r = cx.session:read(id)
				if type(r) == "table" and r.url and r.url ~= "" then
					url = r.url
				end
			end
			if url and url ~= "" then
				copy_and_toast(cx, url, "Copied URL")
			else
				cx:toast("info", "No URL loaded in browser block")
			end
			return
		end

		if pane.kind == "github" then
			resolve_github_block_url(pane, cx)
			return
		end

		if pane.cwd and pane.cwd ~= "" then
			copy_branch_pr_url(pane.cwd, cx)
		else
			cx:toast("info", "No URL or repository in focused pane")
		end
	end,
})
