"""Núcleo do kit 3D do Mercado Maluco: paleta, formas fechadas, sombreado e malha final.

1 unidade = 1 stud. No Blender +Z é para cima e a FRENTE é +Y; na exportação isso vira
+Y para cima e -Z (LookVector) no Roblox. Toda peça é uma casca fechada; peças se
atravessam em vez de usar booleanos. A cor vem de UM material: cada face aponta para uma
rampa (escuro -> claro) da paleta 256x256 e a altura na rampa guarda luz e oclusão.
"""
import colorsys
import math
import os
import struct
import zlib

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
PASTA = os.path.join(RAIZ, "assets", "modelos")
PALETA = os.path.join(PASTA, "paleta.png")

# ------------------------------------------------------------------ paleta
# "tinta" é a célula transparente: no Roblox deixa ver o MeshPart.Color (skins, rótulos).
CORES = {
    "tinta": "#E4262C",
    # encarte de ofertas
    "amarelo": "#FFD21F", "vermelho": "#E4262C", "creme": "#FFF6DC", "noite": "#22264B", "verde": "#2FA35A",
    "branco": "#FFFFFF", "vinho": "#8E1230", "laranja": "#FF8A1E", "rosa": "#FF9FB4", "azul": "#2F7FE0",
    "verde2": "#1C5C30",
    # produtos
    "arroz": "#F5F0E1", "feijao": "#7A4429", "carioca": "#DDB184", "croco": "#3CAA50",
    "croco2": "#FFE15A", "biscoito": "#D98A3D", "gota": "#5A3018", "nuvem": "#96CDF5", "papel": "#F4F8FF",
    "banana": "#FFD628", "banana2": "#8A6420", "leite": "#FAFAFA", "leite2": "#3278DC", "refri": "#E13278",
    "refri2": "#3CE6DC", "pao": "#DEA054", "pao2": "#A8662D", "miolo": "#FFE3AE", "cafe": "#5A3424",
    "cafe2": "#FF821E", "sabao": "#825ADC", "sabao2": "#78F0AA", "bolha": "#CFF7FF", "carne": "#D6464B",
    "gordura": "#FFE6D6", "isopor": "#F2F5FA", "sorvete": "#FF96BE", "calda": "#6E3C28", "lava": "#FF5A1F",
    # materiais
    "papelao": "#CF9A5F", "papelao2": "#A8743F", "fita": "#F3DDAE", "aco": "#BEC4CC", "aco2": "#8A93A3",
    "chumbo": "#4A5068", "pneu": "#33364A", "vidro": "#8FD8F2", "brasa": "#FFB23A", "madeira": "#B9783F",
    "tijolo": "#D9694A", "ouro": "#FFC828", "ouro2": "#E79A12", "rubi": "#E8284A", "esmeralda": "#22B573",
    # bichos e frutas
    "pena": "#FFFBF0", "pena2": "#F1DDBB", "crista": "#E8323A", "bico": "#FFA62B", "casca": "#2C8C3E",
    "casca2": "#8FD45A", "polpa": "#FF5463", "semente": "#2B1B22", "palha": "#E9BE5C", "folha": "#5FBF3F",
}
COLUNAS, LINHAS, CW, CH = 16, 8, 16, 32
_CELULA = {nome: (i % COLUNAS, i // COLUNAS) for i, nome in enumerate(CORES)}


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def _rampa(cor, t):
    """Cor na altura t (0 sombra, 0.5 cor pura, 1 luz) com desvio de matiz: sombra fria, luz quente."""
    h, s, v = colorsys.rgb_to_hsv(*cor)
    k = (t - .5) * 2
    alvo, giro = (.72, .055) if k < 0 else (.14, .03)
    d = (alvo - h + .5) % 1 - .5
    h2 = (h + max(-giro, min(giro, d)) * abs(k)) % 1
    if k < 0:
        s2, v2 = min(1, s + (.10 + .10 * (1 - s)) * -k), v * (1 - .40 * -k)
        if s < .12:
            h2 = .70 if s < .02 else h2
    else:
        s2, v2 = s * (1 - .30 * k), v + (1 - v) * .45 * k
    return colorsys.hsv_to_rgb(h2, s2, v2)


def gravar_paleta():
    larg, alt = COLUNAS * CW, LINHAS * CH
    px = bytearray(b"\xff\xff\xff\xff" * (larg * alt))
    for nome, (c, l) in _CELULA.items():
        for y in range(CH):
            cor = _rgb(CORES[nome]) if nome == "tinta" else _rampa(_rgb(CORES[nome]), 1 - (y + .5) / CH)
            rgba = bytes(round(max(0, min(1, x)) * 255) for x in cor) + (b"\x00" if nome == "tinta" else b"\xff")
            i = ((l * CH + y) * larg + c * CW) * 4
            px[i:i + CW * 4] = rgba * CW
    bruto = b"".join(b"\x00" + bytes(px[y * larg * 4:(y + 1) * larg * 4]) for y in range(alt))

    def bloco(tag, dados):
        return struct.pack(">I", len(dados)) + tag + dados + struct.pack(">I", zlib.crc32(tag + dados))
    os.makedirs(PASTA, exist_ok=True)
    with open(PALETA, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloco(b"IHDR", struct.pack(">IIBBBBB", larg, alt, 8, 6, 0, 0, 0))
                + bloco(b"IDAT", zlib.compress(bruto, 9)) + bloco(b"IEND", b""))


def material():
    m = bpy.data.materials.get("MercadoKit")
    if m:
        return m
    m = bpy.data.materials.new("MercadoKit")
    if not m.node_tree:
        m.use_nodes = True
    n = m.node_tree.nodes
    bsdf = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    tex = n.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(PALETA, check_existing=True)
    tex.image.alpha_mode = "CHANNEL_PACKED"
    tex.location = (-320, 200)
    m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = .62
    bsdf.inputs["Specular IOR Level"].default_value = .3
    m.use_backface_culling = True
    return m


# ------------------------------------------------------------------ peças
class Peca:
    """Casca fechada: v = vértices, f = [(índices, cor)], ang = ângulo máximo que ainda suaviza."""

    def __init__(self, v, f, ang=42):
        self.v, self.f, self.ang = [Vector(p) for p in v], f, ang

    def cada(self, fn):
        self.v = [Vector(fn(p)) for p in self.v]
        return self

    def mover(self, x=0, y=0, z=0):
        d = Vector((x, y, z))
        return self.cada(lambda p: p + d)

    def girar(self, eixo, graus, em=(0, 0, 0)):
        m, o = Matrix.Rotation(math.radians(graus), 3, eixo), Vector(em)
        return self.cada(lambda p: m @ (p - o) + o)

    def escala(self, x, y=None, z=None, em=(0, 0, 0)):
        y, z, o = x if y is None else y, x if z is None else z, Vector(em)
        return self.cada(lambda p: Vector(((p.x - o.x) * x, (p.y - o.y) * y, (p.z - o.z) * z)) + o)

    def copia(self):
        return Peca(self.v, list(self.f), self.ang)

    def espelho(self):
        """Cópia refletida em X (com o sentido das faces corrigido)."""
        return Peca([(-p.x, p.y, p.z) for p in self.v], [(tuple(reversed(i)), c) for i, c in self.f], self.ang)

    def suave(self, ang):
        self.ang = ang
        return self


def anel(n, rx, ry=None, z=0, e=2, x=0, y=0, fase=.5):
    """Superelipse: e=2 elipse, e=4 quase quadrado. Anti-horário visto de cima."""
    ry, r = rx if ry is None else ry, []
    for k in range(n):
        a = math.tau * (k + fase) / n
        c, s = math.cos(a), math.sin(a)
        r.append(Vector((x + rx * math.copysign(abs(c) ** (2 / e), c), y + ry * math.copysign(abs(s) ** (2 / e), s), z)))
    return r


def quadro(w, d, r, z=0, s=1, x=0, y=0):
    """Retângulo de cantos redondos (s segmentos por canto); w, d = largura e fundo totais."""
    pts = []
    for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for k in range(s + 1):
            a = math.pi / 2 * (q + k / s)
            pts.append(Vector((x + sx * (w / 2 - r) + r * math.cos(a), y + sy * (d / 2 - r) + r * math.sin(a), z)))
    return pts


def loft(aneis, cor, pontas=(None, None), ang=42):
    """Pele sobre anéis de mesma contagem. `cor`: nome, lista [base, faixas..., topo] ou f(faixa, lado).
    Ponta None = tampa plana; Vector = bico."""
    n, m = len(aneis[0]), len(aneis)
    v = [p for a in aneis for p in a]
    pega = cor if callable(cor) else (lambda i, j: cor[i + 1]) if isinstance(cor, (list, tuple)) else (lambda i, j: cor)
    f = []
    for i in range(m - 1):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            f.append(((a, b, b + n, a + n), pega(i, j)))
    for topo, ponta in enumerate(pontas):
        base, i = (m - 1) * n if topo else 0, m - 1 if topo else -1
        if ponta is None:
            idx = range(base, base + n) if topo else range(base + n - 1, base - 1, -1)
            f.append((tuple(idx), pega(i, 0)))
        else:
            v.append(Vector(ponta))
            for j in range(n):
                a, b = base + j, base + (j + 1) % n
                f.append(((a, b, len(v) - 1) if topo else (b, a, len(v) - 1), pega(i, j)))
    return Peca(v, f, ang)


def torno(perfil, n, cor, e=2, achata=1, pontas=(None, None), ang=42, fase=.5):
    """Sólido de revolução: perfil = [(raio, z)]; raio 0 nas pontas vira bico."""
    p, bico = list(perfil), list(pontas)
    if p[0][0] == 0:
        bico[0] = (0, 0, p.pop(0)[1])
    if p[-1][0] == 0:
        bico[1] = (0, 0, p.pop()[1])
    return loft([anel(n, r, r * achata, z, e, fase=fase) for r, z in p], cor, bico, ang)


def esfera(rx, ry, rz, n, m, cor, ang=80):
    ps = [(math.sin(math.pi * k / m), -math.cos(math.pi * k / m)) for k in range(1, m)]
    return loft([anel(n, rx * r, ry * r, rz * z) for r, z in ps], cor, ((0, 0, -rz), (0, 0, rz)), ang)


def bloco(w, d, h, c, cor, ang=30, **faces):
    """Caixa chanfrada (44 triângulos), centrada em x/y com base em z=0.
    Cores por face: frente, tras, topo, base, dir (+x), esq (-x), quina."""
    W, D, H = w / 2, d / 2, h / 2
    v, ix = [], {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for eixo, p in enumerate(((sx * W, sy * (D - c), sz * (H - c)), (sx * (W - c), sy * D, sz * (H - c)),
                                          (sx * (W - c), sy * (D - c), sz * H))):
                    ix[sx, sy, sz, eixo] = len(v)
                    v.append(Vector(p) + Vector((0, 0, H)))
    f, centro = [], Vector((0, 0, H))

    def face(idx, nome):
        a, b, e = (v[i] for i in idx[:3])
        if (b - a).cross(e - a).dot(sum((v[i] for i in idx), Vector()) / len(idx) - centro) < 0:
            idx = idx[::-1]
        f.append((tuple(idx), faces.get(nome) or (faces.get("quina") or cor)))
    S = (-1, 1)
    voltas = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for s, (nx, ny, nz) in zip(S, (("esq", "tras", "base"), ("dir", "frente", "topo"))):
        for nome, eixo, mk in ((nx, 0, lambda a, b: (s, a, b)), (ny, 1, lambda a, b: (a, s, b)), (nz, 2, lambda a, b: (a, b, s))):
            idx = [ix[(*mk(a, b), eixo)] for a, b in voltas]
            f_cor = faces.get(nome) or cor
            face(idx, nome)
            f[-1] = (f[-1][0], f_cor)
    for a in S:
        for b in S:
            face([ix[a, b, -1, 0], ix[a, b, 1, 0], ix[a, b, 1, 1], ix[a, b, -1, 1]], "quina")
            face([ix[a, -1, b, 0], ix[a, 1, b, 0], ix[a, 1, b, 2], ix[a, -1, b, 2]], "quina")
            face([ix[-1, a, b, 1], ix[1, a, b, 1], ix[1, a, b, 2], ix[-1, a, b, 2]], "quina")
            for z in S:
                face([ix[a, b, z, 0], ix[a, b, z, 1], ix[a, b, z, 2]], "quina")
    return Peca(v, f, ang)


def tubo(pts, r, n, cor, bicos=(None, None), fechado=False, ang=50, achata=1, cima=(0, 0, 1)):
    """Tubo ao longo de uma linha. r = raio ou lista; achata = razão do 2º eixo; bicos = avanço das pontas."""
    pts, m = [Vector(p) for p in pts], len(pts)
    raios = r if isinstance(r, (list, tuple)) else [r] * m
    ref, aneis = Vector(cima), []
    for i, p in enumerate(pts):
        a = pts[i - 1] if i or fechado else p
        b = pts[(i + 1) % m] if i < m - 1 or fechado else p
        t = ((p - a).normalized() + (b - p).normalized()).normalized()
        lado = t.cross(ref)
        if lado.length < 1e-4:
            lado = t.cross(Vector((1, 0, 0)))
        lado.normalize()
        ref = lado.cross(t).normalized()
        # nas quinas o anel abre para o tubo não estrangular
        abre = 1 / max(.5, math.cos(t.angle((b - p) if (b - p).length else t, 0)))
        aneis.append([p + (lado * math.cos(k) * abre + ref * math.sin(k) * achata) * raios[i]
                      for k in (math.tau * (j + .5) / n for j in range(n))])
    if fechado:
        q = Peca([p for a in aneis for p in a], [], ang)
        for i in range(m):
            for j in range(n):
                a, b, c = i * n + j, i * n + (j + 1) % n, (i + 1) % m
                k = cor(i, j) if callable(cor) else cor
                q.f.append(((a, b, c * n + (j + 1) % n, c * n + j), k))
        return q
    pontas = [None if bicos[k] is None else pts[-k] + (pts[-k] - pts[1 - 3 * k]).normalized() * bicos[k] for k in (0, 1)]
    return loft(aneis, cor, pontas, ang)


# ------------------------------------------------------------------ apliques (u = direita de quem olha, v = cima, h = para fora)
def almofada(contorno, alto, cor, borda=.012, fundo=.05, centro=None, ang=25):
    """Aplique barato (2n triângulos): borda rente, centro estufado, fundo enterrado."""
    n = len(contorno)
    c = centro or (sum(p[0] for p in contorno) / n, sum(p[1] for p in contorno) / n)
    v = [(u, w, borda) for u, w in contorno] + [(*c, alto), (*c, -fundo)]
    f = []
    for j in range(n):
        k = (j + 1) % n
        f += [((j, k, n), cor), ((k, j, n + 1), cor)]
    return Peca(v, f, ang)


def placa(contorno, alto, cor, fundo=.05, lado=None, ang=25):
    """Aplique de contorno qualquer (4n-4 triângulos): prisma da superfície enterrada até `alto`."""
    n = len(contorno)
    v = [(u, w, -fundo) for u, w in contorno] + [(u, w, alto) for u, w in contorno]
    f = [(tuple(range(n - 1, -1, -1)), lado or cor), (tuple(range(n, 2 * n)), cor)]
    f += [((j, (j + 1) % n, n + (j + 1) % n, n + j), lado or cor) for j in range(n)]
    return Peca(v, f, ang)


def disco(r, n=10, ry=None, x=0, y=0, a0=0, a1=360, giro=0):
    """Contorno de disco, elipse ou fatia (corda reta quando a1-a0 < 360)."""
    ry, cheio = r if ry is None else ry, a1 - a0 >= 360
    g = math.radians(giro)
    pts = []
    for k in range(n):
        a = math.radians(a0 + (a1 - a0) * (k + (.5 if cheio else 0)) / (n if cheio else n - 1))
        u, w = r * math.cos(a), ry * math.sin(a)
        pts.append((x + u * math.cos(g) - w * math.sin(g), y + u * math.sin(g) + w * math.cos(g)))
    return pts


def estrela(r1, r2, n=8, giro=0):
    """Contorno do splash de oferta."""
    return [((r1, r2)[k % 2] * math.sin(math.radians(giro) + math.pi * k / n),
             (r1, r2)[k % 2] * math.cos(math.radians(giro) + math.pi * k / n)) for k in range(2 * n)][::-1]


def colar(aplique, alvos, em, normal=(0, 1, 0), cima=(0, 0, 1), giro=0, segue=True):
    """Leva um aplique (u, v, h) para a superfície de `alvos`, projetando cada vértice."""
    n = Vector(normal).normalized()
    up = (Vector(cima) - n * Vector(cima).dot(n)).normalized()
    dir_ = up.cross(n)
    alvos = alvos if isinstance(alvos, (list, tuple)) else [alvos]
    v, f = [], []
    for a in alvos:
        f += [tuple(i + len(v) for i in idx) for idx, _ in a.f]
        v += a.v
    bvh = BVHTree.FromPolygons(v, f)
    o, g = Vector(em), math.radians(giro)
    base = bvh.ray_cast(o + n * 50, -n)[0] or o

    def leva(p):
        u, w = p.x * math.cos(g) - p.y * math.sin(g), p.x * math.sin(g) + p.y * math.cos(g)
        q = o + dir_ * u + up * w
        hit = bvh.ray_cast(q + n * 50, -n)[0] if segue else None
        fundo = hit if hit and (hit - base).dot(n) > -.6 * max(.3, (Vector((u, w))).length) else q + n * (base - q).dot(n)
        return fundo + n * p.z
    return aplique.cada(leva)


def olhos(alvo, em, r, afasta, olhar=(0, 0), pupila=.5, contorno=None, alto=.05, n=10, r2=None, normal=(0, 1, 0), cor="branco"):
    """Par de olhos de encarte. Devolve [(branco, pupila...), ...] achatado; r2 = raio do 2º olho (olhar doido)."""
    pecas = []
    for lado, raio in ((-1, r), (1, r2 or r)):
        c = Vector(em) + Vector((-lado * afasta, 0, 0))
        apoio = alvo
        if contorno:
            pecas.append(colar(almofada(disco(raio * 1.24, n), alto * .7, contorno, borda=.028), alvo, c, normal))
            apoio = [*(alvo if isinstance(alvo, (list, tuple)) else [alvo]), pecas[-1]]
        branco = colar(almofada(disco(raio, n), alto, cor, borda=.022), apoio, c, normal)
        ox, oy = olhar(lado) if callable(olhar) else olhar
        p = colar(almofada(disco(raio * pupila, max(6, n - 2)), .02, "noite", borda=.012, fundo=.03), branco,
                  c + Vector((-ox * raio, 0, oy * raio)), normal)
        pecas += [branco, p]
    return pecas


# ------------------------------------------------------------------ malha final
def _raios(n=36):
    r = []
    for k in range(n):
        z = math.sqrt(1 - (k + .5) / n)
        a = k * math.pi * (3 - math.sqrt(5))
        s = math.sqrt(1 - z * z)
        r.append(Vector((s * math.cos(a), s * math.sin(a), z)))
    return r


RAIOS = _raios()


def construir(nome, pecas, limite, pivo="base", ao=.55, chao=True, recentrar=True):
    """Junta as peças num objeto pronto: orientado, triangulado, com normais, UV e origem no pivô."""
    bm = bmesh.new()
    cam_cor, cam_ang = bm.faces.layers.int.new("cor"), bm.faces.layers.float.new("ang")
    nomes = list(CORES)
    for p in pecas:
        vol = 0
        for idx, _ in p.f:
            a = p.v[idx[0]]
            for i in range(1, len(idx) - 1):
                vol += a.dot(p.v[idx[i]].cross(p.v[idx[i + 1]]))
        vs = [bm.verts.new(x) for x in p.v]
        for idx, cor in p.f:
            face = bm.faces.new([vs[i] for i in (idx if vol > 0 else reversed(idx))])
            face[cam_cor], face[cam_ang], face.smooth = nomes.index(cor), math.radians(p.ang), True
    # origem: x/y no centro da caixa; z na base ou no centro
    def limites():
        return [Vector([f(v.co[k] for v in bm.verts) for k in range(3)]) for f in (min, max)]
    lo, hi = limites()
    if recentrar:
        meio = (lo + hi) / 2
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=(-meio.x, -meio.y, -(meio.z if pivo == "centro" else lo.z)))
        lo, hi = limites()
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="SHORT_EDGE", ngon_method="BEAUTY")
    bm.normal_update()
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    tris = len(bm.faces)
    if tris > limite:
        raise ValueError(f"{nome}: {tris} triângulos > limite {limite}")
    tam = hi - lo
    alcance = .32 * max(tam)
    bvh = BVHTree.FromBMesh(bm)
    uvl = bm.loops.layers.uv.new("UVMap")
    normais = [None] * sum(len(f.loops) for f in bm.faces)
    k = 0
    for f in bm.faces:
        for l in f.loops:
            l.index = k
            k += 1
    for v in bm.verts:
        faces = list(v.link_faces)
        grupo = {f: f for f in faces}

        def raiz(f):
            while grupo[f] is not f:
                f = grupo[f]
            return f
        for e in v.link_edges:
            if len(e.link_faces) == 2:
                a, b = e.link_faces
                if a.normal.angle(b.normal, 0) <= min(a[cam_ang], b[cam_ang]):
                    grupo[raiz(a)] = raiz(b)
        for r in {raiz(f) for f in faces}:
            membros = [f for f in faces if raiz(f) is r]
            loops = [next(l for l in f.loops if l.vert is v) for f in membros]
            # peso por área x ângulo: o plano grande manda e o chanfro absorve a curva
            no = sum((f.normal * f.calc_area() * l.calc_angle() for f, l in zip(membros, loops)), Vector())
            no = no.normalized() if no.length > 1e-12 else membros[0].normal.copy()
            meio = sum((f.calc_center_median() for f in membros), Vector()) / len(membros)
            o = v.co.lerp(meio, .06) + no * (.004 * max(tam))
            q = no.to_track_quat("Z", "Y").to_matrix()
            oc = 0
            for raio in RAIOS:
                d = q @ raio
                dist = bvh.ray_cast(o, d, alcance)[3]
                if chao and d.z < -1e-3:
                    ate = (o.z - lo.z) / -d.z
                    if ate < alcance and (dist is None or ate < dist):
                        dist = ate + alcance * .35
                if dist is not None and dist < alcance:
                    oc += 1 - dist / alcance
            oc /= len(RAIOS)
            alt = (v.co.z - lo.z) / max(tam.z, 1e-6)
            tom = .56 + .30 * (alt - .45) + .07 * no.z - ao * oc
            nx, ny = (v.co.x - lo.x) / max(tam.x, 1e-6) - .5, (v.co.y - lo.y) / max(tam.y, 1e-6) - .5
            for l in loops:
                c, li = _CELULA[nomes[l.face[cam_cor]]]
                t = max(.09, min(.91, tom)) + .03 * (.8 * ny - .45 * nx)
                l[uvl].uv = ((c * CW + CW / 2 + 5 * (.8 * nx + .5 * ny + .12 * alt)) / (COLUNAS * CW),
                             1 - (li * CH + (1 - t) * CH) / (LINHAS * CH))
                normais[l.index] = no.copy()
    bm.faces.layers.int.remove(cam_cor)
    bm.faces.layers.float.remove(bm.faces.layers.float["ang"])
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material())
    me.normals_split_custom_set(normais)
    ob = bpy.data.objects.new(nome, me)
    ob["limite"] = limite
    return ob
