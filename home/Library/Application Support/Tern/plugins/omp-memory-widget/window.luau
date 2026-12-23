--!strict
-- OMP Memory Widget for Tern
-- Shows pending /recall questions and store summary in a native Tern widget card.

local POLL_MS = 20000

type QuestionItem = {
	page: string,
	path: string,
	title: string,
}

type StoreStats = {
	questions: { QuestionItem },
	pages: number,
	answered: number,
	last_dream: string?,
}

local stats: StoreStats = {
	questions = {},
	pages = 0,
	answered = 0,
	last_dream = nil,
}
local last_sig = ""

local PY_SCRIPT = [[
import datetime, hashlib, json, os, re, sys

store = os.environ.get("OMP_MEMORY_STORE") or os.path.expanduser("~/workspace/agent-memory")
if not os.path.isdir(store):
    print(json.dumps({"questions": [], "pages": 0, "answered": 0, "last_dream": None}))
    sys.exit(0)

answered = set()
journal_root = os.path.join(store, "journal")
if os.path.isdir(journal_root):
    for epoch in os.listdir(journal_root):
        ans_file = os.path.join(journal_root, epoch, "answers.jsonl")
        if not os.path.isfile(ans_file):
            continue
        with open(ans_file, "r", encoding="utf-8", errors="ignore") as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    qid = json.loads(line).get("question_id")
                    if qid:
                        answered.add(qid)
                except Exception:
                    pass

questions = []
pages = 0
for root, dirs, files in os.walk(store):
    rel_root = os.path.relpath(root, store)
    if rel_root.startswith("journal") or rel_root.startswith("dreams") or rel_root.startswith("skills"):
        dirs[:] = []
        continue
    for fn in files:
        if not fn.endswith(".md"):
            continue
        pages += 1
        if fn != "questions.md":
            continue
        full = os.path.join(root, fn)
        page = os.path.relpath(full, store).replace(os.sep, "/")
        with open(full, "r", encoding="utf-8", errors="ignore") as f:
            text = f.read()
        for m in re.finditer(r"^##\s+(.+)$", text, re.MULTILINE):
            title = m.group(1).strip()
            qid = hashlib.sha256(f"{page}|{title}".encode("utf-8")).hexdigest()[:12]
            if qid not in answered:
                questions.append({"page": page, "path": full, "title": title})

last_dream = None
dreams_dir = os.path.join(store, "dreams")
if os.path.isdir(dreams_dir):
    newest = 0.0
    for fn in os.listdir(dreams_dir):
        full = os.path.join(dreams_dir, fn)
        if os.path.isfile(full):
            mt = os.path.getmtime(full)
            if mt > newest:
                newest = mt
    if newest > 0:
        dt = datetime.datetime.fromtimestamp(newest)
        today = datetime.date.today()
        if dt.date() == today:
            last_dream = "today " + dt.strftime("%H:%M")
        elif dt.date() == today - datetime.timedelta(days=1):
            last_dream = "yesterday " + dt.strftime("%H:%M")
        else:
            last_dream = dt.strftime("%b %d %H:%M")

print(json.dumps({
    "questions": questions,
    "pages": pages,
    "answered": len(answered),
    "last_dream": last_dream,
}))
]]

local function format_page_label(page: string): string
	local proj = string.match(page, "^projects/([^/]+)/questions%.md$")
	if proj then
		return proj
	end
	if page == "user/questions.md" then
		return "user"
	end
	return page
end

local function truncate(text: string, max_len: number): string
	if #text <= max_len then
		return text
	end
	return string.sub(text, 1, max_len - 1) .. "…"
end

local function file_url(path: string): string
	local encoded = string.gsub(path, " ", "%%20")
	return "file://" .. encoded
end

local function run_recall_in_focused(cx: any)
	local ok, res = pcall(function()
		return cx.agents:try_ask("@focused", "/recall questions")
	end)
	if ok and type(res) == "table" then
		if res.status == "accepted" or res.status == "queued" then
			cx:toast("success", "OMP Memory", "Sent /recall questions")
			return
		elseif res.status == "busy" then
			cx:toast("info", "Focused omp is busy", "Wait for the turn to finish or click New omp")
			return
		end
	end
	cx:toast("info", "No focused omp pane", "Focus an omp pane or click New omp")
end

