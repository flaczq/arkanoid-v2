import base64
import glob
import json
import mimetypes
import os
import re
import sys
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlparse

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(BASE_DIR, "..", ".."))
PROTOTYPES_DIR = os.path.join(PROJECT_ROOT, "assets", "prototypes")
SCREENSHOTS_DIR = os.path.join(BASE_DIR, "screenshots")
REFS_DIR = os.path.join(BASE_DIR, "refs")
AGENTS_DIR = os.path.join(BASE_DIR, "agents")
FEEDBACK_DIR = os.path.join(BASE_DIR, "feedback")
FEEDBACK_INDEX = os.path.join(FEEDBACK_DIR, "index.json")
INDEX_PATH = os.path.join(BASE_DIR, "index.html")

STYLE_LABELS = {
    "v1_cel2d": "W1 • Cel-Shading",
    "v5_paper": "W5 • Gwasz",
    "s1_plank": "S1 • Deska",
    "godot": "Godot",
}


def _safe_load_json(path: str):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return None


def _atomic_write_json(path: str, data) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    tmp_path = f"{path}.{os.getpid()}.tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    os.replace(tmp_path, path)


def _safe_id(s: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9_-]", "_", str(s or "").strip())
    return (cleaned[:80] or "item")


def _parse_version(val) -> int:
    if isinstance(val, int) and not isinstance(val, bool):
        return val
    s = str(val or "").strip().lstrip("vV")
    try:
        return int(s)
    except ValueError:
        return 1


def _parse_int(val, default: int = 99) -> int:
    try:
        return int(val)
    except Exception:
        return default


def _file_mtime_url(prefix: str, root_dir: str, rel_path: str) -> str:
    if not rel_path:
        return ""
    clean = rel_path.lstrip("/\\").replace("\\", "/")
    abs_path = os.path.abspath(os.path.join(root_dir, clean))
    try:
        mtime = int(os.path.getmtime(abs_path) * 1000)
    except OSError:
        mtime = 0
    return f"{prefix}{clean}?v={mtime}"


def _normalize_proto_item(item: dict) -> dict:
    raw_file = str(item.get("file") or item.get("diffuse") or "").strip()
    out = dict(item)
    sid = str(out.get("style_id", "")).strip()
    if raw_file and "/" not in raw_file and "\\" not in raw_file and sid:
        if os.path.exists(os.path.join(PROTOTYPES_DIR, sid, raw_file)):
            raw_file = f"{sid}/{raw_file}"
    out["file"] = raw_file
    out["version"] = _parse_version(item.get("version", 1))
    if not str(out.get("id") or "").strip():
        role = str(out.get("role", "asset")).upper()
        prefix = sid.upper() if sid else "ASSET"
        out["id"] = f"{prefix}-{role}-V{out['version']}"
    out["style_label"] = STYLE_LABELS.get(sid, sid)
    out["url"] = _file_mtime_url("/prototypes/", PROTOTYPES_DIR, raw_file) if raw_file else ""
    return out


def _load_all_manifests() -> list[dict]:
    items: list[dict] = []
    pattern = os.path.join(PROTOTYPES_DIR, "*", "manifest.json")
    for mpath in sorted(glob.glob(pattern)):
        raw = _safe_load_json(mpath)
        if raw is None:
            continue
        style_folder = os.path.basename(os.path.dirname(mpath))
        entries = []
        if isinstance(raw, list):
            entries = raw
        elif isinstance(raw, dict):
            for key in ("models", "assets", "entries", "items"):
                if isinstance(raw.get(key), list):
                    entries = raw[key]
                    break
        for entry in entries:
            if not isinstance(entry, dict):
                continue
            if not entry.get("style_id"):
                entry = dict(entry)
                entry["style_id"] = style_folder
            items.append(_normalize_proto_item(entry))
    return items


def _sort_proto_key(item: dict):
    kind = str(item.get("kind", "sprite"))
    kind_rank = 0 if kind == "mockup" else (1 if kind == "scale_check" else 2)
    return (
        str(item.get("style_id", "")),
        kind_rank,
        str(item.get("role", "")),
        -_parse_version(item.get("version", 1)),
        str(item.get("id", "")),
    )


def _load_feedback_map() -> dict:
    raw = _safe_load_json(FEEDBACK_INDEX)
    if not isinstance(raw, dict):
        return {}
    out: dict = {}
    for k, v in raw.items():
        if not isinstance(v, dict):
            continue
        entry = dict(v)
        ov = entry.get("overlay_file", "")
        mg = entry.get("merged_file", "")
        entry["overlay_url"] = (
            _file_mtime_url("/feedback/", FEEDBACK_DIR, ov)
            if ov and os.path.isfile(os.path.join(FEEDBACK_DIR, ov))
            else ""
        )
        entry["merged_url"] = (
            _file_mtime_url("/feedback/", FEEDBACK_DIR, mg)
            if mg and os.path.isfile(os.path.join(FEEDBACK_DIR, mg))
            else ""
        )
        out[k] = entry
    return out


