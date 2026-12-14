' PyBRS C-Tk UI toolkit for Roku OS (Tkinter-equivalent for C)
' Copyright (C) 2026  BrightScript Runtime Project Contributors
' SPDX-License-Identifier: GPL-3.0-or-later
'
' C-friendly wrapper around the same UI primitives as ui_tk.brs.
' Use this from converted C code.
'
' Example (C):
'   #include "tk.h"
'   int main() {
'     void* app = tkc_window("Hello");
'     tkc_label(app, "Hello from C!");
'     tkc_button(app, "Quit", NULL);
'     tkc_run(app);
'     return 0;
'   }

function tkc_module() as object
    m = {}
    m.window = function(_self as object, title = "C App" as string) as object : return tkc_window(title) : end function
    m.label = function(_self as object, parent as object, text as string) as object : return tkc_label(parent, text) : end function
    m.button = function(_self as object, parent as object, text as string, command = invalid as dynamic) as object : return tkc_button(parent, text, command) : end function
    m.entry = function(_self as object, parent as object) as object : return tkc_entry(parent) : end function
    m.run = function(_self as object, root as object) as dynamic : return tkc_run(root) : end function
    return m
end function

function tkc_window(title as string) as object
    return tk_Tk(title)
end function

function tkc_label(parent as object, text as string) as object
    return tk_Label(parent, text)
end function

function tkc_button(parent as object, text as string, command = invalid as dynamic) as object
    return tk_Button(parent, text, command)
end function

function tkc_entry(parent as object) as object
    return tk_Entry(parent)
end function

function tkc_run(root as object) as dynamic
    return tk_mainloop(root)
end function

' Aliases for generated c_ prefixed calls
function c_tkc_window(title as string) as object : return tkc_window(title) : end function
function c_tkc_label(parent as object, text as string) as object : return tkc_label(parent, text) : end function
function c_tkc_button(parent as object, text as string, command = invalid as dynamic) as object : return tkc_button(parent, text, command) : end function
function c_tkc_entry(parent as object) as object : return tkc_entry(parent) : end function
function c_tkc_run(root as object) as dynamic : return tkc_run(root) : end function
function c_tkc_init() as dynamic : return invalid : end function
