# Developer Guide

This guide explains how PyBRS works and how to extend it.

## Project overview

PyBRS has three parts:

1. **Converters** (`py2brs/`, `c2brs/`) — translate source code to BrightScript.
2. **Runtime** (`roku_runtime/`) — BrightScript libraries that provide the APIs used by generated code.
3. **Live runner** (`tools/live_runner.py`) — watches source, builds a Roku channel zip, deploys via Roku dev installer.

## Python converter (`py2brs/`)

- `converter.py` — AST-based transpiler using Python's built-in `ast` module.
- `cli.py` — command-line interface.

### How it works

1. Parse Python source with `ast.parse()`.
2. Walk the AST with `PyToBrs` (a `NodeVisitor`).
3. Emit BrightScript lines with indentation.
4. Map Python builtins to runtime helpers (e.g. `print` → `py_print`).
5. Map modules to runtime modules (e.g. `tkinter` → `ui_tk`).

### Extending Python support

To add a new Python builtin:
1. Add a mapping in `BUILTIN_MAP` in `py2brs/converter.py`.
2. Implement the function in `roku_runtime/runtime.brs` (or the appropriate runtime file).

To support a new syntax node:
1. Add a `visit_<NodeType>` method or extend `expr()`.
2. Emit BrightScript that uses existing runtime helpers where possible.

To add a new stdlib module:
1. Add the module name to `MODULE_MAP` in `py2brs/converter.py`.
2. Add a module factory function in `roku_runtime/py_stdlib.brs` (return an AA with methods).
3. Register it in `py_import()` in `roku_runtime/runtime.brs`.

## C converter (`c2brs/`)

- `converter.py` — line/regex-based transpiler for a C subset.
- `cli.py` — command-line interface.

### How it works

The C converter scans lines and recognizes common patterns:
- function definitions
- variable declarations
- `if/else/while/for`
- `printf`
- returns and assignments

It emits BrightScript with the same runtime conventions as the Python converter.

### Extending C support

- Add new type patterns to `TYPE_RE`.
- Add new statement handling in the main loop.
- Add builtin function mappings in `_expr()`.
- Add include mappings in `_map_include()`.

## Runtime (`roku_runtime/`)

Runtime files are plain BrightScript `.brs` modules copied into the channel's `source/` directory.

### Files

| File | Purpose |
|---|---|
| `runtime.brs` | Core helpers: init, imports, print, len/range, type conversions, operators, collections |
| `py_stdlib.brs` | Stdlib shims: math, json, time, random, os, sys, io, file helpers |
| `net.brs` | HTTP client using `roUrlTransfer` (GET/POST/PUT/DELETE) |
| `web.brs` | Web-app helpers: routing, state, JSON, API rendering |
| `ui_tk.brs` | Tkinter-like UI built on `roScreen` |
| `ui_tkc.brs` | C-friendly Tk-equivalent wrapper |

### Naming conventions

- Python builtins/helpers: `py_*` (e.g. `py_print`, `py_len`)
- C helpers: `c_*` (e.g. `c_printf`)
- Tkinter-like: `tk_*`
- C Tk-equivalent: `tkc_*` / `c_tkc_*`

This keeps the generated code simple and avoids name collisions.

### Adding a runtime function

1. Implement it in the appropriate `.brs` file:
   ```brs
   function py_myfunc(x as dynamic) as dynamic
       return x
   end function
   ```
2. If it's a Python builtin, add it to `BUILTIN_MAP` in `py2brs/converter.py`.
3. Rebuild/deploy.

### UI toolkit design

The Tkinter-like UI uses `roScreen` for rendering:
- Widgets are associative arrays (objects) with properties.
- `pack()` records layout intent; the layout pass computes positions.
- The main loop draws widgets and handles Roku remote events.
- Button commands are function references or global function names.

This is intentionally simple and performant (single render loop, no XML components required).

## Live runner (`tools/live_runner.py`)

The live runner:
1. Collects `.py`/`.c` sources.
2. Converts them to `.brs`.
3. Builds a channel zip (`manifest` + `source/` runtime + generated code).
4. Uploads the zip to the Roku Developer Installer (`/plugin_install`).
5. In `--watch` mode, polls file mtimes and redeploys on change.

### Deploy details

- Uses HTTP Basic Auth to the Roku dev web server.
- Sends a multipart form upload with the zip as `archive`.
- Default Roku dev user is `rokudev`.

## Testing locally

Quick syntax/conversion smoke test:

```bash
python3 -m py2brs.cli examples/hello.py --stdout
python3 -m c2brs.cli examples/hello.c --stdout
```

Build a package without a Roku:

```bash
python3 tools/live_runner.py --src examples/hello.py --no-deploy --out build/app.zip
```

Inspect the generated zip:

```bash
unzip -l build/app.zip
```

## Performance notes

- Generated code is plain BrightScript — there is no interpreter loop at runtime.
- Runtime helpers are small, direct functions.
- Prefer numeric `for` loops and local variables for hot paths.
- HTTP uses `roUrlTransfer` (Roku's native, efficient networking stack).
- UI rendering uses a single `roScreen` draw loop.

## Contributing

- Keep the converter output readable.
- Keep runtime functions small and well-named.
- Add examples for new features.
- License new files under GPL-3.0-or-later.
