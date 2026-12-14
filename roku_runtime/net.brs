' PyBRS Networking module for Roku OS
' Copyright (C) 2026  BrightScript Runtime Project Contributors
' SPDX-License-Identifier: GPL-3.0-or-later
'
' Provides HTTP client and simple socket-like helpers.
' Roku OS supports outbound HTTP via roUrlTransfer. Raw TCP/UDP is limited;
' this module exposes a clean API and uses roUrlTransfer for HTTP(S).

function pyhttp_module() as object
    m = {}
    m.get = function(_self as object, url as string, headers = invalid as dynamic) as object
        return http_request("GET", url, "", headers)
    end function
    m.post = function(_self as object, url as string, body = "" as dynamic, headers = invalid as dynamic) as object
        return http_request("POST", url, body, headers)
    end function
    m.put = function(_self as object, url as string, body = "" as dynamic, headers = invalid as dynamic) as object
        return http_request("PUT", url, body, headers)
    end function
    m.delete = function(_self as object, url as string, headers = invalid as dynamic) as object
        return http_request("DELETE", url, "", headers)
    end function
    m.request = function(_self as object, method as string, url as string, body = "" as dynamic, headers = invalid as dynamic) as object
        return http_request(method, url, body, headers)
    end function
    return m
end function

function pynet_module() as object
    m = {}
    m.http_get = function(_self as object, url as string) as object : return http_request("GET", url, "", invalid) : end function
    m.http_post = function(_self as object, url as string, body as dynamic) as object : return http_request("POST", url, body, invalid) : end function
    m.open_url = function(_self as object, url as string) as object : return http_request("GET", url, "", invalid) : end function
    return m
end function

function http_request(method as string, url as string, body as dynamic, headers as dynamic) as object
    ut = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    ut.SetMessagePort(port)
    ut.SetUrl(url)
    ut.EnableEncodings(true)
    ut.RetainBodyOnError(true)
    ' TLS for https
    if LCase(Left(url, 5)) = "https" then
        ut.SetCertificatesFile("common:/certs/ca-bundle.crt")
        ut.InitClientCertificates()
    end if

    if headers <> invalid and type(headers) = "roAssociativeArray" then
        for each k in headers
            ut.AddHeader(k, py_str(headers[k]))
        end for
    end if

    bodyStr = ""
    if body <> invalid then
        if type(body) = "roAssociativeArray" or type(body) = "roArray" then
            bodyStr = FormatJson(body)
            ut.AddHeader("Content-Type", "application/json")
        else
            bodyStr = py_str(body)
        end if
    end if

    sent = false
    mUpper = UCase(method)
    if mUpper = "GET" then
        sent = ut.AsyncGetToString()
    else if mUpper = "POST" then
        sent = ut.AsyncPostFromString(bodyStr)
    else if mUpper = "PUT" or mUpper = "DELETE" or mUpper = "PATCH" then
        ut.SetRequest(mUpper)
        sent = ut.AsyncPostFromString(bodyStr)
    else
        ut.SetRequest(mUpper)
        sent = ut.AsyncGetToString()
    end if

    resp = { status: 0, ok: false, text: "", body: "", json: invalid, headers: {}, url: url, method: mUpper }
    if not sent then
        resp.error = "request_not_sent"
        return resp
    end if

    msg = wait(30000, port)
    if type(msg) = "roUrlEvent" then
        resp.status = msg.GetResponseCode()
        resp.text = msg.GetString()
        resp.body = resp.text
        resp.ok = resp.status >= 200 and resp.status < 300
        if resp.text <> invalid and Len(resp.text) > 0 then
            parsed = ParseJson(resp.text)
            if parsed <> invalid then resp.json = parsed
        end if
    else
        resp.error = "timeout"
    end if
    return resp
end function

' Simple URL fetch (sync convenience)
function py_fetch(url as string, options = invalid as dynamic) as object
    method = "GET"
    body = ""
    headers = invalid
    if options <> invalid and type(options) = "roAssociativeArray" then
        if options.DoesExist("method") then method = options.method
        if options.DoesExist("body") then body = options.body
        if options.DoesExist("headers") then headers = options.headers
    end if
    return http_request(method, url, body, headers)
end function
