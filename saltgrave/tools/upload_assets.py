"""Upload missing assets with the Roblox Open Cloud Assets API and fill assets/ids.json.

    export ROBLOX_API_KEY=...            key with assets read and write
    export ROBLOX_USER_ID=123            or ROBLOX_GROUP_ID=456
    python3 tools/upload_assets.py       shows what would happen, sends nothing
    python3 tools/upload_assets.py --go  uploads

Progress is saved after every file, so stopping and starting again is safe.
"""
import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from builder import assetids  # noqa: E402

API = "https://apis.roblox.com/assets/v1"
TYPES = {".png": ("Image", "image/png"), ".ogg": ("Audio", "audio/ogg")}
MAX_BYTES = 20 * 1024 * 1024
# Roblox limits audio uploads per month. The sounds the game leans on go first.
FIRST = ["music/menu_theme", "voice/BossIntro_1_1", "voice/BossIntro_1_3", "sfx/wind_loop", "sfx/axe_hit", "sfx/axe_swing", "sfx/parry", "sfx/block", "music/boss_theme",
         "sfx/sea_loop", "sfx/step_snow1", "sfx/fire_loop", "sfx/boss_roar", "sfx/death", "music/ending_theme"]


class Failed(Exception):
    pass


class Client:
    def __init__(self, key, creator, api=API, price=0, wait=2.0, patience=180.0):
        self.key, self.creator, self.api, self.price = key, creator, api.rstrip("/"), price
        self.wait, self.patience = wait, patience

    def _clean(self, text):
        return text.replace(self.key, "[key]")[:400]

    def call(self, method, path, body=None, ctype=None):
        headers = {"x-api-key": self.key, "Accept": "application/json", "User-Agent": "asset-uploader/1.0"}
        if ctype:
            headers["Content-Type"] = ctype
        for attempt in range(6):
            req = urllib.request.Request(f"{self.api}/{path}", data=body, headers=headers, method=method)
            pause = self.wait * 2 ** attempt
            try:
                with urllib.request.urlopen(req, timeout=120) as r:
                    return json.loads(r.read() or b"{}")
            except urllib.error.HTTPError as e:
                text = self._clean(e.read().decode("utf-8", "replace"))
                # A POST is only repeated on 429: after a 5xx the asset may exist already.
                if e.code == 429 or (method == "GET" and e.code >= 500):
                    after = e.headers.get("Retry-After", "")
                    pause = min(float(after), 120) if after.replace(".", "", 1).isdigit() else pause
                    why = f"HTTP {e.code}"
                else:
                    hint = {401: " The key is wrong or expired.", 403: " The key lacks assets read/write, or this creator, or this IP address."}.get(e.code, "")
                    raise Failed(f"HTTP {e.code}.{hint} {text}") from None
            except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
                if method == "POST":
                    raise Failed(f"Connection lost while sending ({self._clean(str(e))}). Check the Creator Dashboard before trying this file again.") from None
                why = "connection lost"
            except json.JSONDecodeError:
                raise Failed("The answer was not JSON.") from None
            if attempt < 5:
                print(f"    {why}, waiting {pause:.0f}s")
                time.sleep(pause)
        raise Failed("Gave up after 6 tries. Run again later.")

    def create(self, name, path):
        """-> operation path"""
        kind, mime = TYPES[path.suffix]
        info = {"assetType": kind, "displayName": f"Saltgrave {name}"[:50], "description": "Generated for Saltgrave.",
                "creationContext": {"creator": self.creator, "expectedPrice": self.price}}
        edge = uuid.uuid4().hex
        body = b"".join([
            f'--{edge}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n{json.dumps(info)}\r\n'.encode(),
            f'--{edge}\r\nContent-Disposition: form-data; name="fileContent"; filename="{path.name}"\r\nContent-Type: {mime}\r\n\r\n'.encode(),
            path.read_bytes(), f"\r\n--{edge}--\r\n".encode()])
        op = self.call("POST", "assets", body, f"multipart/form-data; boundary={edge}")
        where = op.get("path") or (f"operations/{op['operationId']}" if op.get("operationId") else "")
        if not where.startswith("operations/"):
            raise Failed(f"No operation in the answer: {self._clean(json.dumps(op))}")
        return where

    def result(self, operation):
        """Poll until done -> asset id. None: still working when patience ran out."""
        end, pause = time.monotonic() + self.patience, self.wait
        while True:
            op = self.call("GET", operation)
            if op.get("error"):
                raise Failed(f"Roblox refused it: {self._clean(str(op['error'].get('message', op['error'])))}")
            if op.get("done"):
                res = op.get("response") or {}
                state = str((res.get("moderationResult") or {}).get("moderationState", ""))
                if "reject" in state.lower():
                    raise Failed("Moderation rejected it.")
                got = str(res.get("assetId") or "")
                if not got.isdigit():
                    raise Failed(f"Finished without an asset id: {self._clean(json.dumps(op))}")
                return got
            if time.monotonic() > end:
                return None
            time.sleep(pause)
            pause = min(pause * 1.5, 15)


