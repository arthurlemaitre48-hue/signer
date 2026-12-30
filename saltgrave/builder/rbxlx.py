"""Minimal, strict .rbxlx writer.

Every property is looked up in api.json (reduced from the official Roblox API
dump), so a misspelt or non-serialised property raises here and not in Studio.

    part = Inst("Part", "Plank", Size=(4, 1, 2), CFrame=cf(0, 5, 0),
                Color=(120, 90, 60), Material="WoodPlanks", Anchored=True)
    part.attrs["Kind"] = "Draugr"; part.tags.append("Fire"); folder.add(part)

Value conventions
    Vector3 (x,y,z) | Vector2 (x,y) | Color3 0-255 ints (r,g,b)
    UDim2 (sx,ox,sy,oy) | UDim (s,o) | enum "ItemName" | Ref: another Inst
    CFrame: a CF object | NumberRange n or (a,b)
    NumberSequence [(t,v[,envelope]),...] | ColorSequence [(t,(r,g,b)),...]
"""
from __future__ import annotations

import base64
import json
import math
import struct
from pathlib import Path
from xml.sax.saxutils import escape

API = json.loads((Path(__file__).parent / "api.json").read_text())

# Script name -> name used in the file, where the two differ.
ALIASES = {
    ("BasePart", "Size"): "size",
    ("BasePart", "Color"): "Color3uint8",
    ("Part", "Shape"): "shape",
    ("BasePart", "MaterialVariant"): "MaterialVariantSerialized",
    ("Humanoid", "Health"): "Health_XML",
    ("Fire", "Heat"): "heat_xml",
    ("Fire", "Size"): "size_xml",
    ("Smoke", "Opacity"): "opacity_xml",
    ("Smoke", "RiseVelocity"): "riseVelocity_xml",
    ("Smoke", "Size"): "size_xml",
    ("ManualSurfaceJointInstance", "C0"): "C0",
}
# Serialised, but not flagged "CanSave" under its script name in the dump.
FORCED = {
    ("BasePart", "Size"): ("DataType", "Vector3"),
    ("BasePart", "Color"): ("DataType", "Color3uint8"),
    ("Part", "Shape"): ("Enum", "PartType"),
    ("BasePart", "MaterialVariant"): ("Primitive", "string"),
    ("Humanoid", "Health"): ("Primitive", "float"),
    ("Fire", "Heat"): ("Primitive", "float"),
    ("Fire", "Size"): ("Primitive", "float"),
    ("Smoke", "Opacity"): ("Primitive", "float"),
    ("Smoke", "RiseVelocity"): ("Primitive", "float"),
    ("Smoke", "Size"): ("Primitive", "float"),
    ("Lighting", "Technology"): ("Enum", "Technology"),
    ("Workspace", "SignalBehavior"): ("Enum", "SignalBehavior"),
}


class CF:
    """Rigid transform. Same conventions as Roblox CFrame (looks down -Z)."""

    __slots__ = ("p", "r")

    def __init__(self, p=(0.0, 0.0, 0.0), r=(1, 0, 0, 0, 1, 0, 0, 0, 1)):
        self.p = tuple(float(v) for v in p)
        self.r = tuple(float(v) for v in r)

    def __mul__(self, o):
        a, b = self.r, o.r
        r = tuple(sum(a[3 * i + k] * b[3 * k + j] for k in range(3)) for i in range(3) for j in range(3))
        return CF(self.point(o.p), r)

    def vec(self, v):
        r = self.r
        return tuple(r[3 * i] * v[0] + r[3 * i + 1] * v[1] + r[3 * i + 2] * v[2] for i in range(3))

    def point(self, v):
        q = self.vec(v)
        return tuple(q[i] + self.p[i] for i in range(3))

    def inverse(self):
        r = self.r
        t = (r[0], r[3], r[6], r[1], r[4], r[7], r[2], r[5], r[8])
        inv = CF((0, 0, 0), t)
        return CF(tuple(-v for v in inv.vec(self.p)), t)


def cf(x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0) -> CF:
    """Position plus degrees; same as CFrame.new(p) * CFrame.Angles(rx,ry,rz)."""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = CF(r=(1, 0, 0, 0, math.cos(a), -math.sin(a), 0, math.sin(a), math.cos(a)))
    Y = CF(r=(math.cos(b), 0, math.sin(b), 0, 1, 0, -math.sin(b), 0, math.cos(b)))
    Z = CF(r=(math.cos(c), -math.sin(c), 0, math.sin(c), math.cos(c), 0, 0, 0, 1))
    rot = X * Y * Z
    return CF((x, y, z), rot.r)


