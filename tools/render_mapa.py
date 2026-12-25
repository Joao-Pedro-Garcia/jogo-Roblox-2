#!/usr/bin/env python3
"""Renderiza no Blender a cena exportada por tools/exportar_cena.luau.

Uso: python3 tools/render_mapa.py cena.json pasta_saida [camera,camera...] [--amostras 24] [--res 1280x720] [--fontes DIR]
Sem câmeras, renderiza todas. Precisa de Blender 4+ no PATH e de Pillow no Python que chama.
--fontes: pasta com LuckiestGuy.ttf, FredokaOne.ttf e GothamSSm.ttf (sem elas, usa DejaVu Sans Bold).
As SurfaceGuis viram texturas desenhadas aqui; é uma aproximação do que o Roblox mostra.
"""
import json
import math
import os
import subprocess
import sys

# nome: (posição, alvo, campo de visão vertical em graus) em coordenadas do Roblox
CAMERAS = {
    "fachada": ((26, 7.5, 84), (4, 13, 44), 70),
    "fachada_ampla": ((-8, 22, 112), (0, 11, 44), 60),
    "placa": ((14, 12, 70), (6, 21, 46), 50),
    "entrada": ((27, 7, 60), (24, 7, 30), 70),
    "corredor": ((-31, 9, 18), (-24, 3.5, -8), 70),
    "corredor_central": ((-10, 10, 22), (-9, 3, -12), 70),
    "loja": ((34, 13, 40), (-6, 2, -8), 70),
    "caixas": ((-6, 11, 8), (-18, 3, 30), 70),
    "caixas_frente": ((-20, 8, 41), (-12, 3, 20), 70),
    "padaria": ((-21, 8, -11), (-24, 4, -34), 70),
    "acougue": ((20, 8, -11), (24, 4.5, -34), 70),
    "frios": ((-24, 9, 14), (-43, 4, -8), 70),
    "feira": ((25, 9, 8), (41, 3.5, -5), 70),
    "pedidos": ((26, 9, 14), (43, 4, 25), 70),
    "gerencia": ((25, 9, 33), (43, 4, 39), 70),
    "uniformes": ((-27, 9, 25), (-44, 4, 33), 70),
    "baia": ((8, 9, 24), (8, 5, 44), 70),
    "deposito": ((0, 11, -34), (2, 3, -62), 75),
    "deposito_oeste": ((8, 9, -47), (-28, 3, -53), 70),
    "deposito_leste": ((-8, 9, -47), (28, 3, -50), 70),
    "doca": ((9, 8, -48), (-1, 4, -70), 70),
    "patio": ((17, 10, -96), (-3, 5, -66), 70),
    "produtos": ((-26.5, 5.2, 3), (-21.6, 3, -0.5), 55),
    "aerea": ((58, 74, 84), (0, 0, 0), 55),
    "topo": ((0, 150, 0.01), (0, 0, 0), 60),
    "estacionamento": ((0, 9, 50), (-30, 3, 90), 70),
    "rua": ((40, 12, 56), (20, 6, 120), 70),
    "cat_produtos": ((13, 3, -9), (13, 0.8, 0), 60),
    "cat_caixas": ((18, 6, -6), (18, 1, 5), 60),
    "cat_clientes": ((25, 5, -7), (25, 2.7, 11), 80),
    "cat_carrinhos": ((22, 7, 4), (22, 1.5, 19), 80),
    "cat_chapeus": ((18, 5, 15), (18, 2.6, 26), 70),
}


