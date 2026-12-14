' PyBRS / C2BRS Runtime for Roku OS
' Copyright (C) 2026  BrightScript Runtime Project Contributors
' SPDX-License-Identifier: GPL-3.0-or-later
'
' Core runtime helpers used by generated BrightScript code.
' Include this file in your Roku channel (or copy into source/).

sub py_runtime_init()
    g = GetGlobalAA()
    if g.DoesExist("__py_runtime_ready__") then return
    g.__py_runtime_ready__ = true
    g.__py_modules__ = {}
    g.__py_stdout__ = []
    g.__py_http_agent__ = CreateObject("roUrlTransfer")
    print "[pybrs] runtime initialized"
end sub

' ---------- module/import ----------
function py_import(name as string) as object
    g = GetGlobalAA()
    if g.__py_modules__.DoesExist(name) then return g.__py_modules__[name]
    mod = {}
    mod.__name__ = name
    ' register known modules
    if name = "ui_tk" or name = "tkinter" then mod = tk_module()
    if name = "ui_tkc" then mod = tkc_module()
    if name = "py_math" then mod = pymath_module()
    if name = "py_json" then mod = pyjson_module()
    if name = "py_time" then mod = pytime_module()
    if name = "py_random" then mod = pyrandom_module()
    if name = "py_http" then mod = pyhttp_module()
    if name = "py_net" then mod = pynet_module()
    if name = "py_os" then mod = pyos_module()
    if name = "py_sys" then mod = pysys_module()
    if name = "py_io" then mod = pyio_module()
    if name = "py_stdlib" then mod = pystdlib_module()
    if name = "py_string" then mod = pystring_module()
    if name = "py_web" then mod = pyweb_module()
    g.__py_modules__[name] = mod
    return mod
end function

' ---------- basic builtins ----------
function py_print(msg = invalid as dynamic) as dynamic
    if msg = invalid then
        print ""
        return invalid
    end if
    if type(msg) = "roArray" or type(msg) = "roAssociativeArray" then
        print py_str(msg)
    else
        print msg
    end if
    g = GetGlobalAA()
    g.__py_stdout__.Push(py_str(msg))
    return invalid
end function

function c_printf(fmt as string, a0 = invalid as dynamic, a1 = invalid as dynamic, a2 = invalid as dynamic, a3 = invalid as dynamic, a4 = invalid as dynamic) as dynamic
    args = []
    if a0 <> invalid then args.Push(a0)
    if a1 <> invalid then args.Push(a1)
    if a2 <> invalid then args.Push(a2)
    if a3 <> invalid then args.Push(a3)
    if a4 <> invalid then args.Push(a4)
    out = py_c_format(fmt, args)
    print out
    return invalid
end function

function py_c_format(fmt as string, args as object) as string
    out = ""
    i = 0
    ai = 0
    while i < Len(fmt)
        ch = Mid(fmt, i + 1, 1)
        if ch = "%" and i + 1 < Len(fmt)
            spec = Mid(fmt, i + 2, 1)
            if spec = "%" then
                out = out + "%"
                i = i + 2
            else if spec = "s" or spec = "d" or spec = "f" or spec = "i"
                if ai < args.Count() then
                    out = out + py_str(args[ai])
                    ai = ai + 1
                else
                    out = out + "%" + spec
                end if
                i = i + 2
            else if spec = "n"
                out = out + chr(10)
                i = i + 2
            else
                out = out + ch
                i = i + 1
            end if
        else
            out = out + ch
            i = i + 1
        end if
    end while
    return out
end function

function py_len(x as dynamic) as integer
    if x = invalid then return 0
    t = type(x)
    if t = "roArray" then return x.Count()
    if t = "roAssociativeArray" then return x.Count()
    if t = "String" or t = "roString" then return Len(x)
    return 0
end function

function py_range(a as dynamic, b = invalid as dynamic, c = invalid as dynamic) as object
    startVal = 0
    endVal = 0
    stepVal = 1
    if b = invalid then
        endVal = a
    else
        startVal = a
        endVal = b
        if c <> invalid then stepVal = c
    end if
    arr = []
    i = startVal
    if stepVal = 0 then return arr
    if stepVal > 0 then
        while i < endVal
            arr.Push(i)
            i = i + stepVal
        end while
    else
        while i > endVal
            arr.Push(i)
            i = i + stepVal
        end while
    end if
    return arr