def look_at(eye, target, up=(0, 1, 0)) -> CF:
    def norm(v):
        n = math.sqrt(sum(c * c for c in v)) or 1.0
        return tuple(c / n for c in v)

    def cross(a, b):
        return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

    back = norm(tuple(eye[i] - target[i] for i in range(3)))
    if abs(sum(back[i] * up[i] for i in range(3))) > 0.999:
        up = (0, 0, 1) if abs(back[1]) > 0.9 else (0, 1, 0)
    right = norm(cross(up, back))
    true_up = cross(back, right)
    return CF(eye, (right[0], true_up[0], back[0], right[1], true_up[1], back[1], right[2], true_up[2], back[2]))


def _lineage(cls):
    while cls and cls in API["classes"]:
        yield cls
        cls = API["classes"][cls]["super"]


def is_a(cls, base):
    return base in _lineage(cls)


def lookup(cls, prop):
    """-> (name in file, category, type)"""
    for c in _lineage(cls):
        if (c, prop) in FORCED:
            cat, typ = FORCED[(c, prop)]
            return ALIASES.get((c, prop), prop), cat, typ
        hit = API["classes"][c]["props"].get(prop)
        if hit:
            return ALIASES.get((c, prop), prop), hit[0], hit[1]
    raise KeyError(f"{cls}.{prop} is not a saved Roblox property")


class Inst:
    def __init__(self, cls, name=None, children=(), **props):
        if cls not in API["classes"]:
            raise KeyError(f"unknown class {cls}")
        self.cls = cls
        self.name = name or cls
        self.children: list[Inst] = []
        self.attrs: dict[str, object] = {}
        self.tags: list[str] = []
        self.props: dict[str, object] = {}
        for k, v in props.items():
            self[k] = v
        for c in children:
            self.add(c)

    def __setitem__(self, k, v):
        lookup(self.cls, k)
        self.props[k] = v

    def __getitem__(self, k):
        return self.props[k]

    def add(self, *kids):
        self.children.extend(kids)
        return kids[0] if kids else None

    def find(self, name):
        return next((c for c in self.children if c.name == name), None)

    def walk(self):
        yield self
        for c in self.children:
            yield from c.walk()


def _num(v):
    v = float(v)
    if not math.isfinite(v):
        raise ValueError("non-finite number")
    return repr(round(v, 7) + 0.0)


def _b64(raw: bytes) -> str:
    return base64.b64encode(raw).decode()


def encode_attributes(attrs) -> bytes:
    def s(t):
        t = t.encode()
        return struct.pack("<I", len(t)) + t

    out = struct.pack("<I", len(attrs))
    for k, v in sorted(attrs.items()):
        out += s(k)
        if isinstance(v, bool):
            out += b"\x03" + bytes([v])
        elif isinstance(v, (int, float)):
            out += b"\x06" + struct.pack("<d", v)
        elif isinstance(v, str):
            out += b"\x02" + s(v)
        elif isinstance(v, tuple) and len(v) == 3:
            out += b"\x11" + struct.pack("<3f", *v)
        else:
            raise TypeError(f"attribute {k}: {v!r}")
    return out


