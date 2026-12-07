# system-clipboard.yazi

## Demo

https://github.com/user-attachments/assets/74d59f49-266a-497e-b67e-d77e64209026

## Config

> [!NOTE]
> This fork requires macOS and Yazi 26.8.15 or later.
> It uses the built-in `osascript` command and native file clipboard; `cb` is not required.
> Files are read back after writing to preserve all items when the process exits.

## Configuration

Install this fork:

```sh
ya pkg add Rossettaylm/system-clipboard
```

Add the following keymap:

```toml
[mgr]
prepend_keymap = [
  { on = "<C-y>", run = "plugin system-clipboard", desc = "Copy files to system clipboard" },
]
```

The plugin copies selected files, or the hovered file when nothing is selected. It does not change Yazi's internal yank buffer.

## Tests

```sh
lua tests/test.lua
python3 -I tests/test_native.py
```

Native tests use a separate pasteboard and do not change the system clipboard.
