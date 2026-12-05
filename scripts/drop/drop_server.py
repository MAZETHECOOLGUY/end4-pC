#!/usr/bin/env python3
"""Streaming local LAN/hotspot HTTP Drop server for Quickshell sidebar.

Communicates with DropService.qml via newline-delimited JSON on stdin/stdout.
Streams uploads (PUT /api/upload) and downloads (GET /api/download/<id>) in
1 MiB chunks with Range support so KBs to multi-GB files transfer at full LAN
speed with minimal RAM usage.
"""

import argparse
import http.server
import json
import mimetypes
import os
import re
import secrets
import signal
import socket
import subprocess
import sys
import threading
import time
import urllib.parse
import uuid

CHUNK_SIZE = 1024 * 1024  # 1 MiB streaming buffer
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif", ".heic"}

stdout_lock = threading.Lock()
state_lock = threading.Lock()


def emit(event: str, **payload) -> None:
    msg = {"event": event, **payload}
    line = json.dumps(msg, ensure_ascii=False)
    with stdout_lock:
        sys.stdout.write(line + "\n")
        sys.stdout.flush()


def detect_lan_ip() -> str:
    # Fast path: UDP connect probe finds the active default-route interface IP
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.settimeout(0.5)
            s.connect(("1.1.1.1", 80))
            ip = s.getsockname()[0]
            if ip and not ip.startswith("127."):
                return ip
    except Exception:
        pass

    # Offline hotspot fallback: parse `ip -4 -j addr show`
    try:
        out = subprocess.check_output(["ip", "-4", "-j", "addr", "show"], text=True, timeout=2)
        ifaces = json.loads(out)
        preferred = []
        fallback = []
        for iface in ifaces:
            if iface.get("operstate") != "UP":
                continue
            name = iface.get("ifname", "")
            for info in iface.get("addr_info", []):
                ip = info.get("local", "")
                if not ip or ip.startswith("127.") or ip.startswith("169.254."):
                    continue
                if name.startswith(("wl", "en", "eth", "usb")):
                    preferred.append(ip)
                else:
                    fallback.append(ip)
        if preferred:
            return preferred[0]
        if fallback:
            return fallback[0]
    except Exception:
        pass

    return "127.0.0.1"


def sanitize_filename(name: str) -> str:
    name = urllib.parse.unquote(name or "").replace("\\", "/")
    name = os.path.basename(name).strip()
    name = re.sub(r"[\x00-\x1f\x7f]", "", name)
    name = name.lstrip(".")
    if not name:
        name = f"file-{int(time.time())}"
    if len(name) > 180:
        stem, ext = os.path.splitext(name)
        name = stem[: 180 - len(ext)] + ext
    return name


def unique_path(directory: str, filename: str) -> tuple[str, str]:
    stem, ext = os.path.splitext(filename)
    candidate = filename
    idx = 1
    while os.path.exists(os.path.join(directory, candidate)):
        candidate = f"{stem} ({idx}){ext}"
        idx += 1
    return candidate, os.path.join(directory, candidate)


def is_image_file(name: str, mime: str) -> bool:
    ext = os.path.splitext(name)[1].lower()
    return ext in IMAGE_EXTS or (mime or "").startswith("image/")


