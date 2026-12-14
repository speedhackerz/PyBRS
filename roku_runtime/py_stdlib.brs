' PyBRS Standard Library shims for Roku OS
' Copyright (C) 2026  BrightScript Runtime Project Contributors
' SPDX-License-Identifier: GPL-3.0-or-later

' ---------- math ----------
function pymath_module() as object
    m = {}
    m.pi = 3.141592653589793
    m.e = 2.718281828459045
    m.sqrt = function(_self as object, x as dynamic) as dynamic : return Sqr(x) : end function
    m.floor = function(_self as object, x as dynamic) as dynamic : return Int(x) : end function
    m.ceil = function(_self as object, x as dynamic) as dynamic
        i = Int(x)
        if i < x then return i + 1
        return i
    end function
    m.abs = function(_self as object, x as dynamic) as dynamic : return Abs(x) : end function
    m.sin = function(_self as object, x as dynamic) as dynamic : return Sin(x) : end function
    m.cos = function(_self as object, x as dynamic) as dynamic : return Cos(x) : end function
    m.tan = function(_self as object, x as dynamic) as dynamic : return Tan(x) : end function
    m.atan = function(_self as object, x as dynamic) as dynamic : return Atn(x) : end function
    m.log = function(_self as object, x as dynamic) as dynamic : return Log(x) : end function
    m.pow = function(_self as object, a as dynamic, b as dynamic) as dynamic : return a ^ b : end function
    return m
end function

' ---------- json ----------
function pyjson_module() as object
    m = {}
    m.dumps = function(_self as object, obj as dynamic) as string : return FormatJson(obj) : end function
    m.loads = function(_self as object, s as string) as dynamic : return ParseJson(s) : end function
    m.parse = function(_self as object, s as string) as dynamic : return ParseJson(s) : end function
    m.stringify = function(_self as object, obj as dynamic) as string : return FormatJson(obj) : end function
    return m
end function

' ---------- time ----------
function pytime_module() as object
    m = {}
    m.time = function(_self as object) as dynamic
        dt = CreateObject("roDateTime")
        return dt.AsSeconds()
    end function
    m.sleep = function(_self as object, sec as dynamic) as dynamic
        py_sleep(sec)
        return invalid
    end function
    m.monotonic = function(_self as object) as dynamic
        ts = CreateObject("roTimespan")
        return ts.TotalMilliseconds() / 1000.0
    end function
    return m
end function

' ---------- random ----------
function pyrandom_module() as object
    m = {}
    m.random = function(_self as object) as dynamic
        return Rnd(0)
    end function
    m.randint = function(_self as object, a as integer, b as integer) as integer
        if b < a then return a
        return a + Int(Rnd(0) * (b - a + 1))
    end function
    m.choice = function(_self as object, arr as object) as dynamic
        idx = Int(Rnd(0) * arr.Count())
        if idx >= arr.Count() then idx = arr.Count() - 1
        return arr[idx]
    end function
    m.seed = function(_self as object, s = 0 as dynamic) as dynamic
        ' Roku Rnd is seeded globally; limited control
        return invalid
    end function
    return m
end function

' ---------- os/sys/io ----------
function pyos_module() as object
    m = {}
    m.name = "roku"
    m.getcwd = function(_self as object) as string : return "pkg:/" : end function
    m.listdir = function(_self as object, path = "pkg:/" as string) as object
        fs = CreateObject("roFileSystem")
        listing = fs.Find(path, "*")
        if listing = invalid then return []
        return listing
    end function
    m.environ = {}
    return m
end function

function pysys_module() as object
    m = {}
    m.platform = "roku"
    m.version = "pybrs-1.0"
    m.argv = []
    return m
end function

function pyio_module() as object
    m = {}
    m.open = function(_self as object, path as string, mode = "r" as string) as object
        return py_file_open(path, mode)
    end function
    m.read_text = function(_self as object, path as string) as string
        return py_read_text(path)
    end function
    m.write_text = function(_self as object, path as string, content as string) as boolean
        return py_write_text(path, content)
    end function
    return m
end function

function pystdlib_module() as object
    return pyio_module()
end function

function pystring_module() as object
    m = {}
    m.ascii_letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    m.digits = "0123456789"
    return m
end function

' ---------- file helpers (Roku filesystem) ----------
function py_file_open(path as string, mode = "r" as string) as object
    f = { path: path, mode: mode, _buf: "" }
    if mode = "r" or mode = "rb" then
        f._buf = py_read_text(path)
    end if
    f.read = function(self as object) as string : return self._buf : end function
    f.write = function(self as object, data as string) as dynamic
        self._buf = self._buf + data
        return invalid
    end function
    f.close = function(self as object) as dynamic
        if self.mode = "w" or self.mode = "a" then
            py_write_text(self.path, self._buf)
        end if
        return invalid
    end function
    return f
end function

function py_read_text(path as string) as string
    ba = CreateObject("roByteArray")
    ok = ba.ReadFile(path)
    if ok then return ba.ToAsciiString()
    ' try tmp: path
    ok = ba.ReadFile("tmp:/" + path)
    if ok then return ba.ToAsciiString()
    return ""
end function

function py_write_text(path as string, content as string) as boolean
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(content)
    return ba.WriteFile(path)
end function

function py_rand() as integer
    return Int(Rnd(0) * 32767)
end function
