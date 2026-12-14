# Architecture

## Goal

Run Python/C application logic on Roku OS with a simple, live workflow.

## Why a transpiler

Roku OS runs BrightScript/SceneGraph apps. It does not run CPython or native C binaries. PyBRS therefore uses a transpiler + runtime approach:

```
Python/C source  ->  converter  ->  BrightScript (.brs)  ->  Roku channel
                                         +
                                  roku_runtime/*.brs
```

This keeps execution native to Roku (BrightScript VM) and avoids embedding a heavy interpreter.

## Components

### 1. Converters

- **py2brs**: uses Python `ast` to translate a supported subset into BrightScript.
- **c2brs**: uses pattern-based parsing to translate a C subset into BrightScript.

Both emit code that calls runtime helpers (`py_*`, `c_*`, `tk_*`).

### 2. Runtime

The runtime is a set of BrightScript modules packaged into the channel:

- **Core**: type helpers, operators, collections, print, module registry.
- **Stdlib**: math/json/time/random/os/sys/file shims.
- **Net/Web**: `roUrlTransfer` HTTP client, small web-app helpers.
- **UI**: Tkinter-like widget system (roScreen) and C Tk-equivalent wrapper.

### 3. Live Runner

The live runner turns the converter into a "live" workflow:

1. Watch source files for changes.
2. Convert to BrightScript.
3. Package a channel zip (manifest + runtime + generated code).
4. Sideload to Roku via the Developer Web Installer (`/plugin_install`).

This gives a fast edit → convert → run loop on real Roku hardware.

## Data flow (live mode)

```
edit hello.py
   |
   v
live_runner detects change
   |
   v
py2brs converts -> hello.brs
   |
   v
zip: manifest + source/runtime + source/hello.brs
   |
   v
HTTP POST to Roku /plugin_install
   |
   v
Roku launches channel (Main -> __py_main__)
```

## Runtime API (selected)

### Core
- `py_runtime_init()`
- `py_print(x)`, `py_len(x)`, `py_range(...)`
- `py_str(x)`, `py_int(x)`, `py_float(x)`, `py_bool(x)`
- `py_add(a,b)`, `py_in(item, container)`, `py_get(obj, key)`

### Stdlib modules (via `py_import`)
- `py_math`: `sqrt`, `sin`, `cos`, `floor`, `ceil`, `pi`, ...
- `py_json`: `loads`, `dumps`
- `py_time`: `time`, `sleep`
- `py_random`: `random`, `randint`, `choice`
- `py_os` / `py_sys`: basic environment info

### Network
- `http_request(method, url, body, headers)` → response AA
- `py_fetch(url, options)`
- `py_import("py_http")` → `.get/.post/.put/.delete`

### UI (Tkinter-like)
- `tk_Tk(title)` / `Tk()`
- `tk_Label`, `tk_Button`, `tk_Entry`, `tk_Listbox`, `tk_Canvas`, `tk_Frame`
- `widget.pack()`, `widget.place()`
- `root.mainloop()`

### C Tk-equivalent
- `tkc_window(title)`, `tkc_label(parent, text)`, `tkc_button(parent, text, cmd)`, `tkc_run(root)`

## Limitations / honest notes

- Not a full Python VM or C compiler; supported subset is documented.
- Some Python features (complex comprehensions, generators, async, full stdlib) are not implemented.
- Roku UI is remote-driven (not mouse/touch like desktop Tk).
- For real inbound web servers, use an external server; Roku channels are primarily clients.

## Extending

Add a feature by implementing it in the runtime, then mapping it in the converter. See `docs/DEVELOPER_GUIDE.md`.