end function

function py_str(x as dynamic) as string
    if x = invalid then return "None"
    t = type(x)
    if t = "String" or t = "roString" then return x
    if t = "Integer" or t = "roInt" or t = "roInteger" then return x.ToStr()
    if t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" then return x.ToStr()
    if t = "Boolean" or t = "roBoolean" then
        if x then return "True" else return "False"
    end if
    if t = "roArray" then
        s = "["
        for i = 0 to x.Count() - 1
            if i > 0 then s = s + ", "
            s = s + py_repr(x[i])
        end for
        return s + "]"
    end if
    if t = "roAssociativeArray" then
        s = "{"
        first = true
        for each k in x
            if not first then s = s + ", "
            s = s + py_repr(k) + ": " + py_repr(x[k])
            first = false
        end for
        return s + "}"
    end if
    return "<" + t + ">"
end function

function py_repr(x as dynamic) as string
    t = type(x)
    if t = "String" or t = "roString" then return """" + x + """"
    return py_str(x)
end function

function py_int(x as dynamic) as integer
    if x = invalid then return 0
    t = type(x)
    if t = "Integer" or t = "roInt" or t = "roInteger" then return x
    if t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" then return Int(x)
    if t = "String" or t = "roString" then
        v = Val(x)
        return Int(v)
    end if
    if t = "Boolean" or t = "roBoolean" then
        if x then return 1 else return 0
    end if
    return 0
end function

function py_float(x as dynamic) as float
    if x = invalid then return 0.0
    t = type(x)
    if t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" then return x
    if t = "Integer" or t = "roInt" or t = "roInteger" then return x * 1.0
    if t = "String" or t = "roString" then return Val(x)
    return 0.0
end function

function py_bool(x as dynamic) as boolean
    if x = invalid then return false
    t = type(x)
    if t = "Boolean" or t = "roBoolean" then return x
    if t = "Integer" or t = "roInt" then return x <> 0
    if t = "String" or t = "roString" then return Len(x) > 0
    if t = "roArray" then return x.Count() > 0
    if t = "roAssociativeArray" then return x.Count() > 0
    return true
end function

function py_abs(x as dynamic) as dynamic
    if x < 0 then return -x
    return x
end function

function py_min(a as dynamic, b = invalid as dynamic) as dynamic
    if b = invalid and type(a) = "roArray" then
        if a.Count() = 0 then return invalid
        m = a[0]
        for each v in a
            if v < m then m = v
        end for
        return m
    end if
    if a < b then return a
    return b
end function

function py_max(a as dynamic, b = invalid as dynamic) as dynamic
    if b = invalid and type(a) = "roArray" then
        if a.Count() = 0 then return invalid
        m = a[0]
        for each v in a
            if v > m then m = v
        end for
        return m
    end if
    if a > b then return a
    return b
end function

function py_sum(arr as object) as dynamic
    total = 0
    for each v in arr
        total = total + v
    end for
    return total
end function

function py_sorted(arr as object) as object
    out = []
    for each v in arr
        out.Push(v)
    end for
    ' simple insertion sort (small lists, simple runtime)
    n = out.Count()
    for i = 1 to n - 1
        key = out[i]
        j = i - 1
        while j >= 0 and out[j] > key
            out[j + 1] = out[j]
            j = j - 1
        end while
        out[j + 1] = key
    end for
    return out
end function

function py_reversed(arr as object) as object
    out = []
    for i = arr.Count() - 1 to 0 step -1
        out.Push(arr[i])
    end for
    return out
end function

function py_enumerate(arr as object) as object
    out = []
    for i = 0 to arr.Count() - 1
        out.Push([i, arr[i]])
    end for
    return out
end function

function py_zip(a as object, b as object) as object
    out = []
    n = py_min(a.Count(), b.Count())
    for i = 0 to n - 1
        out.Push([a[i], b[i]])
    end for
    return out
