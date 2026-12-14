' PyBRS Tkinter-like UI toolkit for Roku OS
' Copyright (C) 2026  BrightScript Runtime Project Contributors
' SPDX-License-Identifier: GPL-3.0-or-later
'
' A small Tkinter-inspired UI layer built on roScreen.
' Goal: simple, performant, familiar API for converted Python apps.
'
' Supported widgets: Tk (window), Label, Button, Entry, Frame, Canvas, Listbox
' Layout: pack(side="top"/"left") and simple place(x,y)
' Events: button click, key input, remote OK/BACK

function tk_module() as object
    m = {}
    m.Tk = function(_self as object, title = "PyBRS App" as string) as object : return tk_Tk(title) : end function
    m.Label = function(_self as object, parent as object, text = "" as string) as object : return tk_Label(parent, text) : end function
    m.Button = function(_self as object, parent as object, text = "" as string, command = invalid as dynamic) as object : return tk_Button(parent, text, command) : end function
    m.Entry = function(_self as object, parent as object) as object : return tk_Entry(parent) : end function
    m.Frame = function(_self as object, parent as object) as object : return tk_Frame(parent) : end function
    m.Canvas = function(_self as object, parent as object, width = 300 as integer, height = 200 as integer) as object : return tk_Canvas(parent, width, height) : end function
    m.Listbox = function(_self as object, parent as object) as object : return tk_Listbox(parent) : end function
    m.Text = function(_self as object, parent as object) as object : return tk_Text(parent) : end function
    m.mainloop = function(_self as object, root as object) as dynamic : return tk_mainloop(root) : end function
    return m
end function

function tk_Tk(title = "PyBRS App" as string) as object
    root = {}
    root.__kind__ = "Tk"
    root.title = title
    root.children = []
    root.width = 1280
    root.height = 720
    root.bg = &h1E1E1EFF
    root.fg = &hFFFFFFFF
    root._focus_index = 0
    root._running = false

    root.title_set = function(self as object, t as string) as dynamic
        self.title = t
        return invalid
    end function
    root.geometry = function(self as object, spec as string) as dynamic
        ' "1280x720" simple parse
        xPos = Instr(1, spec, "x")
        if xPos > 0 then
            self.width = Val(Left(spec, xPos - 1))
            self.height = Val(Mid(spec, xPos + 1))
        end if
        return invalid
    end function
    root.mainloop = function(self as object) as dynamic
        return tk_mainloop(self)
    end function
    root.quit = function(self as object) as dynamic
        self._running = false
        return invalid
    end function
    return root
end function

