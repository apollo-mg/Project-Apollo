#!/usr/bin/env python3
"""Logging relay between one argus arm's Hermes and the model server (data/receipts/harness-bash/).

Every request passes through unchanged and every response streams back unchanged. For each chat completion it appends one
record to OUT/requests.jsonl: the item id the runner is on (read from OUT/current_item, written by the runner before each
episode), message count, system-prompt sha256 and length, the tool names offered, request bytes, and from the response the
usage / timings (prompt and completion tokens) plus the characters of reasoning and of content streamed back. Each distinct
system prompt and tools list is saved once as OUT/system_<sha12>.txt and OUT/tools_<sha12>.json, so the rendered prompt and
tool menu of each arm can be committed and diffed.

Usage: llm_proxy.py LISTEN_PORT UPSTREAM_BASE OUT_DIR      e.g. llm_proxy.py 8093 http://127.0.0.1:18195 runs/x/proxy_FULL
"""
import hashlib, http.client, json, sys, threading, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PORT, UP, OUT = int(sys.argv[1]), urllib.parse.urlsplit(sys.argv[2]), Path(sys.argv[3])
OUT.mkdir(parents=True, exist_ok=True)
LOCK = threading.Lock()


def sha(b):
    return hashlib.sha256(b if isinstance(b, bytes) else b.encode()).hexdigest()


def save_once(name, data):
    p = OUT / name
    if not p.exists():
        p.write_text(data)


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"          # close-delimited replies: simplest correct streaming relay

    def log_message(self, *a):
        pass

    def _relay(self, method):
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n) if n else None
        rec = None
        if method == "POST" and self.path.rstrip("/").endswith("/chat/completions") and body:
            try:
                req = json.loads(body)
                msgs = req.get("messages") or []
                sysm = "\n\n".join(m.get("content") if isinstance(m.get("content"), str) else json.dumps(m.get("content"))
                                   for m in msgs if m.get("role") == "system")
                tools = req.get("tools") or []
                tj = json.dumps(tools, sort_keys=True)
                s_sha, t_sha = sha(sysm)[:12], sha(tj)[:12]
                save_once(f"system_{s_sha}.txt", sysm)
                save_once(f"tools_{t_sha}.json", json.dumps(tools, indent=1, sort_keys=True))
                try:
                    item = (OUT / "current_item").read_text().strip()
                except OSError:
                    item = None
                rec = {"t": round(time.time(), 3), "item": item, "n_messages": len(msgs), "system_sha": s_sha,
                       "system_chars": len(sysm), "tools_sha": t_sha,
                       "tools": [t.get("function", {}).get("name") for t in tools], "request_bytes": len(body),
                       "stream": bool(req.get("stream")),
                       "extra": {k: v for k, v in req.items() if k not in ("messages", "tools") and len(json.dumps(v)) < 300}}
            except Exception as e:                     # never let logging break the relay
                rec = {"t": round(time.time(), 3), "parse_error": repr(e)[:200]}
        hdrs = {k: v for k, v in self.headers.items() if k.lower() not in ("host", "content-length", "connection")}
        if body is not None:
            hdrs["Content-Length"] = str(len(body))
        c = http.client.HTTPConnection(UP.hostname, UP.port, timeout=7200)
        t0 = time.time()
        try:
            c.request(method, self.path, body=body, headers=hdrs)
            r = c.getresponse()
        except Exception as e:
            self.send_error(502, f"upstream: {e!r}"[:200])
            if rec is not None:
                rec["upstream_error"] = repr(e)[:200]
                self._write(rec)
            return
        self.send_response(r.status)
        for k, v in r.getheaders():
            if k.lower() not in ("transfer-encoding", "content-length", "connection"):
                self.send_header(k, v)
        self.send_header("Connection", "close")
        self.end_headers()
        usage = timings = None; rchars = cchars = 0; buf = b""; whole = b""
        while True:
            chunk = r.read1(65536)
            if not chunk:
                break
            try:
                self.wfile.write(chunk); self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                break
            if rec is None:
                continue
            if rec.get("stream"):
                buf += chunk
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    if line.startswith(b"data: ") and line[6:].strip() not in (b"", b"[DONE]"):
                        try:
                            d = json.loads(line[6:])
                        except Exception:
                            continue
                        usage = d.get("usage") or usage; timings = d.get("timings") or timings
                        for ch in d.get("choices") or []:
                            dl = ch.get("delta") or {}
                            rchars += len(dl.get("reasoning_content") or ""); cchars += len(dl.get("content") or "")
            else:
                whole += chunk
        c.close()
        if rec is not None:
            if not rec.get("stream") and whole:
                try:
                    d = json.loads(whole)
                    usage, timings = d.get("usage"), d.get("timings")
                    m = (d.get("choices") or [{}])[0].get("message") or {}
                    rchars, cchars = len(m.get("reasoning_content") or ""), len(m.get("content") or "")
                except Exception:
                    pass
            rec.update({"status": r.status, "secs": round(time.time() - t0, 2), "usage": usage,
                        "prompt_n": (timings or {}).get("prompt_n"), "predicted_n": (timings or {}).get("predicted_n"),
                        "reasoning_chars": rchars, "content_chars": cchars})
            self._write(rec)

    def _write(self, rec):
        with LOCK, open(OUT / "requests.jsonl", "a") as f:
            f.write(json.dumps(rec) + "\n"); f.flush()

    def do_GET(self):
        self._relay("GET")

    def do_POST(self):
        self._relay("POST")


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
