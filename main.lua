local selected_or_hovered = ya.sync(function()
	local tab, paths = cx.active, {}
	for _, file in pairs(tab.selected) do
		paths[#paths + 1] = tostring(file.path)
	end
	if #paths == 0 and tab.current.hovered then
		paths[1] = tostring(tab.current.hovered.path)
	end
	return paths
end)

local copy_files = [[
ObjC.import("AppKit");

function run(paths) {
    const files = paths.map(function (path) {
        if (!$.NSFileManager.defaultManager.fileExistsAtPath($(path))) {
            throw new Error("File does not exist: " + path);
        }
        return $.NSURL.fileURLWithPath($(path));
    });
    const pasteboard = $.NSPasteboard.generalPasteboard;
    pasteboard.clearContents;
    if (!pasteboard.writeObjects($(files))) {
        throw new Error("Could not write files to the system clipboard");
    }
    // Reading back preserves all items after this short-lived process exits.
    const copied = pasteboard.readObjectsForClassesOptions($([$.NSURL]),
        $({ NSPasteboardURLReadingFileURLsOnlyKey: true }));
    if (!copied || Number(copied.count) !== files.length) {
        throw new Error("The system clipboard did not retain all files");
    }
    for (let i = 0; i < files.length; i++) {
        if (!copied.objectAtIndex(i).isEqual(files[i])) {
            throw new Error("The system clipboard contents do not match the selected files");
        }
    }
}
]]

return {
	entry = function()
		ya.emit("escape", { visual = true })
		local paths = selected_or_hovered()
		if #paths == 0 then
			return ya.notify({
				title = "System Clipboard",
				content = "No file selected",
				level = "warn",
				timeout = 5,
			})
		end

		local output, err = Command("osascript")
			:arg({ "-l", "JavaScript", "-e", copy_files, "--" })
			:arg(paths)
			:output()
		if not output or not output.status.success then
			return ya.notify({
				title = "System Clipboard",
				content = string.format("Could not copy selected files: %s", output and output.stderr or err),
				level = "error",
				timeout = 5,
			})
		end

		ya.emit("escape", { select = true })
		ya.notify({
			title = "System Clipboard",
			content = string.format("Successfully copied %d file(s) to system clipboard", #paths),
			level = "info",
			timeout = 5,
		})
	end,
}