class Writer:
    def __init__(self):
        self.ids: dict[int, str] = {}

    def ref(self, inst):
        return self.ids.setdefault(id(inst), f"RBX{len(self.ids):08X}")

    def value(self, cls, prop, v):
        name, cat, typ = lookup(cls, prop)
        n = f'name="{name}"'
        xyz = lambda tags, vals: "".join(f"<{t}>{_num(x)}</{t}>" for t, x in zip(tags, vals, strict=True))
        if cat == "Enum":
            items = API["enums"][typ]
            if v not in items:
                raise ValueError(f"{cls}.{prop}: {v!r} not in Enum.{typ}")
            return f"<token {n}>{items[v]}</token>"
        if cat == "Class":
            return f"<Ref {n}>{self.ref(v) if v is not None else 'null'}</Ref>"
        if typ == "bool":
            return f"<bool {n}>{'true' if v else 'false'}</bool>"
        if typ in ("int", "int64"):
            return f"<{typ} {n}>{int(v)}</{typ}>"
        if typ in ("float", "double"):
            return f"<{typ} {n}>{_num(v)}</{typ}>"
        if typ == "string":
            return f"<string {n}>{escape(v)}</string>"
        if typ == "ProtectedString":
            return f"<ProtectedString {n}><![CDATA[{v.replace(']]>', ']]]]><![CDATA[>')}]]></ProtectedString>"
        if typ == "BinaryString":
            return f"<BinaryString {n}>{_b64(v)}</BinaryString>"
        if typ in ("Content", "ContentId"):
            link = "uri" if typ == "Content" else "url"
            inner = f"<{link}>{escape(v)}</{link}>" if v else "<null></null>"
            return f"<Content {n}>{inner}</Content>"
        if typ == "Vector3":
            return f"<Vector3 {n}>{xyz('XYZ', v)}</Vector3>"
        if typ == "Vector2":
            return f"<Vector2 {n}>{xyz('XY', v)}</Vector2>"
        if typ == "CFrame":
            tags = ["X", "Y", "Z"] + [f"R{i}{j}" for i in range(3) for j in range(3)]
            return f"<CoordinateFrame {n}>{xyz(tags, v.p + v.r)}</CoordinateFrame>"
        if typ == "Color3uint8":
            r, g, b = (max(0, min(255, round(c))) for c in v)
            return f"<Color3uint8 {n}>{0xFF000000 | r << 16 | g << 8 | b}</Color3uint8>"
        if typ == "Color3":
            return f"<Color3 {n}>{xyz('RGB', [c / 255 for c in v])}</Color3>"
        if typ == "UDim2":
            return f"<UDim2 {n}><XS>{_num(v[0])}</XS><XO>{int(v[1])}</XO><YS>{_num(v[2])}</YS><YO>{int(v[3])}</YO></UDim2>"
        if typ == "UDim":
            return f"<UDim {n}><S>{_num(v[0])}</S><O>{int(v[1])}</O></UDim>"
        if typ == "NumberRange":
            a, b = v if isinstance(v, (tuple, list)) else (v, v)
            return f"<NumberRange {n}>{_num(a)} {_num(b)} </NumberRange>"
        if typ == "NumberSequence":
            v = [(0, v), (1, v)] if isinstance(v, (int, float)) else v
            keys = " ".join(f"{_num(k[0])} {_num(k[1])} {_num(k[2] if len(k) > 2 else 0)}" for k in v)
            return f"<NumberSequence {n}>{keys} </NumberSequence>"
        if typ == "ColorSequence":
            v = [(0, v), (1, v)] if not isinstance(v[0], (tuple, list)) else v
            keys = " ".join(f"{_num(t)} " + " ".join(_num(c / 255) for c in col) + " 0" for t, col in v)
            return f"<ColorSequence {n}>{keys} </ColorSequence>"
        if typ == "PhysicalProperties":
            tags = ["Density", "Friction", "Elasticity", "FrictionWeight", "ElasticityWeight"]
            return f"<PhysicalProperties {n}><CustomPhysics>true</CustomPhysics>{xyz(tags, v)}</PhysicalProperties>"
        raise TypeError(f"{cls}.{prop}: no encoder for {typ}")

    def item(self, inst, out):
        out.append(f'<Item class="{inst.cls}" referent="{self.ref(inst)}"><Properties>')
        out.append(f'<string name="Name">{escape(inst.name)}</string>')
        for k, v in inst.props.items():
            out.append(self.value(inst.cls, k, v))
        if inst.attrs:
            out.append(f'<BinaryString name="AttributesSerialize">{_b64(encode_attributes(inst.attrs))}</BinaryString>')
        if inst.tags:
            out.append(f'<BinaryString name="Tags">{_b64(chr(0).join(inst.tags).encode())}</BinaryString>')
        out.append("</Properties>")
        for c in inst.children:
            self.item(c, out)
        out.append("</Item>")

    def document(self, services) -> str:
        known = {id(i) for s in services for i in s.walk()}
        out = ['<roblox version="4">']
        for s in services:
            self.item(s, out)
        out.append("</roblox>\n")
        dangling = set(self.ids) - known
        if dangling:
            raise ValueError(f"{len(dangling)} Ref(s) point outside the place")
        return "\n".join(out)