function tk_Label(parent as object, text = "" as string) as object
    w = tk_make_widget("Label", parent)
    w.text = text
    w.fg = &hFFFFFFFF
    w.bg = invalid
    w.font_size = 28
    w.set = function(self as object, t as string) as dynamic : self.text = t : return invalid : end function
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_Button(parent as object, text = "" as string, command = invalid as dynamic) as object
    w = tk_make_widget("Button", parent)
    w.text = text
    w.command = command
    w.fg = &hFFFFFFFF
    w.bg = &h3A6EA5FF
    w.focus_bg = &h5A9BFFFF
    w.font_size = 28
    w.clickable = true
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_Entry(parent as object) as object
    w = tk_make_widget("Entry", parent)
    w.text = ""
    w.fg = &hFFFFFFFF
    w.bg = &h333333FF
    w.font_size = 28
    w.clickable = true
    w.get = function(self as object) as string : return self.text : end function
    w.insert = function(self as object, _pos as integer, s as string) as dynamic : self.text = self.text + s : return invalid : end function
    w.delete = function(self as object, _a as dynamic, _b = invalid as dynamic) as dynamic : self.text = "" : return invalid : end function
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_Frame(parent as object) as object
    w = tk_make_widget("Frame", parent)
    w.children = []
    w.bg = invalid
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_Canvas(parent as object, width = 300 as integer, height = 200 as integer) as object
    w = tk_make_widget("Canvas", parent)
    w.width = width
    w.height = height
    w.bg = &h222222FF
    w.items = []
    w.create_text = function(self as object, x as integer, y as integer, text as string, color = &hFFFFFFFF as integer) as dynamic
        self.items.Push({ kind: "text", x: x, y: y, text: text, color: color })
        return invalid
    end function
    w.create_rectangle = function(self as object, x1 as integer, y1 as integer, x2 as integer, y2 as integer, color = &h888888FF as integer) as dynamic
        self.items.Push({ kind: "rect", x: x1, y: y1, w: x2 - x1, h: y2 - y1, color: color })
        return invalid
    end function
    w.create_line = function(self as object, x1 as integer, y1 as integer, x2 as integer, y2 as integer, color = &hFFFFFFFF as integer) as dynamic
        self.items.Push({ kind: "line", x1: x1, y1: y1, x2: x2, y2: y2, color: color })
        return invalid
    end function
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_Listbox(parent as object) as object
    w = tk_make_widget("Listbox", parent)
    w.items = []
    w.selected = 0
    w.fg = &hFFFFFFFF
    w.bg = &h222222FF
    w.clickable = true
    w.insert = function(self as object, _index as dynamic, value as string) as dynamic
        self.items.Push(value)
        return invalid
    end function
    w.get = function(self as object, index as integer) as dynamic
        if index < 0 or index >= self.items.Count() then return invalid
        return self.items[index]
    end function
    w.curselection = function(self as object) as object
        return [self.selected]
    end function
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_Text(parent as object) as object
    w = tk_make_widget("Text", parent)
    w.text = ""
    w.fg = &hFFFFFFFF
    w.bg = &h222222FF
    w.insert = function(self as object, _pos as dynamic, s as string) as dynamic : self.text = self.text + s : return invalid : end function
    w.get = function(self as object, _a as dynamic, _b as dynamic) as string : return self.text : end function
    w.config = function(self as object, opts as object) as dynamic : tk_apply_opts(self, opts) : return invalid : end function
    return w
end function

function tk_make_widget(kind as string, parent as object) as object
    w = {}
    w.__kind__ = kind
    w.parent = parent
    w.children = []
    w.x = 0
    w.y = 0
    w.width = 0
    w.height = 0
    w.visible = true
    w.pack_opts = { side: "top", padx: 20, pady: 8 }
    w.place_opts = invalid
    w.clickable = false
    w.command = invalid
    w.pack = function(self as object, opts = invalid as dynamic) as dynamic
        if opts <> invalid and type(opts) = "roAssociativeArray" then
            for each k in opts
                self.pack_opts[k] = opts[k]
            end for
        end if
        return invalid
    end function
    w.place = function(self as object, opts as object) as dynamic
        self.place_opts = opts
        if opts.DoesExist("x") then self.x = opts.x
        if opts.DoesExist("y") then self.y = opts.y
        return invalid
    end function
    w.grid = function(self as object, opts = invalid as dynamic) as dynamic
        ' simple grid fallback to pack
        return self.pack(opts)
    end function
    if parent <> invalid and parent.DoesExist("children") then
        parent.children.Push(w)
    end if
    return w
end function

function tk_apply_opts(w as object, opts as object) as dynamic
    for each k in opts
        w[k] = opts[k]
    end for
    return invalid
end function

