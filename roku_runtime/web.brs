' PyBRS Web App helpers for Roku OS
' Copyright (C) 2026  BrightScript Runtime Project Contributors
' SPDX-License-Identifier: GPL-3.0-or-later
'
' Small helpers for building web-style apps on Roku:
' - route table / dispatch
' - JSON API consumption
' - simple view model rendering via ui_tk
'
' Note: Roku OS does not expose an inbound HTTP server socket for channels.
' For "web app" workloads, use this module to call web APIs and render UI,
' or run the live bridge (tools/live_runner.py) which pushes updates to Roku.

function pyweb_module() as object
    m = {}
    m.app = function(_self as object, name = "PyBRS WebApp" as string) as object
        return web_app_new(name)
    end function
    m.fetch = function(_self as object, url as string, options = invalid as dynamic) as object
        return py_fetch(url, options)
    end function
    m.json = function(_self as object, obj as dynamic) as string
        return FormatJson(obj)
    end function
    m.parse = function(_self as object, s as string) as dynamic
        return ParseJson(s)
    end function
    return m
end function

function web_app_new(name as string) as object
    app = {}
    app.name = name
    app.routes = {}
    app.state = {}
    app.root = invalid

    app.route = function(self as object, path as string, handler as dynamic) as dynamic
        self.routes[path] = handler
        return invalid
    end function

    app.get_state = function(self as object, key as string, defaultVal = invalid as dynamic) as dynamic
        if self.state.DoesExist(key) then return self.state[key]
        return defaultVal
    end function

    app.set_state = function(self as object, key as string, value as dynamic) as dynamic
        self.state[key] = value
        return invalid
    end function

    app.navigate = function(self as object, path as string, params = invalid as dynamic) as dynamic
        if not self.routes.DoesExist(path) then
            print "[web] no route: " + path
            return invalid
        end if
        handler = self.routes[path]
        return handler(self, params)
    end function

    app.render_text = function(self as object, title as string, body as string) as dynamic
        screen = CreateObject("roSGScreen")
        port = CreateObject("roMessagePort")
        screen.SetMessagePort(port)
        scene = screen.CreateScene("PyBRSLabelScene")
        if scene <> invalid then
            scene.title = title
            scene.body = body
            screen.Show()
        else
            ' fallback: simple dialog
            dlg = CreateObject("roMessageDialog")
            dlg.SetMessagePort(CreateObject("roMessagePort"))
            dlg.SetTitle(title)
            dlg.SetText(body)
            dlg.AddButton(1, "OK")
            dlg.Show()
            wait(0, dlg.GetMessagePort())
        end if
        return invalid
    end function

    app.run = function(self as object, startPath = "/" as string) as dynamic
        return self.navigate(startPath, invalid)
    end function

    return app
end function

' Convenience: render JSON from an API as a scrollable text screen
function web_render_api(url as string) as dynamic
    resp = py_fetch(url, invalid)
    txt = resp.text
    if resp.json <> invalid then txt = FormatJson(resp.json)
    dlg = CreateObject("roMessageDialog")
    port = CreateObject("roMessagePort")
    dlg.SetMessagePort(port)
    dlg.SetTitle("API Response")
    dlg.SetText(Left(txt, 900))
    dlg.AddButton(1, "OK")
    dlg.Show()
    wait(0, port)
    return resp
end function
