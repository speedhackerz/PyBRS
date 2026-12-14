# C2Brs - C to BrightScript converter
# Copyright (C) 2026  BrightScript Runtime Project Contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""
Simple C -> BrightScript transpiler (subset).

Supported subset:
- functions: int/float/double/void/char* name(args) { ... }
- variable declarations: int x = 1; float y; char* s = "hi";
- assignments, return
- if / else if / else
- for (init; cond; inc)  and while (cond)
- printf("...", ...) mapped to py_print/py_printf
- basic expressions and comparisons
- // and /* */ comments
- #include <...> mapped to runtime imports (best effort)

This is intentionally simple and readable. It is a live-conversion helper,
not a full C compiler.
"""
from __future__ import annotations

import re
from typing import List


TYPE_RE = r"(?:void\s*\*|const\s+char\s*\*|char\s*\*|void|int|float|double|bool|string|long|short|unsigned\s+int|unsigned\s+long)"
IDENT_RE = r"[A-Za-z_][A-Za-z_0-9]*"


def convert_c(source: str) -> str:
    # strip block comments
    source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
    lines = source.splitlines()
    out: List[str] = []
    indent = 0
    in_function = False
    fn_name = None
    block_stack = []  # tracks 'function', 'if', 'for', 'while'

    def emit(s: str = "") -> None:
        out.append(("    " * indent) + s if s else "")

    emit("' Generated from C by c2brs")
    emit("' SPDX-License-Identifier: GPL-3.0-or-later")
    emit()

    i = 0
    while i < len(lines):
        raw = lines[i]
        line = raw.strip()
        i += 1
        if not line:
            emit()
            continue
        # preprocessor
        if line.startswith("#include"):
            m = re.search(r'[<"]([^>"]+)[>"]', line)
            name = m.group(1) if m else line
            mod = _map_include(name)
            emit(f"' #include {name}")
            if mod:
                emit(f'{mod}_mod = py_import("{mod}")')
            continue
        if line.startswith("#define"):
            # #define NAME value
            parts = line.split(None, 2)
            if len(parts) == 3:
                emit(f"{parts[1]} = { _expr(parts[2].rstrip(';')) }")
            else:
                emit(f"' {line}")
            continue
        if line.startswith("#"):
            emit(f"' {line}")
            continue
        # line comment
        if line.startswith("//"):
            emit("'" + line[2:])
            continue

        # function definition: type name(args) {
        m = re.match(rf"^{TYPE_RE}\s+({IDENT_RE})\s*\(([^)]*)\)\s*\{{?$", line)
        if m:
            fn_name = m.group(1)
            args = _parse_args(m.group(2))
            in_function = True
            if fn_name == "main":
                emit("function __c_main__() as dynamic")
            else:
                emit(f"function c_{fn_name}({', '.join(args)}) as dynamic")
            indent += 1
            block_stack.append("function")
            continue

        # closing brace
        if line == "}" or line.startswith("}"):
            btype = block_stack.pop() if block_stack else "if"
            indent = max(indent - 1, 0)
            if btype == "function":
                emit("end function")
                in_function = False
                fn_name = None
            elif btype == "for":
                # emit any pending for-inc comment? no, we used direct for
                emit("end for")
            elif btype == "while":
                emit("end while")
            else:
                emit("end if")
            # handle trailing else on same line: } else { / } else if (...) {
            rest = line[1:].strip()
            if rest:
                # re-process rest as a new line
                lines.insert(i, rest)
            continue

        # if / else if / else
        m = re.match(r"^if\s*\((.*)\)\s*\{?$", line)
        if m:
            emit(f"if {_cond(m.group(1))} then")
            indent += 1
            block_stack.append("if")
            continue
        m = re.match(r"^else\s+if\s*\((.*)\)\s*\{?$", line)
        if m:
            # replace top of stack (was 'if')
            if block_stack:
                block_stack[-1] = "if"
            indent = max(indent - 1, 0)
            emit(f"else if {_cond(m.group(1))} then")
            indent += 1
            continue
        if line == "else" or line == "else {":
            if block_stack:
                block_stack[-1] = "if"
            indent = max(indent - 1, 0)
            emit("else")
            indent += 1
            continue

        # while
        m = re.match(r"^while\s*\((.*)\)\s*\{?$", line)
        if m:
            emit(f"while {_cond(m.group(1))}")
            indent += 1
            block_stack.append("while")
            continue

        # for (init; cond; inc)
        m = re.match(r"^for\s*\((.*);(.*);(.*)\)\s*\{?$", line)
        if m:
            init, cond, inc = m.group(1).strip(), m.group(2).strip(), m.group(3).strip()
            # try to convert to BrightScript for loop when simple
            fm = re.match(rf"^(?:int\s+)?({IDENT_RE})\s*=\s*(.*)$", init)
            cm = re.match(rf"^({IDENT_RE})\s*(<|<=|>|>=)\s*(.*)$", cond)
            im = re.match(rf"^({IDENT_RE})\s*(\+\+|--|\+=\s*.*|-=\s*.*)$", inc)
            if fm and cm and im and fm.group(1) == cm.group(1) == im.group(1):
                var = fm.group(1)
                start = _expr(fm.group(2))
                end_expr = _expr(cm.group(3))
                op = cm.group(2)
                step = "1"
                if im.group(2) == "++":
                    step = "1"
                elif im.group(2) == "--":
                    step = "-1"
                elif im.group(2).startswith("+="):
                    step = _expr(im.group(2)[2:].strip())
                elif im.group(2).startswith("-="):
                    step = "-" + _expr(im.group(2)[2:].strip())
                # adjust end for < vs <=
                if op == "<":
                    end = f"({end_expr} - 1)"
                elif op == "<=":
                    end = end_expr
                elif op == ">":
                    end = f"({end_expr} + 1)"
                else:  # >=
                    end = end_expr
                emit(f"for {var} = {start} to {end} step {step}")
                block_stack.append("for")
            else:
                # fallback: init; while cond; ...; inc
                if init:
                    emit(_statement(init + ";"))
                emit(f"while {_cond(cond) if cond else 'true'}")
                # store inc to be inserted before end while (simple heuristic: emit comment)
                emit(f"' __for_inc__: { _statement(inc + ';') if inc else '' }")
                block_stack.append("while")
            indent += 1
            continue

        # return
        m = re.match(r"^return\s*(.*);$", line)
        if m:
            val = m.group(1).strip()
            emit(f"return {_expr(val)}" if val else "return invalid")
            continue

        # printf
        m = re.match(r"^printf\s*\((.*)\)\s*;$", line)
        if m:
            emit(f"c_printf({ _args_list(m.group(1)) })")
            continue

        # variable declaration: type name = expr; or type name;
        m = re.match(rf"^({TYPE_RE})\s+({IDENT_RE})(\s*=\s*(.*))?;$", line)
        if m:
            name = m.group(2)
            val = m.group(4)
            if val is None:
                emit(f"{name} = invalid")
            else:
                emit(f"{name} = {_expr(val.strip())}")
            continue

        # assignment: name = expr;
        m = re.match(rf"^({IDENT_RE})\s*=\s*(.*);$", line)
        if m:
            emit(f"{m.group(1)} = {_expr(m.group(2).strip())}")
            continue

        # increment/decrement
        m = re.match(rf"^({IDENT_RE})\s*(\+\+|--);$", line)
        if m:
            op = "+" if m.group(2) == "++" else "-"
            emit(f"{m.group(1)} = {m.group(1)} {op} 1")
            continue

        # function call statement
        m = re.match(rf"^({IDENT_RE})\s*\((.*)\)\s*;$", line)
        if m:
            fname = m.group(1)
            args = _args_list(m.group(2))
            if fname == "printf":
                emit(f"c_printf({args})")
            elif fname == "sleep":
                emit(f"py_sleep({args})")
            else:
                emit(f"c_{fname}({args})")
            continue

        # bare closing brace handled above; unknown line
        if line.endswith("{"):
            # unknown block opener
            emit(f"' unsupported block: {line}")
            indent += 1
            continue

        emit(f"' TODO(c2brs): {line}")

    # entry point
    emit()
    emit("' Entry point")
    emit("sub Main()")
    indent += 1
    emit("py_runtime_init()")
    emit("if GetGlobalAA().DoesExist(\"__c_main__\") then")
    indent += 1
    emit("__c_main__()")
    indent -= 1
    emit("end if")
    indent -= 1
    emit("end sub")

    return "\n".join(out) + "\n"


def _parse_args(s: str) -> List[str]:
    s = s.strip()
    if not s or s == "void":
        return []
    out = []
    for part in s.split(","):
        part = part.strip()
        if not part:
            continue
        # remove type
        part = re.sub(rf"^{TYPE_RE}\s+", "", part)
        part = part.replace("*", "").strip()
        # array brackets
        part = re.sub(r"\[.*\]", "", part).strip()
        if part:
            out.append(part)
    return out


def _args_list(s: str) -> str:
    s = s.strip()
    if not s:
        return ""
    # split on commas not inside strings/parens (simple)
    args = []
    cur = []
    depth = 0
    in_str = False
    esc = False
    for ch in s:
        if esc:
            cur.append(ch); esc = False; continue
        if ch == "\\":
            cur.append(ch); esc = True; continue
        if ch == '"':
            in_str = not in_str; cur.append(ch); continue
        if not in_str:
            if ch in "({[":
                depth += 1
            elif ch in ")}]":
                depth -= 1
            if ch == "," and depth == 0:
                args.append("".join(cur).strip()); cur = []; continue
        cur.append(ch)
    if cur:
        args.append("".join(cur).strip())
    return ", ".join(_expr(a) for a in args)


def _expr(s: str) -> str:
    s = s.strip().rstrip(";")
    if not s:
        return "invalid"
    # string literal
    if s.startswith('"') and s.endswith('"'):
        inner = s[1:-1].replace('""', '"')
        # C escapes minimal
        inner = inner.replace('"', '""')
        return f'"{inner}"'
    if s.startswith("'") and s.endswith("'") and len(s) >= 2:
        return f'"{s[1:-1]}"'
    # NULL
    if s == "NULL":
        return "invalid"
    if s == "true" or s == "false":
        return s
    # number
    if re.match(r"^-?\d+(\.\d+)?$", s):
        return s
    # function call inside expr
    m = re.match(rf"^({IDENT_RE})\s*\((.*)\)$", s, re.S)
    if m:
        fname = m.group(1)
        args = _args_list(m.group(2))
        builtins = {"printf": "c_printf", "strlen": "py_len", "malloc": "py_malloc",
                    "free": "py_free", "atoi": "py_int", "atof": "py_float",
                    "strcmp": "py_strcmp", "strcpy": "py_strcpy", "strcat": "py_strcat",
                    "sqrt": "Sqr", "abs": "Abs", "sin": "Sin", "cos": "Cos", "rand": "py_rand"}
        return f"{builtins.get(fname, 'c_' + fname)}({args})"
    # cast (int) etc
    m = re.match(r"^\((?:int|float|double|long|short)\)\s*(.*)$", s)
    if m:
        return _expr(m.group(1))
    # binary ops - keep as is but fix operators
    s2 = s.replace("&&", " and ").replace("||", " or ").replace("!=", "<>").replace("!", " not ")
    # fix == to = but not inside strings (simple)
    s2 = re.sub(r"==", "=", s2)
    # modulo
    s2 = re.sub(r"%", " MOD ", s2)
    return s2


def _cond(s: str) -> str:
    s = s.strip()
    # handle logical ops
    s = s.replace("&&", " and ").replace("||", " or ")
    s = re.sub(r"==", "=", s)
    s = re.sub(r"!=", "<>", s)
    # negate !x
    s = re.sub(r"!\s*([A-Za-z_][A-Za-z_0-9]*)", r"(not \1)", s)
    return s


def _statement(line: str) -> str:
    line = line.strip()
    if line.endswith(";"):
        line = line[:-1].strip()
    m = re.match(rf"^(?:{TYPE_RE})\s+({IDENT_RE})\s*=\s*(.*)$", line)
    if m:
        return f"{m.group(1)} = {_expr(m.group(2))}"
    m = re.match(rf"^({IDENT_RE})\s*=\s*(.*)$", line)
    if m:
        return f"{m.group(1)} = {_expr(m.group(2))}"
    m = re.match(rf"^({IDENT_RE})(\+\+|--)$", line)
    if m:
        op = "+" if m.group(2) == "++" else "-"
        return f"{m.group(1)} = {m.group(1)} {op} 1"
    return _expr(line)


def _map_include(name: str) -> str | None:
    name = name.lower().strip()
    mapping = {
        "stdio.h": "py_io",
        "stdlib.h": "py_stdlib",
        "string.h": "py_string",
        "math.h": "py_math",
        "time.h": "py_time",
        "unistd.h": "py_os",
        "pthread.h": "py_thread",
        "sys/socket.h": "py_net",
        "arpa/inet.h": "py_net",
        "netinet/in.h": "py_net",
        "curl/curl.h": "py_http",
        "tk.h": "ui_tkc",
        "gtk/gtk.h": "ui_tkc",
        "c_tk.h": "ui_tkc",
    }
    return mapping.get(name, None)


def convert_c_file(path: str) -> str:
    with open(path, "r", encoding="utf-8") as f:
        return convert_c(f.read())
