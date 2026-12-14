# PyBRS — Python/C to BrightScript Live Converter & Runtime for Roku OS

PyBRS is a simple, GPLv3-licensed toolchain that lets you write app logic in **Python** or **C** and run it on **Roku OS** by converting it to **BrightScript** and bundling a small runtime library.

It is designed to be:
- **Simple** — small codebase, readable generated output.
- **Live** — watch source files and auto-deploy to a Roku device.
- **Practical** — includes runtime helpers for Python stdlib, a Tkinter-like UI, networking, and web-style app patterns.

> **Important (honest scope):** Roku OS does not run CPython or native C binaries. PyBRS works as a **transpiler + runtime**: it converts a supported Python/C subset into BrightScript and runs it with the included runtime modules. This makes it portable and easy to debug on Roku.

## What you get

- `py2brs` — Python → BrightScript converter (AST-based).
- `c2brs` — C → BrightScript converter (simple subset).
- `roku_runtime/` — BrightScript runtime:
  - `runtime.brs` — core builtins (`print`, `len`, `range`, strings, lists, dicts, etc.)
  - `py_stdlib.brs` — Python stdlib-style modules (`math`, `json`, `time`, `random`, `os`, `sys`, file helpers)
  - `ui_tk.brs` — **Tkinter-like UI** for Roku (`Tk`, `Label`, `Button`, `Entry`, `Listbox`, `Canvas`, ...)
  - `ui_tkc.brs` — **C Tk-equivalent** API (`tkc_window`, `tkc_label`, `tkc_button`, ...)
  - `net.brs` — HTTP/network helpers (`http_request`, GET/POST/PUT/DELETE)
  - `web.brs` — web-app helpers (routing, state, JSON, API rendering)
- `tools/live_runner.py` — live watch + build + sideload to Roku.
- Examples and documentation.

## Quick start (User)

### 1. Requirements
- Python 3.8+
- A Roku device in **Developer Mode** (for live deploy)
- Your computer and Roku on the same network

### 2. Convert a Python file
```bash
python3 -m py2brs.cli examples/hello.py -o build/hello.brs
```

### 3. Convert a C file
```bash
python3 -m c2brs.cli examples/hello.c -o build/hello.brs
```

### 4. Live run on Roku (watch + auto deploy)
```bash
python3 tools/live_runner.py --src examples/hello.py --roku 192.168.1.50 --password YOUR_ROKU_DEV_PASSWORD --watch
```

This will:
- convert your source to BrightScript,
- package a Roku channel (runtime + generated code),
- sideload it to the Roku dev installer,
- rebuild/redeploy when the source changes.

### 5. Build a zip without deploying
```bash
python3 tools/live_runner.py --src examples/hello.py --no-deploy --out build/app.zip
```

## Python example

```python
def main():
    name = "Roku"
    print("Hello from Python on " + name + "!")
    for i in range(3):
        print("Count: " + str(i))
```

## Tkinter-style UI example (Python)

```python
from tkinter import *

def on_hello():
    print("Hello button pressed!")

def main():
    root = Tk()
    root.title_set("PyBRS Tkinter Demo")
    Label(root, "Hello from Python/Tkinter on Roku!").pack()
    Button(root, "Say Hello", on_hello).pack()
    root.mainloop()
```

## C example

```c
#include <stdio.h>

int main() {
    int i;
    for (i = 0; i < 5; i++) {
        printf("i=%d\n", i);
    }
    return 0;
}
```

## C Tk-equivalent example

```c
#include "tk.h"

int main() {
    void* app = tkc_window("PyBRS C-Tk Demo");
    tkc_label(app, "Hello from C on Roku!");
    tkc_button(app, "OK", NULL);
    tkc_run(app);
    return 0;
}
```

## Web / network example (Python)

```python
def main():
    resp = py_fetch("https://api.example.com/data")
    if resp.ok:
        print(resp.text)
```

## Project layout

```
py2brs/           Python -> BrightScript converter
c2brs/            C -> BrightScript converter
roku_runtime/     BrightScript runtime libraries
tools/            Live runner / deployment tool
examples/         Example apps
docs/             User and developer documentation
```

## Documentation

- [User Guide](docs/USER_GUIDE.md)
- [Developer Guide](docs/DEVELOPER_GUIDE.md)
- [Architecture](docs/ARCHITECTURE.md)

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).

This project is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.
