"""ประกอบ src/ เป็นไฟล์ place: python build_place.py
คำเตือน: เขียนทับไฟล์ place เดิม งานที่แก้ใน Studio ต้องย้ายกลับมาที่ src/ ก่อน"""
import base64, struct, sys
from pathlib import Path
from xml.sax.saxutils import escape

HERE = Path(__file__).parent
SRC = HERE / "src"
OUT = HERE / "MemeWorld_FirstPlayable.rbxlx"
count = 0

def item(cls, name, props="", children=""):
    global count
    count += 1
    return (f'<Item class="{cls}" referent="R{count}"><Properties>'
            f'<string name="Name">{escape(name)}</string>{props}</Properties>{children}</Item>\n')

def script(path):
    src = path.read_text(encoding="utf-8")
    assert "]]>" not in src, path
    name = path.name.removesuffix(".luau")
    cls = "ModuleScript"
    for suffix, kind in ((".server", "Script"), (".client", "LocalScript")):
        if name.endswith(suffix):
            name, cls = name.removesuffix(suffix), kind
    return item(cls, name, f'<ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString>')

def tree(folder):
    return "".join(item("Folder", p.name, children=tree(p)) if p.is_dir() else script(p)
                   for p in sorted(folder.iterdir()))

def attributes(**values):
    raw = struct.pack("<I", len(values))
    for key, value in values.items():
        for text, prefix in ((key, b""), (value, b"\x02")):
            data = text.encode()
            raw += prefix + struct.pack("<I", len(data)) + data
    return f'<BinaryString name="AttributesSerialize">{base64.b64encode(raw).decode()}</BinaryString>'

def part(cls, name, pos, size, color, extra=""):
    x, y, z = pos
    rgb = (255 << 24) | (color[0] << 16) | (color[1] << 8) | color[2]
    rot = "".join(f"<R{r}{c}>{int(r == c)}</R{r}{c}>" for r in range(3) for c in range(3))
    return item(cls, name,
        f'<bool name="Anchored">true</bool><CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>{rot}</CoordinateFrame>'
        f'<Vector3 name="size"><X>{size[0]}</X><Y>{size[1]}</Y><Z>{size[2]}</Z></Vector3>'
        f'<Color3uint8 name="Color3uint8">{rgb}</Color3uint8>'
        f'<token name="TopSurface">0</token><token name="BottomSurface">0</token>{extra}')

spawns = "".join(part("Part", f"Spawn{i}", (x, 3, z), (2, 2, 2), (255, 255, 255),
    '<float name="Transparency">1</float><bool name="CanCollide">false</bool><bool name="CanQuery">false</bool>' + attributes(Species=species))
    for i, (species, x, z) in enumerate([("TestBlob", -25, -40), ("WaterBlob", 0, -55), ("PlantBlob", 25, -40)], 1))
world = (part("Part", "Baseplate", (0, -8, 0), (512, 16, 512), (112, 150, 96), '<token name="Material">1280</token>')
    + part("SpawnLocation", "SpawnLocation", (0, 0.5, 0), (12, 1, 12), (163, 162, 165))
    + item("Folder", "CreatureSpawns", children=spawns)
    + item("Folder", "WeaponPickups", children=part("Part", "BlasterPad", (12, 0.2, -8), (5, 0.4, 5), (80, 220, 255),
        '<token name="Material">288</token><bool name="CanCollide">false</bool><bool name="CanQuery">false</bool>' + attributes(Weapon="Blaster"))))
remotes = item("Folder", "Remotes", children="".join(item("RemoteEvent", n) for n in ("UseMove", "Fight", "TryCapture", "Party", "Shoot", "Feedback", "SellCreature", "Mount")))

place = ('<roblox version="4">\n'
    + item("Workspace", "Workspace", '<bool name="StreamingEnabled">true</bool>', world)
    + item("ReplicatedStorage", "ReplicatedStorage", children=remotes + tree(SRC / "ReplicatedStorage"))
    + item("ServerScriptService", "ServerScriptService", children=tree(SRC / "ServerScriptService"))
    + item("ServerStorage", "ServerStorage", children=tree(SRC / "ServerStorage"))
    + item("StarterPlayer", "StarterPlayer", '<token name="GameSettingsAvatar">0</token>',  # 0 = R6
        item("StarterPlayerScripts", "StarterPlayerScripts", children=tree(SRC / "StarterPlayerScripts")))
    + "</roblox>\n")
OUT.write_text(place, encoding="utf-8")
print("สร้างแล้ว:", OUT.name, len(place), "ตัวอักษร")