class DropState:
    def __init__(self, save_dir: str, port: int, token: str):
        self.save_dir = os.path.abspath(os.path.expanduser(save_dir))
        os.makedirs(self.save_dir, exist_ok=True)
        self.port = port
        self.token = token
        self.ip = detect_lan_ip()
        self.shared: list[dict] = []    # items shared Laptop -> Phone
        self.received: list[dict] = []  # items received Phone -> Laptop

    def url(self) -> str:
        return f"http://{self.ip}:{self.port}/?t={self.token}"

    def add_shared_files(self, paths: list[str]) -> list[dict]:
        added = []
        with state_lock:
            existing_paths = {it.get("path") for it in self.shared if it.get("kind") == "file"}
            for raw in paths:
                p = os.path.abspath(os.path.expanduser(raw.strip()))
                if not p or not os.path.isfile(p) or p in existing_paths:
                    continue
                name = os.path.basename(p)
                size = os.path.getsize(p)
                mime = mimetypes.guess_type(name)[0] or "application/octet-stream"
                item = {
                    "id": uuid.uuid4().hex[:12],
                    "kind": "file",
                    "name": name,
                    "path": p,
                    "size": size,
                    "mime": mime,
                    "isImage": is_image_file(name, mime),
                    "ts": int(time.time()),
                }
                self.shared.insert(0, item)
                existing_paths.add(p)
                added.append(item)
        return added

    def add_shared_text(self, text: str) -> dict | None:
        t = (text or "").strip()
        if not t:
            return None
        item = {
            "id": uuid.uuid4().hex[:12],
            "kind": "text",
            "text": t,
            "ts": int(time.time()),
        }
        with state_lock:
            self.shared.insert(0, item)
        return item

    def unshare(self, item_id: str) -> None:
        with state_lock:
            self.shared = [it for it in self.shared if it["id"] != item_id]

    def clear_shared(self) -> None:
        with state_lock:
            self.shared = []

    def add_received(self, item: dict) -> None:
        with state_lock:
            self.received.insert(0, item)

    def delete_received(self, item_id: str) -> None:
        target = None
        with state_lock:
            for it in self.received:
                if it["id"] == item_id:
                    target = it
                    break
            self.received = [it for it in self.received if it["id"] != item_id]
        if target and target.get("kind") == "file":
            p = os.path.abspath(target.get("path", ""))
            if p.startswith(self.save_dir + os.sep) and os.path.isfile(p):
                try:
                    os.remove(p)
                except OSError:
                    pass

    def get_shared_by_id(self, item_id: str) -> dict | None:
        with state_lock:
            for it in self.shared:
                if it["id"] == item_id:
                    return dict(it)
        return None

    def public_shared_list(self) -> list[dict]:
        with state_lock:
            out = []
            for it in self.shared:
                if it["kind"] == "file":
                    if not os.path.isfile(it["path"]):
                        continue
                    out.append({
                        "id": it["id"],
                        "kind": "file",
                        "name": it["name"],
                        "size": it["size"],
                        "mime": it["mime"],
                        "isImage": it["isImage"],
                        "ts": it["ts"],
                    })
                else:
                    out.append({
                        "id": it["id"],
                        "kind": "text",
                        "text": it["text"],
                        "ts": it["ts"],
                    })
            return out