# ---------------------------------------------------------------- interface → imagem (fora do Blender, com Pillow)
def desenhar_guis(cena, pasta, fontes):
    from PIL import Image, ImageDraw, ImageFont

    ARQ = {"LuckiestGuy": "LuckiestGuy.ttf", "FredokaOne": "FredokaOne.ttf"}
    cache = {}

    def fonte(familia, px):
        px = max(1, int(px))
        k = (familia, px)
        if k not in cache:
            arq = os.path.join(fontes or "", ARQ.get(familia, "GothamSSm.ttf"))
            if not os.path.isfile(arq):
                arq = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
            base = ImageFont.truetype(arq, 100)
            a, d = base.getmetrics()
            cache[k] = ImageFont.truetype(arq, max(1, round(px * 100 / (a + d))))
        return cache[k]

    emoji = None
    arq_emoji = "/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf"
    if os.path.isfile(arq_emoji):
        emoji = ImageFont.truetype(arq_emoji, 109)

    def eh_emoji(c):
        return ord(c) >= 0x2600 and ord(c) not in range(0x3000, 0xE000)

    def largura(f, s):
        return sum(f.size * 1.2 if eh_emoji(c) else 0 for c in s) + f.getlength("".join(c for c in s if not eh_emoji(c) and c != "\ufe0f"))

    def quebrar(f, texto, larg):
        linhas = []
        for par in texto.split("\n"):
            atual = ""
            for p in par.split(" "):
                t = (atual + " " + p).strip()
                if atual and largura(f, t) > larg:
                    linhas.append(atual)
                    atual = p
                else:
                    atual = t
            linhas.append(atual)
        return linhas

    def rgba(c, a=1.0):
        return tuple(round(max(0, min(1, x)) * 255) for x in c) + (round(a * 255),)

    def desenhar(no, tela, x0, y0, w, h, esc):
        for f in sorted(no["filhos"], key=lambda f: f["z"]):
            fw = f["tam"][0] * w + f["tam"][1] * esc
            fh = f["tam"][2] * h + f["tam"][3] * esc
            fx = x0 + f["pos"][0] * w + f["pos"][1] * esc - f["ancora"][0] * fw
            fy = y0 + f["pos"][2] * h + f["pos"][3] * esc - f["ancora"][1] * fh
            camada = Image.new("RGBA", tela.size)
            d = ImageDraw.Draw(camada)
            esp = round(f.get("espessura", 0) * esc)
            caixa = [fx, fy, fx + fw, fy + fh]
            if f["fundoTransp"] < 1 and fw > 1 and fh > 1:
                raio = f.get("raio", 0) * min(fw, fh)
                if esp and "contorno" in f:
                    d.rounded_rectangle([caixa[0] - esp, caixa[1] - esp, caixa[2] + esp, caixa[3] + esp], raio + esp, rgba(f["contorno"]))
                d.rounded_rectangle(caixa, raio, rgba(f["fundo"], 1 - f["fundoTransp"]))
            if f.get("texto"):
                lo, hi = 1, 100
                while lo < hi:
                    m = (lo + hi + 1) // 2
                    ft = fonte(f["fonte"], m * esc)
                    ls = quebrar(ft, f["texto"], fw)
                    if len(ls) * m * esc <= fh and max(largura(ft, s) for s in ls) <= fw + 1:
                        lo = m
                    else:
                        hi = m - 1
                ft = fonte(f["fonte"], lo * esc)
                ls = quebrar(ft, f["texto"], fw)
                if len(ls) * lo * esc > fh + 2 or max(largura(ft, s) for s in ls) > fw + 2:
                    print("  AVISO texto não cabe:", repr(f["texto"]))
                y = fy + (fh - len(ls) * lo * esc) / 2
                for s in ls:
                    lw = largura(ft, s)
                    x = fx if f["lado"] == "Left" else fx + (fw - lw) / 2
                    for c in s:
                        if eh_emoji(c) and emoji:
                            g = Image.new("RGBA", (136, 128))
                            ImageDraw.Draw(g).text((0, 0), c, font=emoji, embedded_color=True)
                            t = max(2, round(ft.size * 1.05))
                            g = g.resize((t, t))
                            camada.alpha_composite(g, (max(0, round(x)), max(0, round(y))))
                            x += ft.size * 1.2
                        elif c != "\ufe0f":
                            d.text((x, y), c, font=ft, fill=rgba(f["cor"]), stroke_width=esp if "contorno" in f and f["fundoTransp"] >= 1 else 0, stroke_fill=rgba(f.get("contorno", (0, 0, 0))))
                            x += ft.getlength(c)
                    y += lo * esc
            desenhar(f, camada, fx, fy, fw, fh, esc)
            if f["rot"]:
                camada = camada.rotate(-f["rot"], center=(fx + fw / 2, fy + fh / 2), resample=Image.BICUBIC)
            tela.alpha_composite(camada)

    os.makedirs(pasta, exist_ok=True)
    feitas = {}
    for p in cena["pecas"]:
        for g in p.get("gui", []):
            sx, sy, sz = p["s"]
            w, h = {"Front": (sx, sy), "Back": (sx, sy), "Left": (sz, sy), "Right": (sz, sy)}.get(g["face"], (sx, sz))
            cw, ch = max(1, w * g["pps"]), max(1, h * g["pps"])
            chave = json.dumps([g, w, h], sort_keys=True)
            if chave not in feitas:
                esc = min(4.0, 1100 / max(cw, ch))
                tela = Image.new("RGBA", (max(1, round(cw * esc)), max(1, round(ch * esc))))
                desenhar(g, tela, 0, 0, tela.width, tela.height, esc)
                nome = os.path.join(pasta, f"gui_{len(feitas):04d}.png")
                tela.save(nome)
                feitas[chave] = nome
            g["img"] = feitas[chave]
    return len(feitas)


