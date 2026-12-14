# Web/network demo for PyBRS
# Shows HTTP fetch and simple web-style app routing.

import json

def main():
    print("Fetching a web API...")
    # Example: fetch JSON from a public API
    resp = py_fetch("https://api.github.com/repos/rokucommunity/bslint")
    if resp.ok:
        data = resp.json
        print("Repo: " + str(data["full_name"]))
        print("Stars: " + str(data["stargazers_count"]))
    else:
        print("Request failed: " + str(resp.status))

    # Simple web-app style routing
    app = web_app_new("My Web App")
    app.state["greeting"] = "Hello from PyBRS Web App"
    print(app.name)
    print(app.get_state("greeting", ""))