def load_merged_state() -> dict:
    all_protos = _load_all_manifests()
    by_style: dict[str, list[dict]] = {}
    for p in all_protos:
        sid = str(p.get("style_id", ""))
        by_style.setdefault(sid, []).append(p)

    for sid in by_style:
        by_style[sid].sort(key=_sort_proto_key)

    agents: list[dict] = []
    gallery: list[dict] = []
    seen_ids: set[str] = set()

    if os.path.isdir(AGENTS_DIR):
        for apath in sorted(glob.glob(os.path.join(AGENTS_DIR, "*.json"))):
            raw = _safe_load_json(apath)
            if not isinstance(raw, dict):
                continue
            agent = dict(raw)
            sid = str(agent.get("style_id", "") or "")
            merged_images: list[dict] = []

            raw_imgs = agent.get("images")
            if isinstance(raw_imgs, list):
                for img in raw_imgs:
                    if not isinstance(img, dict):
                        continue
                    c = dict(img)
                    if not c.get("style_id"):
                        c["style_id"] = "godot" if agent.get("id") == "godot_cleanup" else sid
                    c["style_label"] = STYLE_LABELS.get(c["style_id"], c["style_id"])
                    if c.get("url"):
                        u = str(c["url"])
                        if u.startswith("/screenshots/"):
                            rel = u[len("/screenshots/"):].split("?")[0]
                            c["url"] = _file_mtime_url("/screenshots/", SCREENSHOTS_DIR, rel)
                        elif u.startswith("/prototypes/"):
                            rel = u[len("/prototypes/"):].split("?")[0]
                            c["url"] = _file_mtime_url("/prototypes/", PROTOTYPES_DIR, rel)
                    elif c.get("file"):
                        f = str(c["file"])
                        if "/" not in f and os.path.isfile(os.path.join(SCREENSHOTS_DIR, f)):
                            c["url"] = _file_mtime_url("/screenshots/", SCREENSHOTS_DIR, f)
                        else:
                            c["url"] = _file_mtime_url("/prototypes/", PROTOTYPES_DIR, f)
                    merged_images.append(c)
                    gid = str(c.get("id", ""))
                    if gid and gid not in seen_ids:
                        seen_ids.add(gid)
                        gallery.append(c)

            if sid and sid in by_style:
                merged_images.extend(by_style[sid])

            agent["images"] = merged_images
            agents.append(agent)

    agents.sort(key=lambda a: (_parse_int(a.get("order", 99), 99), str(a.get("id", ""))))

    for p in sorted(all_protos, key=_sort_proto_key):
        gid = str(p.get("id", ""))
        if gid and gid in seen_ids:
            continue
        if gid:
            seen_ids.add(gid)
        gallery.append(p)

    refs: list[dict] = []
    if os.path.isdir(REFS_DIR):
        for fname in sorted(os.listdir(REFS_DIR)):
            fpath = os.path.join(REFS_DIR, fname)
            if os.path.isfile(fpath) and os.path.splitext(fname)[1].lower() in (".png", ".jpg", ".jpeg", ".webp"):
                refs.append({
                    "name": fname,
                    "url": _file_mtime_url("/refs/", REFS_DIR, fname),
                })

    archive_s1 = by_style.get("s1_plank", [])
    feedback = _load_feedback_map()

    return {
        "updated_at": datetime.now().strftime("%H:%M:%S"),
        "agents": agents,
        "gallery": gallery,
        "feedback": feedback,
        "refs": refs,
        "archive_s1": archive_s1,
    }


def safe_join(root_dir: str, rel_path: str) -> str | None:
    rel_clean = unquote(rel_path).lstrip("/\\")
    target = os.path.abspath(os.path.join(root_dir, rel_clean))
    root_abs = os.path.abspath(root_dir)
    try:
        if os.path.commonpath([root_abs, target]) != root_abs:
            return None
    except ValueError:
        return None
    return target


def _save_data_url_png(data_url: str, out_path: str) -> bool:
    prefix = "data:image/png;base64,"
    if not isinstance(data_url, str) or not data_url.startswith(prefix):
        return False
    b64_part = data_url[len(prefix):]
    raw_bytes = base64.b64decode(b64_part)
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    tmp_path = f"{out_path}.{os.getpid()}.tmp"
    with open(tmp_path, "wb") as f:
        f.write(raw_bytes)
    os.replace(tmp_path, out_path)
    return True


class DashboardHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:
        return

    def _send_bytes(self, code: int, content: bytes, content_type: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(content)))
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        self.end_headers()
        self.wfile.write(content)

    def _serve_dir(self, prefix: str, root_dir: str, path: str) -> None:
        rel = path[len(prefix):]
        target = safe_join(root_dir, rel)
        if target and os.path.isfile(target):
            ctype, _ = mimetypes.guess_type(target)
            with open(target, "rb") as f:
                self._send_bytes(200, f.read(), ctype or "application/octet-stream")
            return
        self._send_bytes(404, b"Not found", "text/plain; charset=utf-8")

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path

        if path == "/" or path == "/index.html":
            if not os.path.isfile(INDEX_PATH):
                self._send_bytes(404, b"index.html not found", "text/plain; charset=utf-8")
                return
            with open(INDEX_PATH, "rb") as f:
                self._send_bytes(200, f.read(), "text/html; charset=utf-8")
            return

        if path == "/api/state":
            try:
                payload = json.dumps(load_merged_state(), ensure_ascii=False, indent=2).encode("utf-8")
                self._send_bytes(200, payload, "application/json; charset=utf-8")
            except Exception as exc:
                err_payload = json.dumps({"error": str(exc)}, ensure_ascii=False).encode("utf-8")
                self._send_bytes(500, err_payload, "application/json; charset=utf-8")
            return

        if path.startswith("/prototypes/"):
            self._serve_dir("/prototypes/", PROTOTYPES_DIR, path)
            return

        if path.startswith("/screenshots/"):
            self._serve_dir("/screenshots/", SCREENSHOTS_DIR, path)
            return

        if path.startswith("/refs/"):
            self._serve_dir("/refs/", REFS_DIR, path)
            return

        if path.startswith("/feedback/"):
            self._serve_dir("/feedback/", FEEDBACK_DIR, path)
            return

        self._send_bytes(404, b"Not found", "text/plain; charset=utf-8")

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path != "/api/feedback":
            self._send_bytes(404, b"Not found", "text/plain; charset=utf-8")
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            raw_body = self.rfile.read(length)
            body = json.loads(raw_body.decode("utf-8"))
            if not isinstance(body, dict):
                raise ValueError("Invalid JSON body")

            item_id = str(body.get("id", "")).strip()
            if not item_id:
                raise ValueError("Missing id")

            sid_safe = _safe_id(item_id)
            os.makedirs(FEEDBACK_DIR, exist_ok=True)
            db = _safe_load_json(FEEDBACK_INDEX)
            if not isinstance(db, dict):
                db = {}

            prev = db.get(item_id, {}) if isinstance(db.get(item_id), dict) else {}
            verdict = str(body.get("verdict", prev.get("verdict", "")) or "")
            if verdict not in ("", "like", "fix", "reject"):
                verdict = ""

            note = str(body.get("note", prev.get("note", "")) or "")
            overlay_file = prev.get("overlay_file", "")
            merged_file = prev.get("merged_file", "")

            overlay_data_url = body.get("overlay_data_url")
            merged_data_url = body.get("merged_data_url")
            clear_drawing = bool(body.get("clear_drawing", False))

            if overlay_data_url:
                ov_name = f"{sid_safe}_overlay.png"
                if _save_data_url_png(overlay_data_url, os.path.join(FEEDBACK_DIR, ov_name)):
                    overlay_file = ov_name
            elif clear_drawing:
                for fn in (f"{sid_safe}_overlay.png", f"{sid_safe}_annotated.png"):
                    p = os.path.join(FEEDBACK_DIR, fn)
                    if os.path.isfile(p):
                        os.remove(p)
                overlay_file = ""
                merged_file = ""

            if merged_data_url and not clear_drawing:
                mg_name = f"{sid_safe}_annotated.png"
                if _save_data_url_png(merged_data_url, os.path.join(FEEDBACK_DIR, mg_name)):
                    merged_file = mg_name

            entry = {
                "id": item_id,
                "style_id": str(body.get("style_id", prev.get("style_id", "")) or ""),
                "file": str(body.get("file", prev.get("file", "")) or ""),
                "verdict": verdict,
                "note": note,
                "overlay_file": overlay_file,
                "merged_file": merged_file,
                "updated_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            }
            db[item_id] = entry
            _atomic_write_json(FEEDBACK_INDEX, db)

            resp = dict(entry)
            resp["overlay_url"] = (
                _file_mtime_url("/feedback/", FEEDBACK_DIR, overlay_file)
                if overlay_file and os.path.isfile(os.path.join(FEEDBACK_DIR, overlay_file))
                else ""
            )
            resp["merged_url"] = (
                _file_mtime_url("/feedback/", FEEDBACK_DIR, merged_file)
                if merged_file and os.path.isfile(os.path.join(FEEDBACK_DIR, merged_file))
                else ""
            )
            payload = json.dumps({"ok": True, "entry": resp}, ensure_ascii=False).encode("utf-8")
            self._send_bytes(200, payload, "application/json; charset=utf-8")
        except Exception as exc:
            err = json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False).encode("utf-8")
            self._send_bytes(400, err, "application/json; charset=utf-8")


def main() -> None:
    os.makedirs(PROTOTYPES_DIR, exist_ok=True)
    os.makedirs(SCREENSHOTS_DIR, exist_ok=True)
    os.makedirs(REFS_DIR, exist_ok=True)
    os.makedirs(AGENTS_DIR, exist_ok=True)
    os.makedirs(FEEDBACK_DIR, exist_ok=True)

    server = None
    active_port = 8765
    for port in (8765, 8766):
        try:
            server = ThreadingHTTPServer(("127.0.0.1", port), DashboardHandler)
            active_port = port
            break
        except OSError:
            continue

    if server is None:
        print("ERROR: Could not bind to 127.0.0.1:8765 or 8766", file=sys.stderr, flush=True)
        sys.exit(1)

    print(f"DASHBOARD_URL=http://127.0.0.1:{active_port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