' ---------- rendering / main loop ----------
function tk_mainloop(root as object) as dynamic
    screen = CreateObject("roScreen", true, root.width, root.height)
    screen.SetMessagePort(CreateObject("roMessagePort"))
    port = screen.GetMessagePort()
    fontReg = CreateObject("roFontRegistry")
    font = fontReg.GetDefaultFont(28, false, false)
    fontSmall = fontReg.GetDefaultFont(22, false, false)
    fontTitle = fontReg.GetDefaultFont(36, true, false)

    root._running = true
    focusables = []
    tk_collect_focusables(root, focusables)
    focusIndex = 0

    while root._running
        ' layout
        tk_layout(root, 40, 80)

        ' draw
        screen.Clear(root.bg)
        screen.DrawText(root.title, 40, 20, &hFFFFFFFF, fontTitle)
        screen.DrawLine(40, 65, root.width - 40, 65, &h888888FF)
        tk_draw_widgets(screen, root, font, fontSmall, focusables, focusIndex)
        screen.DrawText("OK: Select/Click   BACK: Exit   Up/Down: Focus", 40, root.height - 40, &hAAAAAAFF, fontSmall)
        screen.Finish()

        msg = wait(100, port)
        if msg <> invalid and type(msg) = "roUniversalControlEvent" then
            code = msg.GetInt()
            if code = 0 then ' back
                root._running = false
            else if code = 2 then ' up
                if focusables.Count() > 0 then focusIndex = (focusIndex - 1 + focusables.Count()) MOD focusables.Count()
            else if code = 3 then ' down
                if focusables.Count() > 0 then focusIndex = (focusIndex + 1) MOD focusables.Count()
            else if code = 6 then ' OK
                if focusables.Count() > 0 then
                    w = focusables[focusIndex]
                    tk_activate_widget(w)
                end if
            end if
        end if
    end while
    return invalid
end function

sub tk_collect_focusables(node as object, out as object)
    if node = invalid then return
    if node.DoesExist("children") then
        for each c in node.children
            if c.clickable = true then out.Push(c)
            tk_collect_focusables(c, out)
        end for
    end if
end sub

sub tk_layout(root as object, startX as integer, startY as integer)
    y = startY
    x = startX
    if root.DoesExist("children") then
        for each c in root.children
            tk_layout_widget(c, x, y, root.width - 80)
            side = "top"
            if c.DoesExist("pack_opts") and c.pack_opts.DoesExist("side") then side = c.pack_opts.side
            padx = 20
            pady = 8
            if c.pack_opts.DoesExist("padx") then padx = c.pack_opts.padx
            if c.pack_opts.DoesExist("pady") then pady = c.pack_opts.pady
            if side = "left" then
                x = x + c.width + padx
            else
                y = y + c.height + pady
            end if
        end for
    end if
end sub

sub tk_layout_widget(w as object, x as integer, y as integer, maxW as integer)
    if w.place_opts <> invalid then
        if w.place_opts.DoesExist("x") then w.x = w.place_opts.x
        if w.place_opts.DoesExist("y") then w.y = w.place_opts.y
        if w.width = 0 then w.width = 200
        if w.height = 0 then w.height = 40
        return
    end if
    w.x = x
    w.y = y
    if w.__kind__ = "Label" then
        w.width = maxW
        w.height = 36
    else if w.__kind__ = "Button" then
        w.width = 320
        w.height = 48
    else if w.__kind__ = "Entry" then
        w.width = 500
        w.height = 44
    else if w.__kind__ = "Listbox" then
        w.width = 500
        h = (w.items.Count() * 34) + 20
        if h < 60 then h = 60
        w.height = h
    else if w.__kind__ = "Canvas" then
        if w.width = 0 then w.width = 400
        if w.height = 0 then w.height = 240
    else if w.__kind__ = "Frame" then
        w.width = maxW
        w.height = 60
    else if w.__kind__ = "Text" then
        w.width = maxW
        w.height = 120
    else
        w.width = maxW
        w.height = 40
    end if
end sub

