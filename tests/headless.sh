#!/bin/bash
# usage: tests/headless.sh "<url-query e.g. ?shot=world>" <out.png> [port]
# Serialised by flock, memory-capped by systemd-run, headless Chromium + SwiftShader.
# Last stdout line: JSON {errors, stats, ready}.
set -u
DIR="$(cd "$(dirname "$0")/.." && pwd)"
Q="${1:-?shot=world}"; OUT="${2:-/tmp/shot.png}"; PORT="${3:-8851}"
case "$Q" in \?*) ;; *) Q="?$Q";; esac
case "$Q" in *w=*) ;; *) Q="$Q&w=960&h=540";; esac
exec 9>/tmp/voxel-seas-headless.lock
flock 9
cd "$DIR"
python3 -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1 & SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT
sleep 0.7
PROF=$(mktemp -d /tmp/vs-prof.XXXXXX)
CHROME=$(command -v chromium || command -v google-chrome)
RUN=""
if command -v systemd-run >/dev/null 2>&1; then RUN="systemd-run --user --scope --quiet -p MemoryMax=1500M"; fi
LOG=$(mktemp /tmp/vs-log.XXXXXX)
$RUN timeout 150 "$CHROME" --headless=new --no-sandbox --disable-gpu-sandbox --use-gl=angle --use-angle=swiftshader \
  --enable-unsafe-swiftshader --ignore-gpu-blocklist --enable-webgl --window-size=960,540 --hide-scrollbars \
  --user-data-dir="$PROF" --remote-debugging-port=9333 \
  "about:blank" >"$LOG" 2>&1 &
CP=$!
# drive via CDP using python (stdlib only) to wait for ready
python3 - "$PORT" "$Q" "$OUT" <<'PY'
import sys, json, time, base64, urllib.request, socket, struct, os
port, q, out = sys.argv[1], sys.argv[2], sys.argv[3]
def get(u):
    return json.load(urllib.request.urlopen(u, timeout=3))
for _ in range(60):
    try:
        tabs = get("http://127.0.0.1:9333/json")
        if any(t["type"] == "page" for t in tabs): break
        time.sleep(0.5)
    except Exception: time.sleep(0.5)
else: print(json.dumps({"errors": ["chrome did not start"], "ready": False})); sys.exit(0)
ws_url = [t for t in tabs if t["type"] == "page"][0]["webSocketDebuggerUrl"]
# minimal websocket client
host, rest = ws_url[5:].split("/", 1)
h, p = host.split(":")
s = socket.create_connection((h, int(p)), timeout=130)
key = base64.b64encode(os.urandom(16)).decode()
s.sendall(f"GET /{rest} HTTP/1.1\r\nHost: {host}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode())
buf = b""
while b"\r\n\r\n" not in buf: buf += s.recv(4096)
buf = buf.split(b"\r\n\r\n", 1)[1]
def send(o):
    d = json.dumps(o).encode(); m = os.urandom(4); n = len(d)
    hd = b"\x81" + (bytes([0x80 | n]) if n < 126 else b"\xfe" + struct.pack(">H", n) if n < 65536 else b"\xff" + struct.pack(">Q", n))
    s.sendall(hd + m + bytes(b ^ m[i % 4] for i, b in enumerate(d)))
def recvn(n):
    global buf
    while len(buf) < n: buf += s.recv(1 << 20)
    r, buf = buf[:n], buf[n:]; return r
def recv():
    data = b""
    while True:
        b1, b2 = recvn(2); op = b1 & 15; n = b2 & 127
        if n == 126: n = struct.unpack(">H", recvn(2))[0]
        elif n == 127: n = struct.unpack(">Q", recvn(8))[0]
        data += recvn(n)
        if b1 & 0x80:
            if op == 1: return json.loads(data)
            data = b""
mid = 0
def call(method, params=None):
    global mid; mid += 1; send({"id": mid, "method": method, "params": params or {}})
    while True:
        r = recv()
        if r.get("id") == mid: return r
call("Page.enable"); call("Page.navigate", {"url": f"http://127.0.0.1:{port}/index.html{q}"})
t0 = time.time(); state = None
while time.time() - t0 < 120:
    time.sleep(1.5)
    r = call("Runtime.evaluate", {"expression": "JSON.stringify(window.__voxelseas?{ready:window.__voxelseas.ready,errors:window.__voxelseas.errors,stats:window.__voxelseas.stats}:null)", "returnByValue": True})
    v = r.get("result", {}).get("result", {}).get("value")
    if v:
        state = json.loads(v)
        if state and state["ready"]: break
r = call("Page.captureScreenshot", {"format": "png"})
open(out, "wb").write(base64.b64decode(r["result"]["data"]))
print(json.dumps(state or {"errors": ["no __voxelseas"], "ready": False}))
PY
kill $CP 2>/dev/null; pkill -f -- "--user-data-dir=$PROF" 2>/dev/null; sleep 1; rm -rf "$PROF" "$LOG"