def save(path, data):
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
    tmp.replace(path)


def plan(ids, files, only=(), limit=None):
    rank = {k: i for i, k in enumerate(FIRST)}
    todo = [k for k in files if k not in ids and (not only or any(k.startswith(o) for o in only))]
    todo.sort(key=lambda k: (k[:3] != "tex", rank.get(k, 99), k))
    return todo[:limit]


def run(client, todo, files, ids_path):
    """-> list of (key, problem)"""
    pending_path = ids_path.with_name("pending_uploads.json")
    pending = json.loads(pending_path.read_text()) if pending_path.exists() else {}
    bad = []
    for i, key in enumerate(todo, 1):
        print(f"[{i}/{len(todo)}] {key}")
        try:
            if key not in pending:
                pending[key] = client.create(key, files[key])
                save(pending_path, pending)
            else:
                print("    was sent before, asking for its id")
            try:
                got = client.result(pending[key])
            except Failed as e:
                if "refused" in str(e) or "rejected" in str(e) or "HTTP 404" in str(e):
                    pending.pop(key)
                raise
            if got is None:
                raise Failed("Roblox is still working on it. Run again in a few minutes.")
            pending.pop(key)
            save(ids_path, assetids.load(ids_path) | {key: got})
            print(f"    id {got}")
        except Failed as e:
            bad.append((key, str(e)))
            print(f"    FAILED: {e}")
            if "HTTP 401" in str(e) or "HTTP 403" in str(e):
                print("    Stopping. Every other file would fail the same way.")
                break
        finally:
            if pending:
                save(pending_path, pending)
            elif pending_path.exists():
                pending_path.unlink()
    return bad


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--go", action="store_true", help="really upload")
    p.add_argument("--user", default=os.environ.get("ROBLOX_USER_ID"), help="your Roblox user id")
    p.add_argument("--group", default=os.environ.get("ROBLOX_GROUP_ID"), help="group id, if a group owns the game")
    p.add_argument("--only", nargs="*", default=[], help="key prefixes, e.g. tex/ sfx/axe music/")
    p.add_argument("--limit", type=int, help="at most this many files")
    p.add_argument("--price", type=int, default=0, help="most Robux one upload may cost (default 0)")
    p.add_argument("--ids", type=Path, default=assetids.IDS, help=argparse.SUPPRESS)
    p.add_argument("--api", default=API, help=argparse.SUPPRESS)
    p.add_argument("--wait", type=float, default=2.0, help=argparse.SUPPRESS)
    a = p.parse_args(argv)

    files = assetids.files()
    ids = assetids.load(a.ids)
    todo = plan(ids, files, a.only, a.limit)
    print(f"{len(files)} files, {len(set(files) & set(ids))} already uploaded, {len(todo)} to upload")
    for k in todo:
        if files[k].stat().st_size > MAX_BYTES:
            sys.exit(f"{k} is over 20 MB")
    if not todo:
        return 0
    if not a.go:
        for k in todo:
            print(f"  {k:28s} {TYPES[files[k].suffix][0]:5s} {files[k].stat().st_size // 1024:5d} KB")
        sounds = sum(k[:3] != "tex" for k in todo)
        if sounds:
            print(f"{sounds} of these are audio. Roblox allows 10 audio uploads a month, or 100 with a verified ID.")
        print("Nothing was sent. Add --go to upload.")
        return 0
    key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not key:
        sys.exit("Set ROBLOX_API_KEY first. See docs/ASSETS.md.")
    if a.user and a.group:
        sys.exit("Give a user id or a group id, not both.")
    owner = a.group or a.user
    if not owner or not owner.isdigit():
        sys.exit("Say who owns the assets: --user <id> or --group <id>, digits only.")
    client = Client(key, {"groupId" if a.group else "userId": owner}, a.api, a.price, a.wait)
    bad = run(client, todo, files, a.ids)
    left = [k for k in todo if k not in assetids.load(a.ids)]
    print(f"Done. {len(todo) - len(left)} uploaded, {len(left)} left.")
    for k, why in bad:
        print(f"  {k}: {why}")
    if len(left) < len(todo):
        print("Now build the place again. The new ids are used by themselves.")
    return 1 if left else 0


if __name__ == "__main__":
    sys.exit(main())