sub tk_draw_widgets(screen as object, node as object, font as object, fontSmall as object, focusables as object, focusIndex as integer)
    if node = invalid or not node.DoesExist("children") then return
    for each w in node.children
        if not w.visible then goto next_widget
        focused = false
        if focusables.Count() > 0 and focusIndex >= 0 and focusIndex < focusables.Count() then
            focused = (focusables[focusIndex] = w)
        end if

        if w.__kind__ = "Label" then
            screen.DrawText(w.text, w.x, w.y, w.fg, font)
        else if w.__kind__ = "Button" then
            bg = w.bg
            if focused then bg = w.focus_bg
            screen.DrawRect(w.x, w.y, w.width, w.height, bg)
            screen.DrawText(w.text, w.x + 16, w.y + 8, w.fg, font)
        else if w.__kind__ = "Entry" then
            border = &h666666FF
            if focused then border = &h5A9BFFFF
            screen.DrawRect(w.x - 2, w.y - 2, w.width + 4, w.height + 4, border)
            screen.DrawRect(w.x, w.y, w.width, w.height, w.bg)
            txt = w.text
            if focused then txt = txt + "|"
            screen.DrawText(txt, w.x + 10, w.y + 8, w.fg, font)
        else if w.__kind__ = "Listbox" then
            screen.DrawRect(w.x, w.y, w.width, w.height, w.bg)
            yy = w.y + 8
            for i = 0 to w.items.Count() - 1
                color = w.fg
                prefix = "  "
                if i = w.selected then
                    prefix = "> "
                    color = &h5A9BFFFF
                end if
                screen.DrawText(prefix + py_str(w.items[i]), w.x + 10, yy, color, fontSmall)
                yy = yy + 34
            end for
        else if w.__kind__ = "Canvas" then
            screen.DrawRect(w.x, w.y, w.width, w.height, w.bg)
            for each item in w.items
                if item.kind = "text" then
                    screen.DrawText(item.text, w.x + item.x, w.y + item.y, item.color, fontSmall)
                else if item.kind = "rect" then
                    screen.DrawRect(w.x + item.x, w.y + item.y, item.w, item.h, item.color)
                else if item.kind = "line" then
                    screen.DrawLine(w.x + item.x1, w.y + item.y1, w.x + item.x2, w.y + item.y2, item.color)
                end if
            end for
        else if w.__kind__ = "Text" then
            screen.DrawRect(w.x, w.y, w.width, w.height, w.bg)
            screen.DrawText(w.text, w.x + 10, w.y + 10, w.fg, fontSmall)
        end if

        tk_draw_widgets(screen, w, font, fontSmall, focusables, focusIndex)
        next_widget:
    end for
end sub

sub tk_activate_widget(w as object)
    if w = invalid then return
    if w.__kind__ = "Button" then
        if w.command <> invalid then
            ' command may be a function reference or a string name
            if type(w.command) = "roFunction" or type(w.command) = "Function" then
                w.command()
            else if type(w.command) = "roString" or type(w.command) = "String" then
                fnName = w.command
                g = GetGlobalAA()
                if g.DoesExist(fnName) then
                    f = g[fnName]
                    f()
                else
                    print "[tk] command not found: " + fnName
                end if
            end if
        else
            print "[tk] button pressed: " + w.text
        end if
    else if w.__kind__ = "Entry" then
        ' open keyboard dialog
        kb = CreateObject("roKeyboardScreen")
        port = CreateObject("roMessagePort")
        kb.SetMessagePort(port)
        kb.SetTitle("Input")
        kb.SetDisplayText(w.text)
        kb.AddButton(1, "OK")
        kb.AddButton(2, "Cancel")
        kb.Show()
        while true
            msg = wait(0, port)
            if type(msg) = "roKeyboardScreenEvent" then
                if msg.isButtonPressed() then
                    if msg.GetIndex() = 1 then w.text = kb.GetText()
                    exit while
                else if msg.isScreenClosed() then
                    exit while
                end if
            end if
        end while
    else if w.__kind__ = "Listbox" then
        if w.items.Count() > 0 then
            w.selected = (w.selected + 1) MOD w.items.Count()
        end if
    end if
end sub
