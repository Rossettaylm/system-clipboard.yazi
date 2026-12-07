local plugin_path = (arg[0]:match("^(.*)/tests/") or ".") .. "/main.lua"

local function file(path)
	return { path = setmetatable({}, { __tostring = function() return path end }) }
end

local cases = {
	{ name = "hovered HTML", selected = {}, hovered = file("/tmp/page.html"), expected = { "/tmp/page.html" } },
	{
		name = "selected files take precedence",
		selected = { file("/tmp/a.html"), file("/tmp/空 格'\n.txt") },
		hovered = file("/tmp/ignored.txt"),
		expected = { "/tmp/a.html", "/tmp/空 格'\n.txt" },
	},
	{ name = "no selection", selected = {}, level = "warn" },
	{ name = "command failure", selected = { file("/tmp/a") }, failed = true, level = "error" },
	{ name = "spawn failure", selected = { file("/tmp/a") }, spawn_failed = true, level = "error" },
}

for _, case in ipairs(cases) do
	local notices, arguments, commands, cleared = {}, {}, 0, 0
	local completed = false
	cx = { active = { selected = case.selected, current = { hovered = case.hovered } } }
	ya = {
		sync = function(fn) return fn end,
		emit = function(name, opts)
			assert(name == "escape")
			if opts.select then
				assert(completed and not case.failed and not case.spawn_failed)
				cx.active.selected = {}
				cleared = cleared + 1
			else
				assert(opts.visual)
			end
		end,
		notify = function(notice) notices[#notices + 1] = notice end,
	}
	Command = function(name)
		assert(name == "osascript")
		commands = commands + 1
		return {
			arg = function(self, values)
				for _, value in ipairs(values) do arguments[#arguments + 1] = value end
				return self
			end,
			output = function()
				completed = true
				if case.spawn_failed then return nil, "spawn failed" end
				return { status = { success = not case.failed }, stderr = "native write failed" }
			end,
		}
	end
	local plugin = assert(loadfile(plugin_path))()
	plugin.entry()
	assert(#notices == 1, case.name .. ": expected exactly one notification")
	assert(notices[1].level == (case.level or "info"), case.name)
	if case.expected then
		assert(arguments[1] == "-l" and arguments[2] == "JavaScript" and arguments[5] == "--")
		assert(#arguments == 5 + #case.expected)
		for i, path in ipairs(case.expected) do assert(arguments[5 + i] == path, case.name) end
		assert(notices[1].content:find(tostring(#case.expected) .. " file(s)", 1, true))
	elseif case.level == "warn" then
		assert(commands == 0)
	elseif case.spawn_failed then
		assert(notices[1].content:find("spawn failed", 1, true))
	else
		assert(notices[1].content:find("native write failed", 1, true))
	end
	if case.expected then
		assert(cleared == 1 and #cx.active.selected == 0, case.name .. ": selection was not cleared")
		notices, arguments = {}, {}
		completed = false
		cx.active.current.hovered = file("/tmp/next.txt")
		plugin.entry()
		assert(#notices == 1 and notices[1].level == "info")
		assert(#arguments == 6 and arguments[6] == "/tmp/next.txt", "previous selection leaked into next copy")
		assert(cleared == 2)
	else
		assert(cleared == 0 and cx.active.selected == case.selected, "failure cleared selection")
	end
	print("PASS " .. case.name)
end