# ---------------------------------------------------------------- dentro do Blender
def montar(cena, amostras, res):
    import bmesh
    import bpy
    from mathutils import Matrix, Vector

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    TROCA = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Y para cima → Z para cima

    def malha(nome, criar, liso=False):
        me = bpy.data.meshes.new(nome)
        bm = bmesh.new()
        criar(bm)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = liso and len(f.verts) <= 4
        bm.to_mesh(me)
        bm.free()
        me.materials.append(None)
        return me

    def cunha(bm):
        v = [bm.verts.new(p) for p in ((-0.5, -0.5, -0.5), (-0.5, -0.5, 0.5), (-0.5, 0.5, 0.5), (0.5, -0.5, -0.5), (0.5, -0.5, 0.5), (0.5, 0.5, 0.5))]
        for f in ((0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)):
            bm.faces.new([v[i] for i in f])

    esfera = lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=0.5)
    MALHAS = {
        "Block": malha("bloco", lambda bm: bmesh.ops.create_cube(bm, size=1)),
        "Ball": malha("bola", esfera, True),
        "Cylinder": malha("cilindro", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, segments=36, radius1=0.5, radius2=0.5, depth=1, matrix=Matrix.Rotation(math.pi / 2, 4, "Y")), True),
        "Wedge": malha("cunha", cunha),
    }
    MALHAS["Ellipsoid"] = MALHAS["Ball"]

    def linear(c):
        return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]

    mats = {}

    def ligar(nt, a, b):
        nt.links.new(a, b)

    def material(p):
        k = (tuple(round(x, 3) for x in p["c"]), p["m"], round(p["t"], 2), round(p["r"], 2))
        if k in mats:
            return mats[k]
        m = bpy.data.materials.new("m%d" % len(mats))
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        cor = linear(p["c"]) + [1]
        b.inputs["Base Color"].default_value = cor
        rug = {"Metal": 0.35, "DiamondPlate": 0.4, "Glass": 0.05, "SmoothPlastic": 0.45, "Marble": 0.2}.get(p["m"], 0.8)
        b.inputs["Roughness"].default_value = max(0.05, rug - p["r"])
        b.inputs["Metallic"].default_value = 0.6 if p["m"] in ("Metal", "DiamondPlate") else 0
        if p["m"] == "Neon":
            b.inputs["Emission Color"].default_value = cor
            b.inputs["Emission Strength"].default_value = 1.6
        if p["t"] > 0:
            b.inputs["Alpha"].default_value = 1 - p["t"]
        textura = {"WoodPlanks": (1.1, 0.75), "Wood": (0.7, 0.85), "Brick": (1.4, 0.8), "Grass": (1.5, 0.8), "LeafyGrass": (1.5, 0.8), "Asphalt": (3, 0.85), "Concrete": (0.8, 0.93), "Pavement": (0.8, 0.9)}.get(p["m"])
        if textura:
            geo = nt.nodes.new("ShaderNodeNewGeometry")
            if p["m"] == "Brick":
                t = nt.nodes.new("ShaderNodeTexBrick")
                t.inputs["Color1"].default_value = cor
                t.inputs["Color2"].default_value = [c * 0.8 for c in cor[:3]] + [1]
                t.inputs["Mortar"].default_value = [min(1, c * 1.5 + 0.1) for c in cor[:3]] + [1]
                t.inputs["Scale"].default_value = 0.5
                rot = nt.nodes.new("ShaderNodeMapping")
                rot.inputs["Rotation"].default_value = (math.pi / 2, 0, 0)
                ligar(nt, geo.outputs["Position"], rot.inputs["Vector"])
                ligar(nt, rot.outputs["Vector"], t.inputs["Vector"])
                ligar(nt, t.outputs["Color"], b.inputs["Base Color"])
            else:
                t = nt.nodes.new("ShaderNodeTexNoise")
                t.inputs["Scale"].default_value = textura[0]
                mapa = nt.nodes.new("ShaderNodeMapping")
                if "Wood" in p["m"]:
                    mapa.inputs["Scale"].default_value = (0.25, 0.25, 3)
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                mix.inputs["A"].default_value = [c * textura[1] * 0.85 for c in cor[:3]] + [1]
                mix.inputs["B"].default_value = cor
                ligar(nt, geo.outputs["Position"], mapa.inputs["Vector"])
                ligar(nt, mapa.outputs["Vector"], t.inputs["Vector"])
                ligar(nt, t.outputs["Fac"] if "Fac" in t.outputs else t.outputs[0], mix.inputs["Factor"])
                ligar(nt, mix.outputs["Result"], b.inputs["Base Color"])
        mats[k] = m
        return m

    imagens = {}

    def material_gui(arq):
        if arq not in imagens:
            m = bpy.data.materials.new("gui")
            m.use_nodes = True
            nt = m.node_tree
            b = nt.nodes["Principled BSDF"]
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(arq)
            ligar(nt, t.outputs["Color"], b.inputs["Base Color"])
            ligar(nt, t.outputs["Color"], b.inputs["Emission Color"])
            ligar(nt, t.outputs["Alpha"], b.inputs["Alpha"])
            b.inputs["Emission Strength"].default_value = 0.15
            b.inputs["Roughness"].default_value = 0.7
            imagens[arq] = m
        return imagens[arq]

    plano = bpy.data.meshes.new("plano")
    plano.from_pydata([(-0.5, -0.5, 0), (0.5, -0.5, 0), (0.5, 0.5, 0), (-0.5, 0.5, 0)], [], [(0, 1, 2, 3)])
    uv = plano.uv_layers.new()
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = c
    plano.materials.append(None)
    FACES = {  # normal, direita de quem lê, cima
        "Front": ((0, 0, -1), (-1, 0, 0), (0, 1, 0)),
        "Back": ((0, 0, 1), (1, 0, 0), (0, 1, 0)),
        "Left": ((-1, 0, 0), (0, 0, 1), (0, 1, 0)),
        "Right": ((1, 0, 0), (0, 0, -1), (0, 1, 0)),
        "Top": ((0, 1, 0), (0, 0, -1), (-1, 0, 0)),
        "Bottom": ((0, -1, 0), (0, 0, -1), (1, 0, 0)),
    }

    def objeto(me, mat, mw):
        o = bpy.data.objects.new("p", me)
        o.matrix_world = mw
        o.material_slots[0].link = "OBJECT"
        o.material_slots[0].material = mat
        sc.collection.objects.link(o)
        return o

    for p in cena["pecas"]:
        x, y, z, a, b, c, d, e, f, g, h, i = p["cf"]
        cf = TROCA @ Matrix(((a, b, c, x), (d, e, f, y), (g, h, i, z), (0, 0, 0, 1)))
        s = list(p["s"])
        if p["f"] == "Ball":
            s = [min(s)] * 3
        elif p["f"] == "Cylinder":
            s[1] = s[2] = min(s[1], s[2])
        if p["t"] < 1:
            objeto(MALHAS.get(p["f"], MALHAS["Block"]), material(p), cf @ Matrix.Diagonal((*s, 1)))
        for gui in p.get("gui", []):
            n, dir_, cima = (Vector(v) for v in FACES[gui["face"]])
            tam = Vector(s)
            w, alt = abs(dir_.dot(tam)), abs(cima.dot(tam))
            pos = n * (abs(n.dot(tam)) / 2 + 0.012)
            base = Matrix((dir_, cima, n)).transposed().to_4x4()
            objeto(plano, material_gui(gui["img"]), cf @ Matrix.Translation(pos) @ base @ Matrix.Diagonal((w, alt, 1, 1)))
    for l in cena["luzes"]:
        dado = bpy.data.lights.new("luz", "AREA")
        dado.shape = "DISK"
        dado.size = 2
        dado.energy = l["brilho"] * l["alcance"] ** 2 * 0.55
        dado.color = linear(l["c"])
        o = bpy.data.objects.new("luz", dado)
        x, y, z = l["cf"][:3]
        o.location = (x, -z, y - 0.4)
        sc.collection.objects.link(o)

    sol = bpy.data.lights.new("sol", "SUN")
    sol.energy = 3.6
    sol.angle = 0.03
    sol.color = (1, 0.95, 0.86)
    o = bpy.data.objects.new("sol", sol)
    o.rotation_euler = Vector((0.5, 0.42, -0.95)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)
    mundo = bpy.data.worlds.new("ceu")
    mundo.use_nodes = True
    fundo = mundo.node_tree.nodes["Background"]
    fundo.inputs[0].default_value = (0.42, 0.68, 1, 1)
    fundo.inputs[1].default_value = 0.85
    sc.world = mundo

    sc.render.engine = "CYCLES"
    cy = sc.cycles
    cy.samples = amostras
    cy.use_denoising = True
    cy.max_bounces = 4
    cy.diffuse_bounces = 2
    cy.glossy_bounces = 2
    cy.transparent_max_bounces = 12
    cy.use_adaptive_sampling = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = "Standard"
    sc.render.use_persistent_data = True
    sc.render.image_settings.file_format = "PNG"
    return sc


