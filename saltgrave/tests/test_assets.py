"""python3 -m unittest tests.test_assets   (run from the saltgrave folder)"""
import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from email.parser import BytesParser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT), str(ROOT / "tools")]
import upload_assets  # noqa: E402
from builder import assetids, audio, textures  # noqa: E402
from builder.rbxlx import Inst, Writer  # noqa: E402

TEX = ROOT / "assets/textures"


def img(name):
    return np.asarray(Image.open(TEX / f"{name}.png"), np.float32)


class Textures(unittest.TestCase):
    def test_complete(self):
        for s in textures.SETS:
            for m, size in (("color", 1024), ("normal", 1024), ("roughness", 512)):
                self.assertEqual(img(f"{s}_{m}").shape[:2], (size, size), (s, m))
        self.assertTrue((TEX / "worn_iron_metalness.png").exists())
        for part, limit in (("textures", 23e6), ("audio", 6e6), ("meshes", 15e6)):
            self.assertLess(sum(p.stat().st_size for p in (ROOT / "assets" / part).rglob("*") if p.is_file()), limit, part)

    def test_tileable(self):
        """The step across the edge is no bigger than the steps between inner rows."""
        for p in sorted(TEX.glob("*.png")):
            a = img(p.stem)
            for axis in (0, 1):
                b = np.moveaxis(a, axis, 0)
                inner = np.abs(np.diff(b, axis=0)).reshape(len(b) - 1, -1).mean(1)
                seam = np.abs(b[0] - b[-1]).mean()
                self.assertLessEqual(seam, max(np.percentile(inner, 99) * 1.1, 1.0), (p.stem, axis))

    def test_normals(self):
        for s in textures.SETS:
            n = (img(f"{s}_normal") - 127.5) / 127.5
            ln = np.linalg.norm(n, axis=-1)
            self.assertLess(np.abs(ln - 1).max(), 0.04, s)
            self.assertGreater(n[..., 2].min(), 0, s)
            self.assertLess(np.abs(n[..., :2].mean((0, 1))).max(), 0.03, s)  # no overall lean
            self.assertGreater(n[..., :2].std(), 0.05, s)  # there is relief

    def test_normal_is_opengl(self):
        """Above a bump's middle (towards row 0) the surface leans up: green > 0."""
        bump = np.exp(-((textures.X - 512) ** 2 + (textures.Y - 512) ** 2) / 5000) * 40
        n = textures.normal(bump)
        self.assertGreater(n[470, 512, 1], 0.1)
        self.assertLess(n[554, 512, 1], -0.1)
        self.assertGreater(n[512, 554, 0], 0.1)

    def test_deterministic(self):
        for k, a in textures.render("carved_wood").items():
            np.testing.assert_array_equal(a, np.asarray(Image.open(TEX / f"carved_wood_{k}.png")))