MOBILE_HTML = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<meta name="theme-color" content="#121318">
<title>Drop</title>
<style>
  :root {
    --bg: #121318;
    --surface: #1b1d24;
    --surface2: #242731;
    --border: #2f3340;
    --text: #eef0f6;
    --sub: #9aa0b4;
    --accent: #8ab4f8;
    --accent-bg: rgba(138, 180, 248, 0.16);
    --ok: #81c995;
    --err: #f28b82;
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body {
    margin: 0; padding: 16px;
    font-family: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    background: var(--bg); color: var(--text);
    max-width: 580px; margin-inline: auto;
  }
  header {
    display: flex; align-items: center; justify-content: space-between;
    margin-bottom: 16px;
  }
  h1 { font-size: 22px; margin: 0; letter-spacing: -0.3px; }
  .pill {
    display: inline-flex; align-items: center; gap: 6px;
    padding: 5px 11px; border-radius: 999px;
    background: var(--surface); border: 1px solid var(--border);
    font-size: 12px; color: var(--ok);
  }
  .dot { width: 8px; height: 8px; border-radius: 50%; background: var(--ok); }
  .card {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 18px; padding: 14px; margin-bottom: 14px;
  }
  .section-title {
    font-size: 12px; font-weight: 600; text-transform: uppercase;
    letter-spacing: 0.6px; color: var(--sub); margin: 0 0 10px 2px;
  }
  .upload-btn {
    width: 100%; padding: 20px 14px; border-radius: 14px;
    border: 2px dashed var(--border); background: var(--surface2);
    color: var(--text); font-size: 16px; font-weight: 600;
    cursor: pointer; display: flex; flex-direction: column;
    align-items: center; gap: 6px; transition: border-color .15s, background .15s;
  }
  .upload-btn:active, .upload-btn.drag { border-color: var(--accent); background: var(--accent-bg); }
  .upload-sub { font-size: 12px; font-weight: 400; color: var(--sub); }
  .progress-wrap { margin-top: 12px; display: none; }
  .progress-wrap.show { display: block; }
  .progress-meta {
    display: flex; justify-content: space-between; align-items: center;
    font-size: 12px; color: var(--sub); margin-bottom: 6px; gap: 8px;
  }
  .progress-name { color: var(--text); font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .bar-bg { height: 8px; background: var(--surface2); border-radius: 999px; overflow: hidden; }
  .bar-fill { height: 100%; width: 0%; background: var(--accent); border-radius: 999px; transition: width .12s linear; }
  .cancel-btn {
    margin-top: 8px; padding: 6px 12px; border-radius: 999px;
    border: 1px solid var(--border); background: transparent; color: var(--err);
    font-size: 12px; cursor: pointer;
  }
  .text-row { display: flex; gap: 8px; margin-top: 12px; }
  input[type="text"] {
    flex: 1; padding: 11px 13px; border-radius: 12px;
    border: 1px solid var(--border); background: var(--surface2);
    color: var(--text); font-size: 14px; outline: none;
  }
  input[type="text"]:focus { border-color: var(--accent); }
  .btn {
    padding: 10px 16px; border-radius: 12px; border: none;
    background: var(--accent); color: #0e1420; font-weight: 600;
    font-size: 14px; cursor: pointer; white-space: nowrap;
  }
  .btn.secondary {
    background: var(--surface2); color: var(--text); border: 1px solid var(--border);
  }
  .list { display: flex; flex-direction: column; gap: 8px; }
  .item {
    display: flex; align-items: center; gap: 10px;
    padding: 10px; border-radius: 14px; background: var(--surface2);
  }
  .thumb {
    width: 48px; height: 48px; border-radius: 10px; object-fit: cover;
    background: var(--bg); flex-shrink: 0;
  }
  .icon-box {
    width: 48px; height: 48px; border-radius: 10px;
    background: var(--accent-bg); color: var(--accent);
    display: flex; align-items: center; justify-content: center;
    font-weight: 700; font-size: 12px; flex-shrink: 0;
  }
  .item-info { flex: 1; min-width: 0; }
  .item-name {
    font-size: 14px; font-weight: 500; color: var(--text);
    overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
  }
  .item-text {
    font-size: 13px; color: var(--text); word-break: break-word;
    white-space: pre-wrap; max-height: 90px; overflow: hidden;
  }
  .item-sub { font-size: 12px; color: var(--sub); margin-top: 2px; }
  .empty { text-align: center; padding: 18px 8px; color: var(--sub); font-size: 13px; }
  .toast {
    position: fixed; left: 50%; bottom: 20px; transform: translateX(-50%) translateY(20px);
    background: var(--accent); color: #0e1420; padding: 8px 16px;
    border-radius: 999px; font-size: 13px; font-weight: 600;
    opacity: 0; pointer-events: none; transition: opacity .18s, transform .18s;
  }
  .toast.show { opacity: 1; transform: translateX(-50%) translateY(0); }
</style>
</head>
<body>
  <header>
    <h1>Drop</h1>
    <div class="pill"><span class="dot"></span><span id="hostLabel">Connected</span></div>
  </header>

  <div class="card">
    <div class="section-title">Send to Laptop</div>
    <input id="fileInput" type="file" multiple hidden>
    <button id="uploadBtn" class="upload-btn" type="button">
      <span>Tap to select photos, videos, or files</span>
      <span class="upload-sub">Supports KBs to multi-GBs at full LAN speed</span>
    </button>

    <div id="progressWrap" class="progress-wrap">
      <div class="progress-meta">
        <span id="progressName" class="progress-name"></span>
        <span id="progressStats">0%</span>
      </div>
      <div class="bar-bg"><div id="barFill" class="bar-fill"></div></div>
      <button id="cancelBtn" class="cancel-btn" type="button">Cancel upload</button>
    </div>

    <div class="text-row">
      <input id="textInput" type="text" placeholder="Send a link or text note...">
      <button id="sendTextBtn" class="btn" type="button">Send</button>
    </div>
  </div>

  <div class="card">
    <div class="section-title">From Laptop</div>
    <div id="sharedList" class="list">
      <div class="empty">Nothing shared from laptop yet</div>
    </div>
  </div>

  <div id="toast" class="toast"></div>

<script>
const params = new URLSearchParams(location.search);
const TOKEN = params.get("t") || "";
const fileInput = document.getElementById("fileInput");
const uploadBtn = document.getElementById("uploadBtn");
const progressWrap = document.getElementById("progressWrap");
const progressName = document.getElementById("progressName");
const progressStats = document.getElementById("progressStats");
const barFill = document.getElementById("barFill");
const cancelBtn = document.getElementById("cancelBtn");
const textInput = document.getElementById("textInput");
const sendTextBtn = document.getElementById("sendTextBtn");
const sharedList = document.getElementById("sharedList");
const toastEl = document.getElementById("toast");

let activeXhr = null;
let uploadQueue = [];
let uploading = false;
let lastRenderedJson = "";

function showToast(msg) {
  toastEl.textContent = msg;
  toastEl.classList.add("show");
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => toastEl.classList.remove("show"), 1800);
}

function fmtBytes(b) {
  if (b < 1024) return b + " B";
  if (b < 1024 * 1024) return (b / 1024).toFixed(1) + " KB";
  if (b < 1024 * 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MB";
  return (b / (1024 * 1024 * 1024)).toFixed(2) + " GB";
}

uploadBtn.addEventListener("click", () => fileInput.click());
uploadBtn.addEventListener("dragover", e => { e.preventDefault(); uploadBtn.classList.add("drag"); });
uploadBtn.addEventListener("dragleave", () => uploadBtn.classList.remove("drag"));
uploadBtn.addEventListener("drop", e => {
  e.preventDefault();
  uploadBtn.classList.remove("drag");
  if (e.dataTransfer.files.length) enqueueFiles(e.dataTransfer.files);
});
fileInput.addEventListener("change", () => {
  if (fileInput.files.length) enqueueFiles(fileInput.files);
  fileInput.value = "";
});

function enqueueFiles(files) {
  for (const f of files) uploadQueue.push(f);
  if (!uploading) processNextUpload();
}

function processNextUpload() {
  if (uploadQueue.length === 0) {
    uploading = false;
    progressWrap.classList.remove("show");
    return;
  }
  uploading = true;
  const file = uploadQueue.shift();
  const remaining = uploadQueue.length;
  progressWrap.classList.add("show");
  progressName.textContent = remaining > 0 ? `${file.name} (+${remaining} queued)` : file.name;
  barFill.style.width = "0%";
  progressStats.textContent = `0% · ${fmtBytes(file.size)}`;

  const xhr = new XMLHttpRequest();
  activeXhr = xhr;
  const startTime = performance.now();
  const url = `/api/upload?t=${encodeURIComponent(TOKEN)}&name=${encodeURIComponent(file.name)}`;

  xhr.open("PUT", url);
  xhr.setRequestHeader("Content-Type", file.type || "application/octet-stream");
  xhr.upload.onprogress = e => {
    if (!e.lengthComputable) return;
    const pct = Math.min(100, Math.round((e.loaded / e.total) * 100));
    const elapsed = Math.max(0.1, (performance.now() - startTime) / 1000);
    const speed = e.loaded / elapsed;
    barFill.style.width = pct + "%";
    progressStats.textContent = `${pct}% · ${fmtBytes(e.loaded)} / ${fmtBytes(e.total)} · ${fmtBytes(speed)}/s`;
  };
  xhr.onload = () => {
    activeXhr = null;
    if (xhr.status >= 200 && xhr.status < 300) {
      showToast("Sent " + file.name);
    } else {
      showToast("Upload failed (" + xhr.status + ")");
    }
    processNextUpload();
  };
  xhr.onerror = () => {
    activeXhr = null;
    showToast("Network error during upload");
    processNextUpload();
  };
  xhr.onabort = () => {
    activeXhr = null;
    uploadQueue = [];
    uploading = false;
    progressWrap.classList.remove("show");
    showToast("Upload cancelled");
  };
  xhr.send(file);
}

cancelBtn.addEventListener("click", () => { if (activeXhr) activeXhr.abort(); });

async function sendText() {
  const txt = textInput.value.trim();
  if (!txt) return;
  try {
    const res = await fetch(`/api/text?t=${encodeURIComponent(TOKEN)}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ text: txt })
    });
    if (res.ok) {
      textInput.value = "";
      showToast("Text sent");
    } else {
      showToast("Failed to send text");
    }
  } catch {
    showToast("Network error");
  }
}

sendTextBtn.addEventListener("click", sendText);
textInput.addEventListener("keydown", e => { if (e.key === "Enter") sendText(); });

function renderShared(items) {
  const serialized = JSON.stringify(items);
  if (serialized === lastRenderedJson) return;
  lastRenderedJson = serialized;

  if (!items || items.length === 0) {
    sharedList.innerHTML = '<div class="empty">Nothing shared from laptop yet</div>';
    return;
  }

  sharedList.innerHTML = "";
  for (const it of items) {
    const row = document.createElement("div");
    row.className = "item";

    if (it.kind === "file") {
      if (it.isImage) {
        const img = document.createElement("img");
        img.className = "thumb";
        img.loading = "lazy";
        img.src = `/api/thumb/${encodeURIComponent(it.id)}?t=${encodeURIComponent(TOKEN)}`;
        row.appendChild(img);
      } else {
        const ext = (it.name.split(".").pop() || "FILE").slice(0, 4).toUpperCase();
        const box = document.createElement("div");
        box.className = "icon-box";
        box.textContent = ext;
        row.appendChild(box);
      }

      const info = document.createElement("div");
      info.className = "item-info";
      const nm = document.createElement("div");
      nm.className = "item-name";
      nm.textContent = it.name;
      const sub = document.createElement("div");
      sub.className = "item-sub";
      sub.textContent = fmtBytes(it.size);
      info.appendChild(nm);
      info.appendChild(sub);
      row.appendChild(info);

      const dl = document.createElement("a");
      dl.className = "btn";
      dl.textContent = "Save";
      dl.href = `/api/download/${encodeURIComponent(it.id)}?t=${encodeURIComponent(TOKEN)}`;
      dl.setAttribute("download", it.name);
      row.appendChild(dl);
    } else {
      const box = document.createElement("div");
      box.className = "icon-box";
      box.textContent = "TXT";
      row.appendChild(box);

      const info = document.createElement("div");
      info.className = "item-info";
      const txt = document.createElement("div");
      txt.className = "item-text";
      txt.textContent = it.text;
      info.appendChild(txt);
      row.appendChild(info);

      const cp = document.createElement("button");
      cp.className = "btn secondary";
      cp.type = "button";
      cp.textContent = "Copy";
      cp.onclick = async () => {
        try {
          await navigator.clipboard.writeText(it.text);
          showToast("Copied");
        } catch {
          const ta = document.createElement("textarea");
          ta.value = it.text;
          document.body.appendChild(ta);
          ta.select();
          document.execCommand("copy");
          ta.remove();
          showToast("Copied");
        }
      };
      row.appendChild(cp);
    }
    sharedList.appendChild(row);
  }
}

async function pollState() {
  try {
    const res = await fetch(`/api/state?t=${encodeURIComponent(TOKEN)}`);
    if (res.ok) {
      const data = await res.json();
      renderShared(data.shared || []);
    }
  } catch {}
}

pollState();
setInterval(pollState, 1500);
</script>
</body>
</html>
"""


def make_handler(state: DropState):
    class DropHandler(http.server.BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt, *args):
            # Keep stdout reserved strictly for JSON IPC
            pass

        def _parsed(self):
            parsed = urllib.parse.urlsplit(self.path)
            qs = urllib.parse.parse_qs(parsed.query)
            return parsed.path, qs

        def _authorized(self, qs: dict) -> bool:
            tok = (qs.get("t") or [""])[0] or self.headers.get("X-Drop-Token", "")
            return secrets.compare_digest(tok, state.token)

        def _send_json(self, code: int, obj: dict) -> None:
            body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def _send_error_text(self, code: int, message: str) -> None:
            body = message.encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            path, qs = self._parsed()
            if not self._authorized(qs):
                self._send_error_text(403, "Forbidden: scan the QR code from your laptop.")
                return

            if path == "/" or path == "":
                body = MOBILE_HTML.encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-store")
                self.end_headers()
                self.wfile.write(body)
                return

            if path == "/api/state":
                self._send_json(200, {"shared": state.public_shared_list()})
                return

            if path.startswith("/api/download/"):
                item_id = urllib.parse.unquote(path[len("/api/download/"):])
                self._serve_file(item_id, inline=False)
                return

            if path.startswith("/api/thumb/"):
                item_id = urllib.parse.unquote(path[len("/api/thumb/"):])
                self._serve_file(item_id, inline=True)
                return

            self._send_error_text(404, "Not found")

        def _serve_file(self, item_id: str, inline: bool) -> None:
            item = state.get_shared_by_id(item_id)
            if not item or item.get("kind") != "file" or not os.path.isfile(item["path"]):
                self._send_error_text(404, "File not found")
                return

            filepath = item["path"]
            total_size = os.path.getsize(filepath)
            mime = item.get("mime") or "application/octet-stream"
            start = 0
            end = total_size - 1
            status = 200

            range_hdr = self.headers.get("Range")
            if range_hdr and total_size > 0:
                m = re.match(r"bytes=(\d*)-(\d*)", range_hdr.strip())
                if m:
                    s_str, e_str = m.group(1), m.group(2)
                    if s_str:
                        start = int(s_str)
                        end = int(e_str) if e_str else total_size - 1
                    elif e_str:
                        suffix = int(e_str)
                        start = max(0, total_size - suffix)
                        end = total_size - 1
                    if start >= total_size or start > end:
                        self.send_response(416)
                        self.send_header("Content-Range", f"bytes */{total_size}")
                        self.send_header("Content-Length", "0")
                        self.end_headers()
                        return
                    end = min(end, total_size - 1)
                    status = 206

            length = max(0, end - start + 1) if total_size > 0 else 0
            self.send_response(status)
            self.send_header("Content-Type", mime)
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Content-Length", str(length))
            if status == 206:
                self.send_header("Content-Range", f"bytes {start}-{end}/{total_size}")
            if inline:
                self.send_header("Cache-Control", "private, max-age=3600")
            else:
                quoted = urllib.parse.quote(item["name"])
                ascii_name = re.sub(r"[^A-Za-z0-9._ -]", "_", item["name"])
                self.send_header(
                    "Content-Disposition",
                    f'attachment; filename="{ascii_name}"; filename*=UTF-8\'\'{quoted}',
                )
            self.end_headers()

            if length == 0:
                return

            try:
                with open(filepath, "rb") as fh:
                    fh.seek(start)
                    remaining = length
                    while remaining > 0:
                        buf = fh.read(min(CHUNK_SIZE, remaining))
                        if not buf:
                            break
                        self.wfile.write(buf)
                        remaining -= len(buf)
            except (BrokenPipeError, ConnectionResetError, OSError):
                pass

        def do_PUT(self):
            path, qs = self._parsed()
            if not self._authorized(qs):
                self._send_error_text(403, "Forbidden")
                return

            if path != "/api/upload":
                self._send_error_text(404, "Not found")
                return

            raw_name = (qs.get("name") or [""])[0] or self.headers.get("X-File-Name", "")
            safe_name = sanitize_filename(raw_name)
            try:
                total = int(self.headers.get("Content-Length", "-1"))
            except ValueError:
                total = -1
            if total < 0:
                self._send_error_text(411, "Content-Length required")
                return

            os.makedirs(state.save_dir, exist_ok=True)
            transfer_id = uuid.uuid4().hex[:12]
            part_path = os.path.join(state.save_dir, f".{safe_name}.{transfer_id}.part")

            received = 0
            start_ts = time.monotonic()
            last_emit = 0.0

            try:
                with open(part_path, "wb") as out:
                    while received < total:
                        to_read = min(CHUNK_SIZE, total - received)
                        chunk = self.rfile.read(to_read)
                        if not chunk:
                            raise ConnectionError("Unexpected EOF during upload")
                        out.write(chunk)
                        received += len(chunk)
                        now = time.monotonic()
                        if now - last_emit >= 0.25 or received == total:
                            elapsed = max(0.05, now - start_ts)
                            emit(
                                "upload_progress",
                                id=transfer_id,
                                name=safe_name,
                                received=received,
                                total=total,
                                speedBps=int(received / elapsed),
                            )
                            last_emit = now

                final_name, final_path = unique_path(state.save_dir, safe_name)
                os.replace(part_path, final_path)
            except Exception as exc:
                try:
                    if os.path.exists(part_path):
                        os.remove(part_path)
                except OSError:
                    pass
                emit("upload_error", id=transfer_id, name=safe_name, error=str(exc))
                try:
                    self._send_error_text(500, "Upload aborted")
                except OSError:
                    pass
                return

            mime = mimetypes.guess_type(final_name)[0] or "application/octet-stream"
            item = {
                "id": transfer_id,
                "kind": "file",
                "name": final_name,
                "path": final_path,
                "size": received,
                "mime": mime,
                "isImage": is_image_file(final_name, mime),
                "ts": int(time.time()),
            }
            state.add_received(item)
            emit("received", item=item)
            self._send_json(200, {"ok": True, "item": item})

        def do_POST(self):
            path, qs = self._parsed()
            if not self._authorized(qs):
                self._send_error_text(403, "Forbidden")
                return

            if path != "/api/text":
                self._send_error_text(404, "Not found")
                return

            try:
                length = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                length = 0
            if length <= 0 or length > 256 * 1024:
                self._send_error_text(400, "Invalid text payload")
                return

            raw = self.rfile.read(length)
            try:
                payload = json.loads(raw.decode("utf-8"))
                text = str(payload.get("text", "")).strip()
            except Exception:
                self._send_error_text(400, "Invalid JSON")
                return

            if not text:
                self._send_error_text(400, "Empty text")
                return

            item = {
                "id": uuid.uuid4().hex[:12],
                "kind": "text",
                "text": text,
                "ts": int(time.time()),
            }
            state.add_received(item)
            emit("received", item=item)
            self._send_json(200, {"ok": True, "item": item})

    return DropHandler


class ReusableThreadingHTTPServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True


def stdin_command_loop(state: DropState, httpd: ReusableThreadingHTTPServer) -> None:
    try:
        for raw in sys.stdin:
            line = raw.strip()
            if not line:
                continue
            try:
                msg = json.loads(line)
            except Exception:
                continue
            cmd = msg.get("cmd")
            if cmd == "share_files":
                paths = msg.get("paths") or []
                state.add_shared_files(paths)
                emit("shared_updated", items=state.public_shared_list())
            elif cmd == "send_text":
                state.add_shared_text(msg.get("text", ""))
                emit("shared_updated", items=state.public_shared_list())
            elif cmd == "unshare":
                state.unshare(str(msg.get("id", "")))
                emit("shared_updated", items=state.public_shared_list())
            elif cmd == "clear_shared":
                state.clear_shared()
                emit("shared_updated", items=state.public_shared_list())
            elif cmd == "delete_received":
                state.delete_received(str(msg.get("id", "")))
            elif cmd == "refresh_ip":
                state.ip = detect_lan_ip()
                emit("ready", ip=state.ip, port=state.port, token=state.token, url=state.url())
    finally:
        # Stdin closed -> parent exited, shut down cleanly
        threading.Thread(target=httpd.shutdown, daemon=True).start()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--dir", required=True)
    args = parser.parse_args()

    token = secrets.token_urlsafe(8)
    state = DropState(save_dir=args.dir, port=args.port, token=token)

    try:
        httpd = ReusableThreadingHTTPServer(("0.0.0.0", args.port), make_handler(state))
    except OSError as exc:
        emit("error", message=f"Could not bind port {args.port}: {exc}")
        sys.exit(1)

    state.port = httpd.server_address[1]

    def _handle_signal(signum, frame):
        threading.Thread(target=httpd.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _handle_signal)
    signal.signal(signal.SIGINT, _handle_signal)

    threading.Thread(target=stdin_command_loop, args=(state, httpd), daemon=True).start()
    emit("ready", ip=state.ip, port=state.port, token=state.token, url=state.url())

    try:
        httpd.serve_forever(poll_interval=0.25)
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()