def renderizar(cena, saida, nomes, amostras, res):
    import bpy
    from mathutils import Vector

    sc = montar(cena, amostras, res)
    for nome in nomes:
        pos, alvo, fov = CAMERAS[nome]
        cam = bpy.data.cameras.new(nome)
        cam.sensor_fit = "VERTICAL"
        cam.angle_y = math.radians(fov)
        cam.clip_end = 1500
        o = bpy.data.objects.new(nome, cam)
        a = Vector((pos[0], -pos[2], pos[1]))
        b = Vector((alvo[0], -alvo[2], alvo[1]))
        o.location = a
        o.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
        sc.camera = o
        sc.render.filepath = os.path.join(saida, nome + ".png")
        bpy.ops.render.render(write_still=True)
        print("OK", sc.render.filepath, flush=True)


def opcao(args, nome, padrao):
    if nome in args:
        i = args.index(nome)
        v = args[i + 1]
        del args[i : i + 2]
        return v
    return padrao


if __name__ == "__main__":
    dentro = "bpy" in sys.modules or "--dentro" in sys.argv
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    amostras = int(opcao(args, "--amostras", "24"))
    res = tuple(int(x) for x in opcao(args, "--res", "1280x720").split("x"))
    fontes = opcao(args, "--fontes", None)
    if len(args) < 2:
        print(__doc__)
        sys.exit(1)
    arq, saida = os.path.abspath(args[0]), os.path.abspath(args[1])
    nomes = args[2].split(",") if len(args) > 2 else [n for n in CAMERAS if not n.startswith("cat_")]
    desconhecidas = [n for n in nomes if n not in CAMERAS]
    if desconhecidas:
        print("Câmera desconhecida:", ", ".join(desconhecidas), "| existem:", ", ".join(CAMERAS))
        sys.exit(1)
    with open(arq, encoding="utf-8") as f:
        cena = json.load(f)
    if dentro:
        renderizar(cena, saida, nomes, amostras, res)
    else:
        os.makedirs(saida, exist_ok=True)
        print(desenhar_guis(cena, os.path.join(saida, "guis"), fontes), "placas desenhadas", flush=True)
        pronto = os.path.join(saida, "cena_pronta.json")
        with open(pronto, "w", encoding="utf-8") as f:
            json.dump(cena, f)
        cmd = ["blender", "-b", "--factory-startup", "-P", os.path.abspath(__file__), "--", pronto, saida, ",".join(nomes), "--amostras", str(amostras), "--res", "%dx%d" % res]
        sys.exit(subprocess.call(cmd, stdout=None))
