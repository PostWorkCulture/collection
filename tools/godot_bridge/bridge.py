"""Talk to the godot-ai bridge from a script, for when a session's own mcp__godot-ai__* tools are missing.

Those tools only connect if the Godot editor is already open on the project when the session starts; opened later,
the session still shows the server as failed. This runs the same command .mcp.json does (`godot-ai attach`) and
speaks MCP to it over stdio, so the game can still be played and checked. Open the editor first:

    Godot_v4.7.2-stable_win64.exe --editor --path <checkout>\\collection

usage:
    bridge.py list [name]                    the tools (with a name: that tool's full description and inputs)
    bridge.py call <tool> <args.json | ->    one call ("-" = no arguments)
    bridge.py seq <steps.json> [out_dir]     many calls in one session; screenshots are saved into out_dir

steps.json is a list of [tool, arguments]. Three extra step names: ["sleep", seconds], ["dir", "sub-folder for the
next screenshots"]. A typical run:

    [["project_run", {"mode": "main"}], ["sleep", 28],
     ["editor_manage", {"op": "game_eval", "params": {"code": "var m = get_tree().current_scene\\nm.menu.hide_menu()\\nm._on_play()\\nreturn str(m.game.state)"}}],
     ["game_manage", {"op": "input_action", "params": {"action": "aim", "pressed": true}}],
     ["editor_screenshot", {"source": "game", "max_resolution": 1280}],
     ["project_manage", {"op": "stop"}]]

A screenshot through the bridge takes about a second, so it can't catch a single frame. To see every frame of
something quick (a shot, a kick), do it inside one game_eval: `await RenderingServer.frame_post_draw`, keep
`get_viewport().get_texture().get_image()` each frame, and save them with save_jpg once it's over.
Keep the version here the same as .mcp.json's.
"""
import sys, json, os, base64, subprocess, time

CMD = ["uvx", "--from", "godot-ai==4.4.2", "godot-ai", "attach", "--port", "8000", "--ws-port", "9500", "--disable-telemetry"]
proc = subprocess.Popen(CMD, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                        env=dict(os.environ, GODOT_AI_DISABLE_TELEMETRY="true"))
n = 0
shot = 0

def send(b: dict) -> None:
    proc.stdin.write((json.dumps(b) + "\n").encode("utf-8"))
    proc.stdin.flush()

def rpc(method: str, params=None) -> dict:
    global n
    n += 1
    b = {"jsonrpc": "2.0", "id": n, "method": method}
    if params is not None:
        b["params"] = params
    send(b)
    while True:
        line = proc.stdout.readline()
        if not line:
            raise SystemExit("the bridge closed: is the Godot editor open on the project?")
        line = line.decode("utf-8").strip()
        if line.startswith("{"):
            d = json.loads(line)
            if d.get("id") == n and ("result" in d or "error" in d):
                return d

def show(res: dict, out_dir, images_only=False) -> None:
    global shot
    if "error" in res:
        print("ERROR", json.dumps(res["error"])[:1500])
        return
    for c in res["result"].get("content", []):
        if c.get("type") == "text" and not images_only:
            print(c["text"][:6000])
        elif c.get("type") == "image":
            shot += 1
            p = os.path.join(out_dir or ".", "f_%02d.%s" % (shot, "jpg" if "jp" in c.get("mimeType", "") else "png"))
            open(p, "wb").write(base64.b64decode(c["data"]))
            print("image ->", p)

def main() -> None:
    global shot
    cmd = sys.argv[1]
    rpc("initialize", {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "bridge.py", "version": "1"}})
    send({"jsonrpc": "2.0", "method": "notifications/initialized"})
    if cmd == "list":
        want = sys.argv[2] if len(sys.argv) > 2 else ""
        for t in rpc("tools/list")["result"]["tools"]:
            if want and want == t["name"]:
                print(t.get("description", ""))
                print(json.dumps(t.get("inputSchema", {}), indent=1))
            elif not want:
                print(t["name"], "-", (t.get("description") or "").split("\n")[0][:110])
    elif cmd == "call":
        args = {} if sys.argv[3] == "-" else json.load(open(sys.argv[3], encoding="utf-8"))
        show(rpc("tools/call", {"name": sys.argv[2], "arguments": args}), None)
    elif cmd == "seq":
        steps = json.load(open(sys.argv[2], encoding="utf-8"))
        base = sys.argv[3] if len(sys.argv) > 3 else "."
        out = base
        os.makedirs(out, exist_ok=True)
        for tool, args in steps:
            if tool == "sleep":
                time.sleep(args)
            elif tool == "dir":
                out = os.path.join(base, args)
                os.makedirs(out, exist_ok=True)
                shot = 0
            else:
                res = rpc("tools/call", {"name": tool, "arguments": args})
                # (screenshots and input replies are long; only their pictures and errors are worth printing)
                show(res, out, tool in ("editor_screenshot", "game_manage"))

try:
    main()
finally:
    proc.kill()
