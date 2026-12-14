# User Guide

This guide explains how to use PyBRS to run Python or C code on Roku OS.

## What PyBRS does

PyBRS converts your Python or C source code into BrightScript (`.brs`) and bundles a runtime library. The result is a normal Roku channel that can be sideloaded to a Roku device.

## Prerequisites

- Python 3.8 or newer
- A Roku device (for running on real hardware)
- Roku Developer Mode enabled:
  1. On the Roku remote press: **Home** 3x, **Up** 2x, **Right**, **Left**, **Right**, **Left**, **Right**
  2. Enable the installer and set a development password
  3. Note your Roku IP address (Settings → Network)

## Convert Python to BrightScript

```bash
python3 -m py2brs.cli path/to/app.py -o build/app.brs
```

Options:
- `-o, --output` — output file or directory
- `--stdout` — print converted code to stdout

Convert a whole folder:
```bash
python3 -m py2brs.cli my_python_app/ -o build/
```

## Convert C to BrightScript

```bash
python3 -m c2brs.cli path/to/app.c -o build/app.brs
```

## Live mode (recommended)

Live mode watches your source, converts it, packages a channel, and deploys it to Roku automatically.

```bash
python3 tools/live_runner.py \
  --src examples/hello.py \
  --roku 192.168.1.50 \
  --password YOUR_PASSWORD \
  --watch
```

Arguments:
- `--src` — source file or directory (`.py` / `.c`)
- `--roku` — Roku IP/hostname
- `--password` — Roku dev password
- `--user` — Roku dev username (default: `rokudev`)
- `--watch` — watch for changes and redeploy
- `--interval` — watch polling interval (seconds, default 1.0)
- `--out` — output zip path (default: `build/app.zip`)
- `--no-deploy` — only build the zip

## Manual install

1. Build the zip:
   ```bash
   python3 tools/live_runner.py --src examples/hello.py --no-deploy --out build/app.zip
   ```
2. Open `http://<ROKU-IP>` in your browser.
3. Log in with `rokudev` and your dev password.
4. Upload `build/app.zip` and click **Install**.

## Writing Python apps

### Supported Python subset

- Variables and assignments
- Numbers, strings, booleans, `None`
- Lists and dicts
- `if / elif / else`
- `for x in range(...)` and `for x in list`
- `while`
- Functions and `return`
- `print()`, `len()`, `range()`, `str()`, `int()`, `float()`, `min()`, `max()`, `sum()`
- String/list methods: `append`, `split`, `join`, `strip`, `replace`, `lower`, `upper`, `startswith`, `endswith`
- f-strings (basic)
- `import` for supported modules (`math`, `json`, `time`, `random`, `os`, `sys`)
- Simple classes (basic)

### Entry point

Define a `main()` function:

```python
def main():
    print("Hello")
```

### Tkinter-like UI

```python
from tkinter import *

def main():
    root = Tk()
    root.title_set("Demo")
    Label(root, "Hello").pack()
    Button(root, "OK", None).pack()
    root.mainloop()
```

Controls on Roku remote:
- **Up/Down** — move focus
- **OK** — press button / edit entry / select list item
- **Back** — exit app

### Networking / Web

```python
def main():
    resp = py_fetch("https://example.com/api")
    if resp.ok:
        print(resp.text)
```

The `resp` object contains: `status`, `ok`, `text`, `body`, `json`, `url`.

### File I/O

Use the runtime helpers:
```python
def main():
    py_write_text("tmp:/data.txt", "hello")
    txt = py_read_text("tmp:/data.txt")
    print(txt)
```

## Writing C apps

### Supported C subset

- `int`, `float`, `double`, `char*`, `void`
- Functions (including `main`)
- `if / else if / else`
- `for` and `while`
- `return`
- `printf` (basic `%s`, `%d`, `%f`)
- Basic expressions and comparisons
- `#include` mapped to runtime modules

### Entry point

```c
int main() {
    printf("Hello\n");
    return 0;
}
```

### C Tk-equivalent UI

```c
#include "tk.h"

int main() {
    void* app = tkc_window("Title");
    tkc_label(app, "Text");
    tkc_button(app, "OK", NULL);
    tkc_run(app);
    return 0;
}
```

## Tips

- Keep the main logic in `main()`.
- Prefer simple loops and functions for best performance.
- Use `tmp:/` for writable files on Roku.
- For web apps, use HTTPS endpoints (Roku requires certs; the runtime configures the common bundle).
- Test conversion locally first: `python3 -m py2brs.cli examples/hello.py --stdout`.

## Troubleshooting

- **Deploy fails**: check Roku IP, dev mode, and password.
- **App crashes on Roku**: check the generated `.brs` in `build/` and Roku debug console (telnet to port 8085).
- **Unsupported Python feature**: simplify the code or add a runtime helper (see Developer Guide).