end function

function py_list(x = invalid as dynamic) as object
    if x = invalid then return []
    if type(x) = "roArray" then return x
    if type(x) = "String" or type(x) = "roString" then
        arr = []
        for i = 1 to Len(x)
            arr.Push(Mid(x, i, 1))
        end for
        return arr
    end if
    return [x]
end function

function py_dict() as object
    return {}
end function

function py_set(x = invalid as dynamic) as object
    ' simple set as AA with keys
    s = { __type__: "set", __items__: {} }
    if x <> invalid and type(x) = "roArray" then
        for each v in x
            s.__items__[py_str(v)] = true
        end for
    end if
    return s
end function

function py_isinstance(x as dynamic, tname as string) as boolean
    tx = type(x)
    if tname = "str" then return tx = "String" or tx = "roString"
    if tname = "int" then return tx = "Integer" or tx = "roInt" or tx = "roInteger"
    if tname = "float" then return tx = "Float" or tx = "roFloat" or tx = "Double"
    if tname = "list" then return tx = "roArray"
    if tname = "dict" then return tx = "roAssociativeArray"
    if tname = "bool" then return tx = "Boolean" or tx = "roBoolean"
    return false
end function

' ---------- operators/helpers ----------
function py_add(a as dynamic, b as dynamic) as dynamic
    ta = type(a)
    tb = type(b)
    if (ta = "roArray") and (tb = "roArray") then
        out = []
        for each v in a: out.Push(v): end for
        for each v in b: out.Push(v): end for
        return out
    end if
    if (ta = "String" or ta = "roString") or (tb = "String" or tb = "roString") then
        return py_str(a) + py_str(b)
    end if
    if a = invalid then a = 0
    if b = invalid then b = 0
    return a + b
end function

function py_in(item as dynamic, container as dynamic) as boolean
    if container = invalid then return false
    t = type(container)
    if t = "roArray" then
        for each v in container
            if v = item then return true
        end for
        return false
    end if
    if t = "roAssociativeArray" then
        return container.DoesExist(py_str(item))
    end if
    if t = "String" or t = "roString" then
        return Instr(1, container, py_str(item)) > 0
    end if
    return false
end function

function py_mod(a as dynamic, b as dynamic) as dynamic
    if type(a) = "String" or type(a) = "roString" then
        if type(b) = "roArray" then return py_c_format(a, b)
        return py_c_format(a, [b])
    end if
    return a MOD b
end function

function py_fstr(parts as object) as string
    out = ""
    for each p in parts
        out = out + py_str(p)
    end for
    return out
end function

function py_iif(cond as boolean, a as dynamic, b as dynamic) as dynamic
    if cond then return a
    return b
end function

function py_call_method(obj as dynamic, method as string, args as object) as dynamic
    if obj = invalid then return invalid
    ' map common methods
    if method = "append" then return py_append(obj, args[0])
    if method = "pop" then
        if args.Count() > 0 then return py_pop(obj, args[0]) else return py_pop(obj)
    end if
    if method = "get" then
        d = invalid
        if args.Count() > 1 then d = args[1]
        return py_dict_get(obj, args[0], d)
    end if
    if method = "keys" then return py_keys(obj)
    if method = "values" then return py_values(obj)
    if method = "items" then return py_items(obj)
    if method = "join" then return py_join(obj, args[0])
    if method = "split" then
        sep = " "
        if args.Count() > 0 then sep = args[0]
        return py_split(obj, sep)
    end if
    if method = "strip" then return py_strip(obj)
    if method = "replace" then return py_replace(obj, args[0], args[1])
    if method = "startswith" then return py_startswith(obj, args[0])
    if method = "endswith" then return py_endswith(obj, args[0])
    if method = "lower" then return LCase(obj)
    if method = "upper" then return UCase(obj)
    ' generic: call obj.method(args...) if exists
    if type(obj) = "roAssociativeArray" and obj.DoesExist(method) then
        fn = obj[method]
        ' BrightScript cannot easily apply varargs; support up to 4
        n = args.Count()
        if n = 0 then return fn(obj)
        if n = 1 then return fn(obj, args[0])
        if n = 2 then return fn(obj, args[0], args[1])
        if n = 3 then return fn(obj, args[0], args[1], args[2])
        if n = 4 then return fn(obj, args[0], args[1], args[2], args[3])
    end if
    print "[pybrs] unknown method: " + method
    return invalid