class Audio(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.snd = {k: audio.decode(p) for k, p in assetids.files().items() if not k.startswith(("tex/", "voice/"))}

    def test_complete(self):
        self.assertEqual(set(self.snd), {f"sfx/{k}" for k in audio.SFX} | {f"music/{k}" for k in audio.MUSIC})

    def test_voices(self):
        scenes = json.loads(subprocess.run(["lune", "run", "tools/scene_lines.luau"], cwd=ROOT, capture_output=True, text=True, check=True).stdout)
        want = {f"voice/{sid}_{i}_{j}" for sid, sc in scenes.items() for i, sh in enumerate(sc["shots"], 1) for j, ln in enumerate(sh["lines"], 1) if "{" not in ln["text"]}
        have = {k: p for k, p in assetids.files().items() if k.startswith("voice/")}
        self.assertEqual(set(have), want)
        for k, p in have.items():
            x = audio.decode(p)
            self.assertLessEqual(np.abs(x).max(), 0.95, k)
            self.assertGreater(audio.loudest(x), -30, k)
            self.assertGreater(len(x) / audio.SR, 1, k)

    def test_levels(self):
        for k, x in self.snd.items():
            self.assertTrue(np.isfinite(x).all())
            self.assertLessEqual(20 * np.log10(np.abs(x).max()), -0.99, k)
            self.assertGreater(audio.loudest(x), -30, k)
            self.assertLess(abs(x.mean()), 0.01, k)

    def test_one_shots_start_and_end_quiet(self):
        for k, x in self.snd.items():
            if k not in audio.LOOPS:
                self.assertLess(np.abs(x[-64:]).max(), 0.01, k)
                self.assertLess(abs(x[0]), 0.05, k)

    def test_loop_seams(self):
        for k in audio.LOOPS:
            x = self.snd[k]
            self.assertAlmostEqual(len(x) / audio.SR, round(len(x) / audio.SR), places=6, msg=k)  # codec added no silence
            step = np.abs(np.diff(x))
            self.assertLessEqual(abs(x[0] - x[-1]), np.percentile(step, 99.5), k)
            # A click is a burst of highs: compare curvature at the join with the body.
            curve = np.abs(np.diff(np.concatenate([x[-300:], x[:300]]), 2)).max()
            body = np.abs(np.diff(x, 2))[: len(x) // 600 * 600 - 600].reshape(-1, 600).max(1)
            self.assertLessEqual(curve, np.percentile(body, 99.5) * 1.1, k)
            ends = 20 * np.log10(x[:4410].std() / x[-4410:].std())
            jumps = [20 * np.log10(x[i - 4410:i].std() / x[i:i + 4410].std()) for i in range(4410, len(x) - 4410, 4410)]
            self.assertLessEqual(abs(ends), np.abs(jumps).max() + 0.5, k)

    def test_tuning(self):
        g = audio.rng("tuning")
        for note, y in ((62, audio.bowed(62, 1.5, g)), (50, audio.plucked(50, 2.0, g))):
            f0 = audio.hz(note)
            y = y[int(0.4 * audio.SR):int(1.4 * audio.SR)]
            ac = np.fft.irfft(np.abs(np.fft.rfft(y, 2 ** 18)) ** 2)
            lo, hi = int(audio.SR / f0 * 0.93), int(audio.SR / f0 * 1.08)
            got = audio.SR / (lo + int(np.argmax(ac[lo:hi])))
            self.assertLess(abs(1200 * np.log2(got / f0)), 12)


class Ids(unittest.TestCase):
    FAKE = {"tex/worn_iron_color": "11", "tex/worn_iron_normal": "12", "tex/worn_iron_metalness": "13", "sfx/axe_hit": "99", "tex/turf_normal": "5"}

    def test_module(self):
        shipped = (ROOT / "src/ReplicatedStorage/Saltgrave/AssetIds.luau").read_text()
        if not assetids.load():
            self.assertEqual(assetids.module_source({}), shipped)
        self.assertIn('\t["sfx/axe_hit"] = "rbxassetid://99",\n', assetids.module_source(self.FAKE))

    def test_variants(self):
        v = assetids.material_variants(self.FAKE)
        self.assertEqual([(i.name, i["BaseMaterial"]) for i in v], [("worn_iron", "CorrodedMetal"), ("worn_iron_metal", "Metal")])
        self.assertEqual(v[0]["MetalnessMap"], "rbxassetid://13")
        self.assertNotIn("RoughnessMap", v[0].props)
        self.assertEqual(assetids.variant_for("Metal", self.FAKE), "worn_iron_metal")
        self.assertIsNone(assetids.variant_for("Grass", self.FAKE))  # no color id
        self.assertIsNone(assetids.variant_for("Neon", self.FAKE))
        self.assertEqual(assetids.material_variants({}), [])
        svc = Inst("MaterialService", None, v, **assetids.service_overrides(self.FAKE))
        self.assertIn('<Content name="ColorMap"><url>rbxassetid://11</url></Content>', Writer().document([svc]))

    def test_every_set_is_valid(self):
        full = {k: "1" for k in assetids.files()}
        self.assertEqual({v["BaseMaterial"] for v in assetids.material_variants(full)}, {"Wood", "WoodPlanks", "CorrodedMetal", "Metal", "Snow", "Pebble", "Basalt", "Fabric", "Grass", "LeafyGrass"})
        Writer().document(assetids.material_variants(full))

    def test_bad_ids(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "ids.json"
            for bad in ({"sfx/a": 5}, {"sfx/a": "12x"}, {'sfx/a"]': "1"}):
                p.write_text(json.dumps(bad))
                self.assertRaises(ValueError, assetids.load, p)


class Fake(BaseHTTPRequestHandler):
    """Stands in for apis.roblox.com, following creator-docs usage-assets.md."""

    def log_message(self, *_):
        pass

    def reply(self, code, data, **headers):
        raw = json.dumps(data).encode()
        self.send_response(code)
        for k, v in headers.items():
            self.send_header(k.replace("_", "-"), v)
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_POST(self):
        s = self.server
        raw = self.rfile.read(int(self.headers["Content-Length"]))
        if self.headers["x-api-key"] != "SECRET":
            return self.reply(401, {"message": f"Invalid key {self.headers['x-api-key']}"})
        if s.busy:
            s.busy -= 1
            return self.reply(429, {}, Retry_After="0.01")
        msg = BytesParser().parsebytes(b"Content-Type: " + self.headers["Content-Type"].encode() + b"\r\n\r\n" + raw)
        parts = {p.get_param("name", header="content-disposition"): p for p in msg.get_payload()}
        info = json.loads(parts["request"].get_payload(decode=True))
        s.sent.append((info, parts["fileContent"].get_content_type(), parts["fileContent"].get_payload(decode=True), self.path))
        self.reply(200, {"path": f"operations/op{len(s.sent)}"})

    def do_GET(self):
        s = self.server
        op = self.path.rsplit("/", 1)[1]
        s.polls[op] = s.polls.get(op, 0) + 1
        n = int(op[2:])
        if s.polls[op] == 1:
            return self.reply(503, {})
        if s.polls[op] == 2:
            return self.reply(200, {"path": f"operations/{op}", "done": False})
        if n in s.reject:
            return self.reply(200, {"path": f"operations/{op}", "done": True, "error": {"code": 3, "message": "Bad file"}})
        self.reply(200, {"path": f"operations/{op}", "done": True, "response": {"assetId": str(1000 + n), "moderationResult": {"moderationState": "Reviewing"}}})


class Upload(unittest.TestCase):
    def setUp(self):
        self.srv = ThreadingHTTPServer(("127.0.0.1", 0), Fake)
        self.srv.busy, self.srv.sent, self.srv.polls, self.srv.reject = 1, [], {}, set()
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        self.dir = tempfile.TemporaryDirectory()
        self.ids = Path(self.dir.name) / "ids.json"
        self.ids.write_text('{"tex/turf_color": "7"}')
        self.old = dict(os.environ)
        os.environ.update(ROBLOX_API_KEY="SECRET", ROBLOX_USER_ID="42", no_proxy="127.0.0.1", NO_PROXY="127.0.0.1")
        os.environ.pop("ROBLOX_GROUP_ID", None)

    def tearDown(self):
        self.srv.shutdown()
        self.srv.server_close()
        self.dir.cleanup()
        os.environ.clear()
        os.environ.update(self.old)

    def go(self, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = upload_assets.main([*args, "--ids", str(self.ids), "--api", f"http://127.0.0.1:{self.srv.server_port}", "--wait", "0.01"])
        self.assertNotIn(os.environ["ROBLOX_API_KEY"], out.getvalue())
        return code, out.getvalue()

    def test_dry_run_sends_nothing(self):
        code, text = self.go()
        self.assertEqual((code, self.srv.sent), (0, []))
        self.assertIn("Nothing was sent", text)

    def test_upload_and_resume(self):
        self.srv.reject = {2}
        code, text = self.go("--go", "--only", "tex/turf", "sfx/ui_press")
        self.assertEqual(code, 1)
        self.assertIn("Bad file", text)
        ids = assetids.load(self.ids)
        self.assertEqual(ids, {"tex/turf_color": "7", "tex/turf_normal": "1001", "sfx/ui_press": "1003"})
        info, mime, data, path = self.srv.sent[0]
        self.assertEqual((info["assetType"], info["creationContext"]["creator"], mime, path), ("Image", {"userId": "42"}, "image/png", "/assets"))
        self.assertEqual(data, (TEX / "turf_normal.png").read_bytes())
        self.assertEqual((self.srv.sent[2][0]["assetType"], self.srv.sent[2][1]), ("Audio", "audio/ogg"))
        code, _ = self.go("--go", "--only", "tex/turf", "sfx/ui_press")  # only the failed one goes again
        self.assertEqual((code, len(self.srv.sent)), (0, 4))
        self.assertFalse(self.ids.with_name("pending_uploads.json").exists())

    def test_interrupted_upload_is_not_sent_twice(self):
        self.srv.sent.append(None)
        self.ids.with_name("pending_uploads.json").write_text('{"tex/turf_normal": "operations/op1"}')
        code, _ = self.go("--go", "--only", "tex/turf_normal")
        self.assertEqual((code, len(self.srv.sent), assetids.load(self.ids)["tex/turf_normal"]), (0, 1, "1001"))

    def test_bad_key_stops_and_stays_secret(self):
        os.environ["ROBLOX_API_KEY"] = "WRONGKEY"
        code, text = self.go("--go", "--only", "tex/")
        self.assertEqual(code, 1)
        self.assertEqual(text.count("FAILED"), 1)


if __name__ == "__main__":
    unittest.main()
