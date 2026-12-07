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
	local notices, arguments, commands = {}, {}, 0
	cx = { active = { selected = case.selected, current = { hovered = case.hovered } } }
	ya = {
		sync = function(fn) return fn end,
		emit = function(name, opts) assert(name == "escape" and opts.visual) end,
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
				if case.spawn_failed then return nil, "spawn failed" end
				return { status = { success = not case.failed }, stderr = "native write failed" }
			end,
		}
	end
	assert(loadfile(plugin_path))().entry()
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
	print("PASS " .. case.name)
end
