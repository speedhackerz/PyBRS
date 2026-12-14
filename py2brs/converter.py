# Py2Brs - Python to BrightScript converter
# Copyright (C) 2026  BrightScript Runtime Project Contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""
Simple Python -> BrightScript transpiler.

Design goals:
- Simple and readable output.
- Covers a practical Python subset for Roku apps.
- Maps Python stdlib/Tkinter calls to the Roku runtime (roku_runtime/*.brs).

This is a transpiler, not a full CPython VM. It is meant for "live" conversion
of Python-style app logic into BrightScript that runs on Roku OS.
"""
from __future__ import annotations

import ast
from typing import List


# Mapping of Python builtins to runtime helpers
BUILTIN_MAP = {
    "print": "py_print",
    "len": "py_len",
    "range": "py_range",
    "str": "py_str",
    "int": "py_int",
    "float": "py_float",
    "bool": "py_bool",
    "abs": "py_abs",
    "min": "py_min",
    "max": "py_max",
    "sum": "py_sum",
    "enumerate": "py_enumerate",
    "zip": "py_zip",
    "sorted": "py_sorted",
    "reversed": "py_reversed",
    "list": "py_list",
    "dict": "py_dict",
    "set": "py_set",
    "input": "py_input",
    "isinstance": "py_isinstance",
}

# Module name mapping -> BrightScript runtime module marker (handled by runtime)
MODULE_MAP = {
    "tkinter": "ui_tk",
    "time": "py_time",
    "math": "py_math",
    "json": "py_json",
    "random": "py_random",
    "os": "py_os",
    "sys": "py_sys",
    "re": "py_re",
    "urllib": "py_http",
    "urllib.request": "py_http",
    "http": "py_http",
    "http.client": "py_http",
    "socket": "py_net",
    "threading": "py_thread",
}


class PyToBrs(ast.NodeVisitor):
    def __init__(self) -> None:
        self.lines: List[str] = []
        self.indent = 0
        self.locals_stack: List[set] = [set()]
        self.class_name: str | None = None
        self.top_prelude: List[ast.AST] = []

    # --- helpers ---
    def emit(self, line: str = "") -> None:
        prefix = "    " * self.indent
        self.lines.append(prefix + line if line else "")

    def push_scope(self) -> None:
        self.locals_stack.append(set())

    def pop_scope(self) -> None:
        self.locals_stack.pop()

    def declare_local(self, name: str) -> None:
        self.locals_stack[-1].add(name)

    def is_declared(self, name: str) -> bool:
        return any(name in s for s in self.locals_stack)

    def convert(self, node: ast.AST) -> str:
        self.visit(node)
        return "\n".join(self.lines) + "\n"

    # --- module ---
    def visit_Module(self, node: ast.Module) -> None:
        self.emit("' Generated from Python by py2brs")
        self.emit("' SPDX-License-Identifier: GPL-3.0-or-later")
        self.emit()
        has_main = any(isinstance(stmt, ast.FunctionDef) and stmt.name == "main" for stmt in node.body)
        # collect top-level executable statements (imports etc.) and defs separately
        top_stmts = []
        def_stmts = []
        for stmt in node.body:
            if isinstance(stmt, (ast.FunctionDef, ast.ClassDef)):
                def_stmts.append(stmt)
            elif isinstance(stmt, ast.Expr) and isinstance(stmt.value, ast.Constant) and isinstance(stmt.value.value, str):
                # module docstring
                self.visit(stmt)
            else:
                top_stmts.append(stmt)

        # if main exists, prepend top_stmts into it; otherwise wrap into __py_main__
        if top_stmts and has_main:
            self.top_prelude = top_stmts
        # emit defs
        for stmt in def_stmts:
            self.visit(stmt)

        if top_stmts and not has_main:
            self.emit()
            self.emit("function __py_main__() as dynamic")
            self.indent += 1
            self.push_scope()
            for stmt in top_stmts:
                self.visit(stmt)
            self.pop_scope()
            self.indent -= 1
            self.emit("end function")

        self.emit()
        self.emit("' Entry point")
        self.emit("sub Main()")
        self.indent += 1
        self.emit("py_runtime_init()")
        for py_name, brs_name in getattr(self, "func_registry", []):
            self.emit(f'GetGlobalAA()["{py_name}"] = {brs_name}')
        # top-level statements are injected into __py_main__ when main() exists
        self.emit("if GetGlobalAA().DoesExist(\"__py_main__\") then")
        self.indent += 1
        self.emit("__py_main__()")
        self.indent -= 1
        self.emit("end if")
        self.indent -= 1
        self.emit("end sub")

    # --- statements ---
    def visit_Import(self, node: ast.Import) -> None:
        for alias in node.names:
            mod = MODULE_MAP.get(alias.name, alias.name)
            asname = alias.asname or alias.name.split(".")[0]
            self.emit(f"' import {alias.name} as {asname}")
            self.emit(f"{asname} = py_import(\"{mod}\")")
            self.declare_local(asname)

    def visit_ImportFrom(self, node: ast.ImportFrom) -> None:
        mod = MODULE_MAP.get(node.module or "", node.module or "")
        if len(node.names) == 1 and node.names[0].name == "*":
            # star import: bind module to a known name and expose common symbols
            if node.module == "tkinter":
                self.emit("' from tkinter import *")
                self.emit("tk = py_import(\"ui_tk\")")
                self.emit("' Tk/Label/Button/Entry/Frame/Canvas/Listbox/Text are mapped by the converter")
                for n in ["tk"]:
                    self.declare_local(n)
            else:
                self.emit(f"' from {node.module} import *")
                self.emit(f"_mod = py_import(\"{mod}\")")
                self.declare_local("_mod")
            return
        for alias in node.names:
            asname = alias.asname or alias.name
            if node.module == "tkinter":
                # map common tkinter names
                self.emit(f"' from tkinter import {alias.name}")
                self.emit(f"{asname} = py_import(\"ui_tk\").Lookup(\"{alias.name}\")")
            else:
                self.emit(f"{asname} = py_import(\"{mod}\").Lookup(\"{alias.name}\")")
            self.declare_local(asname)

    def visit_FunctionDef(self, node: ast.FunctionDef) -> None:
        name = node.name
        if self.class_name and name == "__init__":
            name = f"{self.class_name}_new"
        elif self.class_name:
            name = f"{self.class_name}_{name}"
        args = []
        for a in node.args.args:
            if a.arg == "self":
                args.append("self")
            else:
                args.append(a.arg)
        self.emit()
        # top-level functions become functions, but we also support "main"
        if node.name == "main" and self.class_name is None:
            # will be called as __py_main__
            self.emit(f"function __py_main__() as dynamic")
        else:
            self.emit(f"function {name}({', '.join(args)}) as dynamic")
        self.indent += 1
        self.push_scope()
        for a in args:
            self.declare_local(a)
        # inject top-level imports/setup into main()
        if node.name == "main" and self.class_name is None and self.top_prelude:
            for stmt in self.top_prelude:
                self.visit(stmt)
        if not node.body:
            self.emit("return invalid")
        else:
            for stmt in node.body:
                self.visit(stmt)
        self.pop_scope()
        self.indent -= 1
        self.emit("end function")
        # register top-level functions so they can be referenced by name (e.g. button callbacks)
        if self.class_name is None and node.name != "main":
            if not hasattr(self, 'func_registry'):
                self.func_registry = []
            self.func_registry.append((node.name, name))

    def visit_ClassDef(self, node: ast.ClassDef) -> None:
        self.emit()
        self.emit(f"' class {node.name}")
        old = self.class_name
        self.class_name = node.name
        # emit methods
        for stmt in node.body:
            if isinstance(stmt, ast.FunctionDef):
                self.visit(stmt)
            elif isinstance(stmt, ast.Assign):
                # class-level defaults ignored for simplicity
                self.emit(f"' class field: {ast.unparse(stmt) if hasattr(ast,'unparse') else ''}")
        # emit a simple constructor alias if __init__ was present
        self.emit(f"function {node.name}() as dynamic")
        self.indent += 1
        self.emit("obj = {}")
        self.emit(f"obj.__class__ = \"{node.name}\"")
        self.emit("return obj")
        self.indent -= 1
        self.emit("end function")
        self.class_name = old

    def visit_Return(self, node: ast.Return) -> None:
        if node.value is None:
            self.emit("return invalid")
        else:
            self.emit(f"return {self.expr(node.value)}")

    def visit_Assign(self, node: ast.Assign) -> None:
        value = self.expr(node.value)
        for target in node.targets:
            if isinstance(target, ast.Name):
                name = target.id
                if not self.is_declared(name):
                    self.declare_local(name)
                self.emit(f"{name} = {value}")
            elif isinstance(target, ast.Subscript):
                container = self.expr(target.value)
                key = self.slice_expr(target.slice)
                self.emit(f"{container}[{key}] = {value}")
            elif isinstance(target, ast.Attribute):
                obj = self.expr(target.value)
                self.emit(f"{obj}.{target.attr} = {value}")
            else:
                self.emit(f"' unsupported assignment target: {type(target).__name__}")

    def visit_AugAssign(self, node: ast.AugAssign) -> None:
        target = self.expr(node.target)
        op = self.op(node.op)
        val = self.expr(node.value)
        if op == "+":
            # could be string/list concat
            self.emit(f"{target} = py_add({target}, {val})")
        else:
            self.emit(f"{target} = {target} {op} {val}")

    def visit_Expr(self, node: ast.Expr) -> None:
        # docstrings as comments
        if isinstance(node.value, ast.Constant) and isinstance(node.value.value, str):
            for line in node.value.value.splitlines():
                self.emit(f"' {line}")
            return
        self.emit(self.expr(node.value))

    def visit_If(self, node: ast.If) -> None:
        self.emit(f"if {self.expr(node.test)} then")
        self.indent += 1
        for s in node.body:
            self.visit(s)
        self.indent -= 1
        orelse = node.orelse
        if len(orelse) == 1 and isinstance(orelse[0], ast.If):
            # elif
            self.emit_elif(orelse[0])
        elif orelse:
            self.emit("else")
            self.indent += 1
            for s in orelse:
                self.visit(s)
            self.indent -= 1
        self.emit("end if")

    def emit_elif(self, node: ast.If) -> None:
        self.emit(f"else if {self.expr(node.test)} then")
        self.indent += 1
        for s in node.body:
            self.visit(s)
        self.indent -= 1
        orelse = node.orelse
        if len(orelse) == 1 and isinstance(orelse[0], ast.If):
            self.emit_elif(orelse[0])
        elif orelse:
            self.emit("else")
            self.indent += 1
            for s in orelse:
                self.visit(s)
            self.indent -= 1

    def visit_For(self, node: ast.For) -> None:
        target = node.target.id if isinstance(node.target, ast.Name) else self.expr(node.target)
        it = node.iter
        # for i in range(...)
        if isinstance(it, ast.Call) and isinstance(it.func, ast.Name) and it.func.id == "range":
            args = [self.expr(a) for a in it.args]
            if len(args) == 1:
                start, end, step = "0", args[0], "1"
            elif len(args) == 2:
                start, end, step = args[0], args[1], "1"
            else:
                start, end, step = args[0], args[1], args[2]
            # BrightScript for: for i = start to end-1 step step
            self.emit(f"for {target} = {start} to ({end} - 1) step {step}")
            self.indent += 1
            self.declare_local(target)
            for s in node.body:
                self.visit(s)
            self.indent -= 1
            self.emit("end for")
        else:
            # for x in collection
            coll = self.expr(it)
            self.emit(f"for each {target} in {coll}")
            self.indent += 1
            self.declare_local(target)
            for s in node.body:
                self.visit(s)
            self.indent -= 1
            self.emit("end for")

    def visit_While(self, node: ast.While) -> None:
        self.emit(f"while {self.expr(node.test)}")
        self.indent += 1
        for s in node.body:
            self.visit(s)
        self.indent -= 1
        self.emit("end while")

    def visit_Break(self, node: ast.Break) -> None:
        self.emit("exit for")

    def visit_Continue(self, node: ast.Continue) -> None:
        # BrightScript has no continue; use a flag pattern would be complex.
        self.emit("' continue (not directly supported in BrightScript; restructure loop)")

    def visit_Pass(self, node: ast.Pass) -> None:
        self.emit("' pass")

    def visit_Try(self, node: ast.Try) -> None:
        # BrightScript uses try/catch
        self.emit("try")
        self.indent += 1
        for s in node.body:
            self.visit(s)
        self.indent -= 1
        if node.handlers:
            self.emit("catch e")
            self.indent += 1
            for h in node.handlers:
                for s in h.body:
                    self.visit(s)
            self.indent -= 1
        self.emit("end try")

    def visit_Global(self, node: ast.Global) -> None:
        for n in node.names:
            self.emit(f"' global {n} (use m.{n} or GetGlobalAA())")

    # --- expressions ---
    def expr(self, node: ast.AST) -> str:
        if isinstance(node, ast.Constant):
            v = node.value
            if v is None:
                return "invalid"
            if v is True:
                return "true"
            if v is False:
                return "false"
            if isinstance(v, str):
                escaped = v.replace('"', '""')
                return f'"{escaped}"'
            return str(v)
        if isinstance(node, ast.Name):
            if node.id == "True":
                return "true"
            if node.id == "False":
                return "false"
            if node.id == "None":
                return "invalid"
            if node.id == "self":
                return "m"
            return node.id
        if isinstance(node, ast.BinOp):
            if isinstance(node.op, ast.Add):
                return f"py_add({self.expr(node.left)}, {self.expr(node.right)})"
            if isinstance(node.op, ast.Mod) and isinstance(node.left, ast.Constant) and isinstance(node.left.value, str):
                # simple string format: "hi %s" % x  -> substitute(py_fmt)
                return f"py_mod({self.expr(node.left)}, {self.expr(node.right)})"
            return f"({self.expr(node.left)} {self.op(node.op)} {self.expr(node.right)})"
        if isinstance(node, ast.UnaryOp):
            if isinstance(node.op, ast.Not):
                return f"(not {self.expr(node.operand)})"
            if isinstance(node.op, ast.USub):
                return f"(-{self.expr(node.operand)})"
            return self.expr(node.operand)
        if isinstance(node, ast.BoolOp):
            op = " and " if isinstance(node.op, ast.And) else " or "
            return "(" + op.join(self.expr(v) for v in node.values) + ")"
        if isinstance(node, ast.Compare):
            left = self.expr(node.left)
            parts = []
            for op, comp in zip(node.ops, node.comparators):
                right = self.expr(comp)
                if isinstance(op, ast.In):
                    parts.append(f"py_in({left}, {right})")
                elif isinstance(op, ast.NotIn):
                    parts.append(f"(not py_in({left}, {right}))")
                else:
                    parts.append(f"({left} {self.cmp_op(op)} {right})")
                left = right
            return "(" + " and ".join(parts) + ")"
        if isinstance(node, ast.Call):
            return self.call_expr(node)
        if isinstance(node, ast.Attribute):
            # self.x -> m.x
            base = self.expr(node.value)
            if base == "m":
                return f"m.{node.attr}"
            # module.function mapping
            return f"{base}.{node.attr}"
        if isinstance(node, ast.Subscript):
            return f"{self.expr(node.value)}[{self.slice_expr(node.slice)}]"
        if isinstance(node, ast.List):
            items = ", ".join(self.expr(e) for e in node.elts)
            return f"[{items}]"
        if isinstance(node, ast.Tuple):
            items = ", ".join(self.expr(e) for e in node.elts)
            return f"[{items}]"
        if isinstance(node, ast.Dict):
            pairs = []
            for k, v in zip(node.keys, node.values):
                if k is None:
                    continue
                key = self.expr(k)
                # BrightScript AA keys should be strings/identifiers
                if isinstance(k, ast.Constant) and isinstance(k.value, str):
                    pairs.append(f'"{k.value}": {self.expr(v)}')
                else:
                    pairs.append(f"{key}: {self.expr(v)}")
            return "{" + ", ".join(pairs) + "}"
        if isinstance(node, ast.JoinedStr):
            # f-string -> py_fstr concatenation
            parts = []
            for v in node.values:
                if isinstance(v, ast.Constant):
                    parts.append(self.expr(v))
                elif isinstance(v, ast.FormattedValue):
                    parts.append(f"py_str({self.expr(v.value)})")
            if not parts:
                return '""'
            return "py_fstr([" + ", ".join(parts) + "])"
        if isinstance(node, ast.ListComp):
            # simple list comp: [expr for x in iter]
            gen = node.generators[0]
            target = gen.target.id if isinstance(gen.target, ast.Name) else "it"
            it = self.expr(gen.iter)
            elt = self.expr(node.elt)
            return f"py_listcomp_{'range' if isinstance(gen.iter, ast.Call) and isinstance(gen.iter.func, ast.Name) and gen.iter.func.id=='range' else 'iter'}(\"{target}\", {it})"  # fallback
        if isinstance(node, ast.IfExp):
            return f"py_iif({self.expr(node.test)}, {self.expr(node.body)}, {self.expr(node.orelse)})"
        if isinstance(node, ast.Lambda):
            # not directly supported; return invalid placeholder
            return "\"<lambda>\""
        return f"\"<unsupported:{type(node).__name__}>\""

    def call_expr(self, node: ast.Call) -> str:
        # method call: obj.method(...)
        if isinstance(node.func, ast.Attribute):
            base = self.expr(node.func.value)
            meth = node.func.attr
            args = [self.expr(a) for a in node.args]
            # common string/list methods
            if meth == "append":
                return f"py_append({base}, {args[0]})"
            if meth == "extend":
                return f"py_extend({base}, {args[0]})"
            if meth == "pop":
                return f"py_pop({base}{', ' + args[0] if args else ''})"
            if meth == "get" and len(args) >= 1:
                default = args[1] if len(args) > 1 else "invalid"
                return f"py_dict_get({base}, {args[0]}, {default})"
            if meth == "keys":
                return f"py_keys({base})"
            if meth == "values":
                return f"py_values({base})"
            if meth == "items":
                return f"py_items({base})"
            if meth == "join":
                return f"py_join({base}, {args[0]})"
            if meth == "split":
                sep = args[0] if args else '" "'
                return f"py_split({base}, {sep})"
            if meth == "strip":
                return f"py_strip({base})"
            if meth == "lower":
                return f"LCase({base})"
            if meth == "upper":
                return f"UCase({base})"
            if meth == "replace" and len(args) == 2:
                return f"py_replace({base}, {args[0]}, {args[1]})"
            if meth == "startswith":
                return f"py_startswith({base}, {args[0]})"
            if meth == "endswith":
                return f"py_endswith({base}, {args[0]})"
            if meth == "format":
                return f"py_format({base}, [{', '.join(args)}])"
            # tkinter/widget methods or generic method call
            return f"{base}_{meth}({', '.join([base] + args)})" if base == "m" else f"py_call_method({base}, \"{meth}\", [{', '.join(args)}])"

        # plain function call
        if isinstance(node.func, ast.Name):
            name = BUILTIN_MAP.get(node.func.id, node.func.id)
            args = []
            for i, a in enumerate(node.args):
                # for Button command callback, pass function name as string
                if node.func.id == "Button" and i == 2 and isinstance(a, ast.Name):
                    args.append(f'\"{a.id}\"')
                else:
                    args.append(self.expr(a))
            # special: Tk() constructor
            if node.func.id == "Tk":
                return f"tk_Tk({', '.join(args)})"
            if node.func.id in ("Label", "Button", "Entry", "Frame", "Text", "Canvas", "Listbox"):
                return f"tk_{node.func.id}({', '.join(args)})"
            return f"{name}({', '.join(args)})"

        return f"\"<unsupported call>\""

    def slice_expr(self, node: ast.AST) -> str:
        # Python slices are tricky; handle simple index
        if isinstance(node, ast.Slice):
            lower = self.expr(node.lower) if node.lower else "0"
            upper = self.expr(node.upper) if node.upper else "-1"
            return f"{lower}:{upper}"  # marker, runtime won't use directly
        return self.expr(node)

    def op(self, node: ast.AST) -> str:
        return {
            ast.Add: "+",
            ast.Sub: "-",
            ast.Mult: "*",
            ast.Div: "/",
            ast.FloorDiv: "/",
            ast.Mod: "MOD",
            ast.Pow: "^",
        }.get(type(node), "+")

    def cmp_op(self, node: ast.AST) -> str:
        return {
            ast.Eq: "=",
            ast.NotEq: "<>",
            ast.Lt: "<",
            ast.LtE: "<=",
            ast.Gt: ">",
            ast.GtE: ">=",
        }.get(type(node), "=")


def convert_python(source: str) -> str:
    """Convert Python source code to BrightScript."""
    tree = ast.parse(source)
    return PyToBrs().convert(tree)


def convert_python_file(path: str) -> str:
    with open(path, "r", encoding="utf-8") as f:
        return convert_python(f.read())