end function

' ---------- collection/string helpers ----------
function py_append(arr as object, value as dynamic) as dynamic
    arr.Push(value)
    return invalid
end function

function py_extend(arr as object, other as object) as dynamic
    for each v in other
        arr.Push(v)
    end for
    return invalid
end function

function py_pop(arr as object, idx = invalid as dynamic) as dynamic
    if idx = invalid then
        idx = arr.Count() - 1
    end if
    v = arr[idx]
    arr.Delete(idx)
    return v
end function

function py_dict_get(d as object, key as dynamic, defaultVal = invalid as dynamic) as dynamic
    k = py_str(key)
    if type(d) = "roAssociativeArray" and d.DoesExist(k) then return d[k]
    return defaultVal
end function

function py_keys(d as object) as object
    out = []
    for each k in d
        out.Push(k)
    end for
    return out
end function

function py_values(d as object) as object
    out = []
    for each k in d
        out.Push(d[k])
    end for
    return out
end function

function py_items(d as object) as object
    out = []
    for each k in d
        out.Push([k, d[k]])
    end for
    return out
end function

function py_join(sep as string, arr as object) as string
    out = ""
    for i = 0 to arr.Count() - 1
        if i > 0 then out = out + sep
        out = out + py_str(arr[i])
    end for
    return out
end function

function py_split(s as string, sep as string) as object
    if sep = "" then return py_list(s)
    out = []
    rest = s
    while true
        pos = Instr(1, rest, sep)
        if pos = 0 then
            out.Push(rest)
            exit while
        end if
        out.Push(Left(rest, pos - 1))
        rest = Mid(rest, pos + Len(sep))
    end while
    return out
end function

function py_strip(s as string) as string
    return s.Trim()
end function

function py_replace(s as string, a as string, b as string) as string
    return s.Replace(a, b)
end function

function py_startswith(s as string, prefix as string) as boolean
    return Left(s, Len(prefix)) = prefix
end function

function py_endswith(s as string, suffix as string) as boolean
    if Len(suffix) > Len(s) then return false
    return Right(s, Len(suffix)) = suffix
end function

function py_format(fmt as string, args as object) as string
    out = fmt
    for i = 0 to args.Count() - 1
        out = out.Replace("{" + py_str(i) + "}", py_str(args[i]))
        out = out.Replace("{}", py_str(args[i]), 1)
    end for
    return out
end function

function py_strcmp(a as string, b as string) as integer
    if a = b then return 0
    if a < b then return -1
    return 1
end function

function py_strcpy(dst as dynamic, src as string) as string
    return src
end function

function py_strcat(a as string, b as string) as string
    return a + b
end function

function py_malloc(n as integer) as object
    arr = []
    for i = 0 to n - 1
        arr.Push(0)
    end for
    return arr
end function

function py_free(_x as dynamic) as dynamic
    return invalid
end function

function py_sleep(ms as dynamic) as dynamic
    port = CreateObject("roMessagePort")
    clock = CreateObject("roTimespan")
    clock.Mark()
    delay = ms
    if delay < 1000 then delay = delay * 1000 ' treat small values as seconds
    ' sleep roughly
    wait(delay, port)
    return invalid
end function

function py_input(prompt = "" as string) as string
    ' Roku has no stdin; use keyboard dialog if available.
    kb = CreateObject("roKeyboardScreen")
    port = CreateObject("roMessagePort")
    kb.SetMessagePort(port)
    kb.SetTitle(prompt)
    kb.SetDisplayText("")
    kb.AddButton(1, "OK")
    kb.Show()
    while true
        msg = wait(0, port)
        if type(msg) = "roKeyboardScreenEvent" then
            if msg.isButtonPressed() then
                return kb.GetText()
            else if msg.isScreenClosed() then
                return ""
            end if
        end if
    end while
end function
