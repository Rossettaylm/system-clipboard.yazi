import json
import re
import subprocess
import tempfile
import uuid
from pathlib import Path

source = (Path(__file__).resolve().parent.parent / "main.lua").read_text()
script = re.search(r"local copy_files = \[\[(.*?)\]\]", source, re.S)[1]
board = f"org.yazi.system-clipboard.test.{uuid.uuid4()}"
script = script.replace(
    "$.NSPasteboard.generalPasteboard",
    f"$.NSPasteboard.pasteboardWithName({json.dumps(board)})",
)
read_script = f"""
ObjC.import("AppKit");
function run() {{
    const board = $.NSPasteboard.pasteboardWithName({json.dumps(board)});
    const files = board.readObjectsForClassesOptions($([$.NSURL]), $({{}}));
    const paths = [];
    for (let i = 0; files && i < files.count; i++) {{
        paths.push(ObjC.unwrap(files.objectAtIndex(i).path));
    }}
    return JSON.stringify(paths);
}}
"""


def execute(code, paths=()):
    return subprocess.run(
        ["/usr/bin/osascript", "-l", "JavaScript", "-e", code, "--", *map(str, paths)],
        capture_output=True,
        text=True,
        timeout=15,
    )


def assert_files(paths):
    result = execute(script, paths)
    assert result.returncode == 0, result.stderr
    result = execute(read_script)
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == list(map(str, paths)), result.stdout


try:
    with tempfile.TemporaryDirectory(prefix="system-clipboard-files-") as directory:
        root = Path(directory)
        html = root / "page.html"
        html.write_text("<!doctype html><title>Clipboard test</title>")
        special = root / "空 格'\"\n%#&.txt"
        special.write_text("clipboard test")
        folder = root / "folder"
        folder.mkdir()
        same_name = folder / html.name
        same_name.write_text("<title>Other file</title>")
        assert_files([html])
        print("PASS single HTML file persists after writer exits")
        assert_files([special])
        print("PASS Unicode, spaces, quotes, newline and URL characters")
        paths = [html, special, same_name, folder]
        for _ in range(5):
            assert_files(paths)
        print("PASS repeated batches, duplicate basenames and directory")
        result = execute(script, [html, root / "missing.html"])
        assert result.returncode != 0 and "File does not exist" in result.stderr
        assert json.loads(execute(read_script).stdout) == list(map(str, paths))
        print("PASS invalid file fails without replacing previous clipboard")
finally:
    execute(f'ObjC.import("AppKit"); $.NSPasteboard.pasteboardWithName({json.dumps(board)}).releaseGlobally;')