local function run_recall_in_new_agent(cx: any)
	local focused = cx.session:focused()
	local cwd = (focused and focused.cwd and focused.cwd ~= "") and focused.cwd or nil
	local ok, err = pcall(function()
		cx.agents:start({
			prompt = "/recall questions",
			cwd = cwd,
			how = "split",
		})
	end)
	if not ok then
		cx:toast("error", "Could not start omp", tostring(err))
	end
end

local function refresh_questions(reschedule: boolean)
	tern.process.run({ "python3", "-c", PY_SCRIPT }, { timeout_ms = 5000 }, function(result)
		if result and result.status == 0 and result.stdout and result.stdout ~= "" then
			local ok, decoded = pcall(function()
				return tern.json.decode(result.stdout)
			end)
			if ok and type(decoded) == "table" then
				local items: { QuestionItem } = {}
				if type(decoded.questions) == "table" then
					for _, q in decoded.questions do
						if type(q) == "table" and type(q.page) == "string" and type(q.title) == "string" then
							table.insert(items, {
								page = q.page,
								path = if type(q.path) == "string" then q.path else "",
								title = q.title,
							})
						end
					end
				end
				stats = {
					questions = items,
					pages = if type(decoded.pages) == "number" then decoded.pages else 0,
					answered = if type(decoded.answered) == "number" then decoded.answered else 0,
					last_dream = if type(decoded.last_dream) == "string" then decoded.last_dream else nil,
				}
				local sig = string.format("%d:%d:%d:%s", #items, stats.pages, stats.answered, stats.last_dream or "")
				if sig ~= last_sig then
					last_sig = sig
					tern.chrome.refresh()
				end
			end
		end
		if reschedule then
			tern.timer(POLL_MS, function()
				refresh_questions(true)
			end)
		end
	end)
end

local function build_card(): { any }
	local rows: { any } = {}
	local n = #stats.questions

	table.insert(rows, {
		heading = true,
		text = "Pending Questions",
		label = string.format("%d open", n),
	})

	local limit = math.min(n, 8)
	for i = 1, limit do
		local q = stats.questions[i]
		local row: { [string]: any } = {
			id = "q-" .. tostring(i),
			label = format_page_label(q.page),
			text = truncate(q.title, 56),
		}
		if q.path ~= "" then
			row.href = file_url(q.path)
		end
		table.insert(rows, row)
	end
	if n > limit then
		table.insert(rows, {
			label = "",
			text = string.format("+%d more", n - limit),
			tone = "muted",
		})
	end

	table.insert(rows, {
		heading = true,
		text = "Recall",
	})
	table.insert(rows, {
		id = "recall-focused",
		label = "Current pane",
		text = "/recall questions",
		actions = {
			{ id = "run_focused", label = "Run" },
		},
	})
	table.insert(rows, {
		id = "recall-new",
		label = "New split",
		text = "omp",
		actions = {
			{ id = "run_new", label = "Open" },
		},
	})

	table.insert(rows, {
		heading = true,
		text = "Memory Store",
	})
	table.insert(rows, {
		id = "store-dream",
		label = "Last dream",
		text = stats.last_dream or "none",
		tone = if stats.last_dream then nil else "muted",
		actions = {
			{ id = "refresh", label = "Refresh" },
		},
	})
	table.insert(rows, {
		label = "Answered",
		text = tostring(stats.answered),
	})
	table.insert(rows, {
		label = "Pages",
		text = tostring(stats.pages),
	})

	return rows
end

tern.on("widget_action", function(ev, cx)
	if ev.widget ~= "questions" then
		return false
	end
	if ev.act == "run_focused" then
		run_recall_in_focused(cx)
		return true
	elseif ev.act == "run_new" then
		run_recall_in_new_agent(cx)
		return true
	elseif ev.act == "refresh" then
		last_sig = ""
		refresh_questions(false)
		return true
	end
	return false
end)

tern.command({
	id = "recall-questions",
	title = "OMP Memory: Run /recall questions",
	description = "Send /recall questions to the focused omp pane",
	icon = "brain",
	group = "OMP Memory",
	run = function(cx)
		run_recall_in_focused(cx)
	end,
})

tern.chrome.widget("questions", {
	name = "OMP Memory",
	description = "Pending /recall questions from omp-memory",
	icon = "brain",
	styles = { "text" },
	render = function(_pane)
		local n = #stats.questions
		if n == 0 then
			return nil
		end
		return {
			text = tostring(n),
			tone = "accent",
			card = build_card(),
		}
	end,
})

refresh_questions(true)
