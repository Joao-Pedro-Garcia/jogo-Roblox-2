"""Os 12 produtos e a caixa de papelão. Cada produto é um personagem: silhueta e humor próprios."""
import math

from mathutils import Vector

from kit import (almofada, anel, bloco, colar, disco, esfera, estrela, loft, olhos, placa, quadro, torno, tubo)

FRENTE = (0, 1, 0)


def arco(r, esp, a0, a1, n=4, x=0, y=0):
    """Contorno de um arco grosso (sorriso, olho fechado, bigode)."""
    ang = [math.radians(a0 + (a1 - a0) * k / (n - 1)) for k in range(n)]
    afina = [.45 if k in (0, n - 1) else 1 for k in range(n)]
    fora = [(x + (r + esp / 2 * f) * math.cos(a), y + (r + esp / 2 * f) * math.sin(a)) for a, f in zip(ang, afina)]
    dentro = [(x + (r - esp / 2 * f) * math.cos(a), y + (r - esp / 2 * f) * math.sin(a)) for a, f in zip(ang, afina)]
    return fora + dentro[::-1]


def zigue(aneis_z, n, amplitude):
    """Alterna a altura de um anel: vira a faixa serrilhada do encarte."""
    return [p + Vector((0, 0, amplitude if k % 2 else -amplitude)) for k, p in enumerate(aneis_z)]


def sobrancelha(alvo, x, z, larg, giro, esp=.055, cor="noite", alto=.05):
    c = [(-larg / 2, -esp / 2), (larg / 2, -esp * .3), (larg / 2, esp * .5), (-larg / 2, esp * .7)]
    if x > 0:
        c = [(-u, v) for u, v in c][::-1]
    return colar(placa(c, alto, cor, .03), alvo, (x, 0, z), giro=giro)


def arroz():
    n = 12
    topete = [.02, .17, -.02, .22, .0, .13]   # cabelo de quem não dorme (igual na frente e atrás)
    corpo = loft([anel(n, .44, .27, 0, 3), anel(n, .55, .37, .09, 3), zigue(anel(n, .60, .42, .38, 3), n, .045),
                  anel(n, .585, .41, .86, 3), anel(n, .45, .25, 1.12, 2.6), anel(n, .33, .13, 1.21, 2.4), anel(n, .34, .13, 1.28, 2.4),
                  [p + Vector((0, 0, topete[k if k < 6 else 11 - k])) for k, p in enumerate(anel(n, .57, .07, 1.38, 2.2))]],
                 ["vermelho", "vermelho", "vermelho", "arroz", "arroz", "arroz", "vermelho", "arroz", "arroz"], ang=50)
    p = [corpo]
    p += olhos(corpo, (0, 0, .83), .15, .215, lambda l: (.35, .30) if l < 0 else (-.25, -.35), .42, "noite", r2=.205)
    bigode = [(-.42, .15), (-.30, .02), (-.12, -.07), (0, -.02), (.12, -.07), (.30, .02), (.42, .15), (.24, .11), (0, .07), (-.24, .11)]
    p.append(colar(placa(bigode, .075, "noite", .05), corpo, (0, 0, .54)))
    p += [sobrancelha(corpo, .24, 1.10, .27, 24, .07), sobrancelha(corpo, -.22, 1.02, .21, 18, .07)]
    return p


def feijao():
    n = 12
    saco = loft([anel(n, .46, .38, 0, 3.4), anel(n, .60, .49, .10, 3.4), zigue(anel(n, .61, .50, .26, 3), n, .04),
                 zigue(anel(n, .58, .48, .60, 2.8), n, .04), anel(n, .49, .41, .80, 2.4), anel(n, .57, .48, .86, 2.4),
                 anel(n, .55, .46, .95, 2.4), anel(n, .43, .35, .92, 2.4)],
                ["feijao", "feijao", "feijao", "amarelo", "feijao", "amarelo", "amarelo", "amarelo", "gota"],
                (None, (0, 0, .98)), 50)
    p = [saco]
    for x, y, g in ((.28, .08, 40), (-.29, .10, -35), (.02, -.22, 90)):
        p.append(esfera(.15, .10, .10, 6, 3, "carioca").girar("Z", g).mover(x, y, .98))
    # o feijão carioca que pula: rim deitado de lado, listrado
    pulo = esfera(.20, .19, .37, 8, 5, "carioca").cada(lambda q: (q.x * (1 - .5 * (q.x > 0)) - 1.5 * q.z * q.z + .06, q.y, q.z))
    pulo.girar("Y", 52).mover(.0, .06, 1.22)
    p.append(pulo)
    p += olhos(pulo, (.0, 0, 1.30), .085, .092, (0, .2), .55, n=8, alto=.03)
    p.append(colar(almofada(disco(.095, 6, .10, a0=180, a1=360), .035, "vinho", centro=(0, -.04)), pulo, (0, 0, 1.175)))
    for x, z, g in ((.27, 1.20, 62), (-.27, 1.20, -62)):
        p.append(colar(almofada([(-.09, 0), (0, -.022), (.09, 0), (0, .022)], .014, "feijao", .01), pulo, (x, 0, z), giro=g))
    p.append(colar(almofada(estrela(.24, .155, 7), .06, "vermelho", .02), saco, (0, 0, .43), giro=-6))
    return p


def biscoito():
    # pacote deitado: loft ao longo de X
    n = 12
    faixas = [(-.78, .40, .035), (-.64, .33, .05), (-.47, .47, .34), (0, .52, .40), (.47, .47, .34), (.64, .33, .05), (.78, .40, .035)]
    aneis = [zigue(anel(n, h, d, x, 2.5), n, .035 if abs(x) > .7 else 0) for x, h, d in faixas]

    def cor(i, j):
        a = math.tau * (j + 1) / n   # 0 = baixo depois do giro
        return "croco2" if math.cos(a) > .45 and 0 < i < 5 else ("croco2" if i in (-1, 0, 5, 6) else "croco")
    corpo = loft(aneis, cor, ang=50).girar("Y", 90).mover(0, 0, .52)
    p = [corpo]
    boca = colar(almofada(disco(.47, 12, .19), .02, "vinho", .025, .06, ang=60), corpo, (0, 0, .43))
    p.append(boca)
    # biscoito mordido no meio da boca
    bola = colar(almofada(disco(.19, 9), .10, "biscoito", .055, .06, ang=30), corpo, (.04, 0, .33))
    p.append(bola)
    for u, v in ((-.08, .05), (.07, .07), (.02, -.08)):
        p.append(colar(almofada(disco(.033, 4), .03, "gota", .01), bola, (.04 + u, 0, .33 + v)))
    for k in range(6):
        x = -.35 + .14 * k
        z = .43 + .19 * math.sqrt(max(0, 1 - (x / .47) ** 2))
        p.append(colar(almofada([(-.065, .02), (0, -.13), (.065, .02)], .06, "branco", .04, .04), corpo, (-x, 0, z)))
    for s in (-1, 1):
        olho = esfera(.17, .17, .19, 8, 4, lambda i, j: "croco" if i >= 1 else "branco")
        olho.girar("X", 28).mover(s * .24, .10, .99)
        p.append(olho)
        p.append(colar(almofada(disco(.05, 6, .085), .03, "noite", .015, .05), olho, (s * .23, 0, .985)))
        p.append(colar(almofada(disco(.035, 5), .03, "noite", .012), corpo, (s * .09, 0, .74)))
    return p


def papel():
    # contorno de rolos encostados: 3 na frente, 2 no lado
    r, pts = .27, []
    for x0, y0, a0, a1, k in ((.50, .24, 0, 125, 3), (0, .24, 55, 125, 2), (-.50, .24, 55, 180, 3),
                              (-.50, -.24, 180, 305, 3), (0, -.24, 235, 305, 2), (.50, -.24, 235, 360, 3)):
        for i in range(k + 1):
            a = math.radians(a0 + (a1 - a0) * i / k)
            pts.append((x0 + r * math.cos(a), y0 + r * math.sin(a)))
    pts = [q for q in pts if not any(q is not o and (q[0] - o[0]) ** 2 + (q[1] - o[1]) ** 2 < .02 and pts.index(q) > pts.index(o) for o in pts)]

    def an(k, z):
        return [Vector((x * k, y * k, z)) for x, y in pts]
    corpo = loft([an(.96, 0), an(1, .93), an(.99, 1.18), an(.91, 1.26)], ["nuvem", "nuvem", "papel", "papel", "papel"], ang=40)
    p = [corpo]
    for x in (-.49, 0, .49):
        for y in (-.23, .23):
            aba = colar(almofada(disco(.185, 7), .05, "nuvem", .012, .03), corpo, (x, y, 1.2), (0, 0, 1), (0, 1, 0))
            p += [aba, colar(almofada(disco(.10, 5), .02, "papelao2", .02, .03), aba, (x, y, 1.2), (0, 0, 1), (0, 1, 0))]
    nuvem = [(-.42, -.18), (0, -.24), (.42, -.18), (.56, .00), (.42, .15), (.22, .16), (.08, .30), (-.12, .29), (-.24, .16), (-.45, .14), (-.56, -.02)]
    rotulo = colar(almofada(nuvem, .10, "branco", .07, .10, (0, 0), 60), corpo, (0, 0, .55))
    p.append(rotulo)
    for s in (-1, 1):
        p.append(colar(placa(arco(.10, .055, 200, 340, 3), .025, "noite", .04), rotulo, (s * .20, 0, .62)))
        p.append(colar(almofada(disco(.065, 5, .045), .02, "rosa", .012), rotulo, (s * .33, 0, .49)))
    p.append(colar(almofada(disco(.055, 6, .065), .03, "noite", .015), rotulo, (0, 0, .47)))
    return p


def banana():
    p, n = [], 6

    def uma(giro, y, esp=1.):
        # meia-lua no plano da frente, presa pelo cabo no alto à esquerda de quem olha
        cam = []
        for a in (196, 226, 262, 298, 326):
            g = math.radians(a)
            cam.append((-.62 * math.cos(g), 0, .72 + .56 * math.sin(g)))
        t = tubo(cam, [.10 * esp, .185 * esp, .225 * esp, .175 * esp, .06 * esp], n, "banana", (None, .07), ang=35, cima=(0, 1, 0))
        t.f = [(i, "banana2" if k >= len(t.f) - n else c) for k, (i, c) in enumerate(t.f)]
        return t.girar("Y", giro, (.60, 0, .56)).mover(0, y)
    frente = uma(0, .20, 1.12)
    p += [uma(16, -.02), uma(34, -.22, .92), frente]
    p.append(tubo([(.55, .16, .66), (.62, .04, .84), (.60, -.02, 1.08)], [.17, .12, .10], 6, "banana2", cima=(0, 1, 0)))
    p += olhos(frente, (0, 0, .30), .12, .125, (.05, -.10), .5, "noite", n=8)
    p += [sobrancelha(frente, .14, .43, .27, -24, .075), sobrancelha(frente, -.14, .43, .27, 24, .075)]
    p.append(colar(placa(arco(.11, .055, 25, 155, 4), .05, "noite", .04), frente, (0, 0, .02)))
    return p


def leite():
    w, d = .94, .84
    corpo = loft([quadro(w - .1, d - .1, .04, 0), quadro(w, d, .05, .05), quadro(w, d, .05, 1.0),
                  quadro(w - .02, .13, .04, 1.36), quadro(w - .02, .11, .04, 1.55)],
                 ["leite2", "leite2", "leite", "leite2", "leite2", "leite2"], ang=30)
    p = [corpo]
    mancha = colar(almofada([(-.20, -.18), (.06, -.24), (.20, -.10), (.24, .12), (.08, .24), (-.16, .20), (-.25, .02)], .015, "noite", .012), corpo, (-.22, 0, .78))
    p.append(mancha)
    for lado, y, z, k in ((1, .02, .62, 1.1), (-1, -.08, .40, 1.2)):
        c = [(u * k, v * k) for u, v in ((-.20, -.12), (-.02, -.20), (.18, -.10), (.22, .10), (.02, .20), (-.17, .14))]
        p.append(colar(almofada(c, .015, "noite", .012), corpo, (0, y, z), (lado, 0, 0)))
    focinho = esfera(.34, .20, .21, 10, 4, "rosa").mover(0, .42, .34)
    p.append(focinho)
    for s in (-1, 1):
        p.append(colar(almofada(disco(.045, 5, .06), .02, "vinho", .012), focinho, (s * .13, 0, .38)))
    p += olhos(corpo, (0, 0, .76), .125, .21, (0, -.12), .58, "noite", n=8)
    for s in (-1, 1):
        orelha = esfera(.21, .07, .11, 6, 3, lambda i, j: "leite" if s > 0 else "noite", 60).girar("Y", s * 24).mover(s * .56, .06, 1.08)
        p.append(orelha)
        p.append(tubo([(s * .26, 0, 1.36), (s * .36, 0, 1.60), (s * .30, 0, 1.74)], [.085, .06, .02], 5, "creme"))
    p.append(colar(almofada(disco(.07, 4, .09), .02, "amarelo", .012), p[-4], (.62, 0, 1.05)))
    return p


def refri():
    n = 10
    corpo = torno([(.28, 0), (.42, .06), (.43, .16), (.36, .25), (.46, .36), (.46, .72), (.455, .96), (.36, 1.14), (.17, 1.27), (.16, 1.33),
                   (.225, 1.34), (.225, 1.46), (.17, 1.51)], n,
                  ["refri", "refri", "refri", "refri", "refri", "refri2", "refri", "refri", "refri", "refri", "refri2", "refri2", "refri2", "refri2"], ang=45)
    p = [corpo]
    raio = [(-.04, .23), (-.20, -.04), (-.04, -.03), (-.10, -.27), (.20, .06), (.04, .05), (.13, .23)]
    p.append(colar(placa(raio, .07, "amarelo", .05, "noite"), corpo, (0, 0, .53)))
    p += olhos(corpo, (0, 0, .92), .135, .17, lambda l: (l * .3, .1), .36, "noite", n=8)
    return p


def pao():
    n = 10
    sec = [(-.72, .24, .21), (-.58, .36, .33), (-.25, .45, .42), (.25, .45, .42), (.58, .36, .33), (.72, .24, .21)]
    corpo = loft([anel(n, h, d, x, 2.3) for x, d, h in sec], "pao", ang=70).girar("Y", 90)
    corpo.cada(lambda q: (q.x, q.y, max(q.z, -.30) + .30))
    p = [corpo]
    for x in (-.42, 0, .42):
        c = [(-.38, -.02), (-.14, -.11), (.18, -.10), (.38, .02), (.14, .11), (-.18, .10)]
        p.append(colar(almofada(c, .06, "miolo", .02, .08), corpo, (x, .10, .7), (0, .25, 1), (0, 1, 0), giro=62))
    for s in (-1, 1):
        p.append(colar(placa(arco(.095, .06, 20, 160, 4), .03, "noite", .04), corpo, (s * .24, 0, .36)))
        p.append(colar(almofada(disco(.08, 7, .055), .03, "rosa", .015), corpo, (s * .42, 0, .27)))
    p.append(colar(almofada(disco(.13, 7, .14, a0=180, a1=360), .03, "vinho", .02, centro=(0, -.05)), corpo, (0, 0, .31)))
    p.append(colar(almofada(disco(.07, 5, .05), .035, "polpa", .02), p[-1], (0, 0, .22)))
    return p


def cafe():
    n = 10
    corpo = loft([anel(n, .43, z=0), anel(n, .48, z=.05), anel(n, .455, z=.11), zigue(anel(n, .455, z=.30), n, .05),
                  anel(n, .455, z=1.02), anel(n, .51, z=1.05), anel(n, .51, z=1.20), anel(n, .43, z=1.26)],
                 ["aco", "aco", "aco", "cafe2", "cafe", "cafe2", "cafe2", "cafe2", "cafe2"], ang=40)
    p = [corpo]
    p += olhos(corpo, (0, 0, .73), .225, .225, lambda l: (0, .05), .30, alto=.09, n=10)
    for s, b in ((-1, p[1]), (1, p[3])):
        for g in (150, 205) if s < 0 else (30, -25):
            a = math.radians(g)
            u, w = math.cos(a), math.sin(a)
            c = [(u * .205 - w * .028, w * .205 + u * .028), (u * .205 + w * .028, w * .205 - u * .028), (u * .09, w * .09)]
            p.append(colar(almofada(c, .015, "crista", .014, .03), b, (s * .225, 0, .73)))
        p.append(colar(placa(arco(.26, .05, 235, 305, 3), .03, "sabao", .04), corpo, (s * .225, 0, .71)))
    boca = [(-.13, .0), (-.065, .05), (0, .0), (.065, .05), (.13, .0), (.13, -.05), (.065, .0), (0, -.05), (-.065, .0), (-.13, -.05)]
    p.append(colar(placa(boca, .03, "creme", .04), corpo, (0, 0, .36)))
    return p


def sabao():
    def an(k, zs, c=.05):
        # caixa com a frente e o verso em 4 trechos, para a onda de espuma
        w, d = .49 * k, .29 * k
        xs = [w, w - c, w * .45, 0, -w * .45, -(w - c), -w]
        pts = [(x, d - (c if i in (0, 6) else 0)) for i, x in enumerate(xs)] + [(x, -d + (c if i in (0, 6) else 0)) for i, x in enumerate(xs[::-1])]
        zs = zs if isinstance(zs, list) else [zs] * 7
        return [Vector((x, y, (zs + zs[::-1])[i])) for i, (x, y) in enumerate(pts)]
    corpo = loft([an(1, 0), an(1, [.34, .34, .50, .36, .54, .40, .40]), an(1, 1.16), an(.90, 1.23)],
                 ["sabao2", "sabao2", "sabao", "sabao", "sabao2"], ang=35)
    p = [corpo]
    p += olhos(corpo, (0, 0, .93), .145, .17, lambda l: (.15 * l, .30), .40, n=10)
    p.append(colar(almofada(disco(.085, 8, .115), .02, "noite", .015), corpo, (0, 0, .64)))
    p.append(colar(almofada(disco(.05, 5, .035), .02, "polpa", .012), p[-1], (0, 0, .575)))
    for q in p:
        q.girar("Y", 9).mover(-.05, 0, .10)
    p.append(torno([(.36, 0), (.60, .04), (.52, .14), (0, .20)], 10, "bolha", achata=.62, ang=60).mover(-.04))
    for x, y, z, r in ((.30, .04, 1.32, .16), (.10, .06, 1.42, .10), (.36, .0, 1.52, .07), (-.47, .20, .15, .14)):
        p.append(esfera(r, r, r, 6, 4, "bolha").mover(x, y, z))
    return p


def carne():
    bandeja = loft([quadro(1.20, .56, .10, 0), quadro(1.32, .68, .12, .05), quadro(1.50, .84, .16, .28), quadro(1.38, .72, .12, .28), quadro(1.18, .54, .10, .10)],
                   "isopor", ang=35)
    c = [(-.30, -.60), (.26, -.60), (.52, -.40), (.60, -.08), (.64, .28), (.48, .56), (.16, .58), (0, .50), (-.18, .60), (-.50, .54), (-.66, .24), (-.58, -.12), (-.52, -.42)]

    def an(k, y):
        return [Vector((-u * k, y, v * k)) for u, v in c]
    bife = loft([an(.90, -.20), an(1, -.13), an(1, .13), an(.90, .20)], ["carne", "gordura", "gordura", "gordura", "carne"], ang=35)
    bife.girar("X", 8).mover(0, -.02, .80)
    p = [bandeja, bife]
    osso = [(-.24, .52), (-.05, .44), (.05, .44), (.24, .52), (.30, .40), (.07, .27), (.05, .02), (-.05, .02), (-.07, .27), (-.30, .40)]
    p.append(colar(placa(osso, .03, "branco", .05), bife, (0, 0, .80)))
    p += olhos(bife, (0, 0, .88), .12, .235, (.2, -.1), .46, n=8)
    for s in (-1, 1):
        p.append(sobrancelha(bife, s * .24, 1.02, .34, -s * 20, .09, alto=.07))
        c = [(-.13, 0), (0, -.025), (.13, .01), (0, .03)]
        p.append(colar(almofada(c, .015, "gordura", .012), bife, (s * .42, 0, .64), giro=s * 50))
    p.append(colar(almofada(disco(.21, 7, .11, a0=0, a1=180), .03, "noite", .02, centro=(0, .04)), bife, (0, 0, .57)))
    for s in (-1, 1):
        p.append(colar(almofada([(-.05, 0), (.05, 0), (0, .12)], .05, "branco", .035), bife, (s * .12, 0, .56)))
    return p


def sorvete():
    n = 12
    aneis = [anel(n, r, z=z) for r, z in ((.38, 0), (.42, .05), (.53, .62), (.60, .63), (.60, .74), (.52, .78), (.36, 1.08), (.27, 1.34), (.27, 1.42), (.18, 1.40))]
    # a lava escorre em dentes compridos pela encosta
    aneis[6] = [Vector((q.x * k, q.y * k, z)) for q, (k, z) in zip(aneis[6], [(.90, 1.18), (1.22, .93)] * 6)]
    corpo = loft(aneis, ["sorvete", "sorvete", "sorvete", "creme", "creme", "calda", "calda", "lava", "lava", "lava", "brasa"], (None, (0, 0, 1.32)), 45)
    p = [corpo]
    p += olhos(corpo, (0, 0, .42), .12, .165, (.1, -.05), .5, "noite", n=8)
    for s in (-1, 1):
        p.append(sobrancelha(corpo, s * .17, .555, .27, -s * 22, .075))
    p.append(colar(almofada(disco(.13, 7, .09, a0=0, a1=180), .025, "vinho", .015, centro=(0, .03)), corpo, (0, 0, .16)))
    p.append(placa([(-.09, -.32), (.09, -.32), (.09, .32), (-.09, .32)], .035, "biscoito", .035).girar("X", 80).girar("Y", 26).mover(.30, -.16, 1.18))
    p.append(esfera(.07, .07, .10, 5, 3, "lava").mover(-.05, .04, 1.45))
    return p


def caixa():
    L = 2.4
    corpo = bloco(L - .04, L - .04, L - .04, .08, "papelao").mover(0, 0, -L / 2 + .02)
    p = [corpo]
    # abas: fresta escura e fita de fora a fora
    for s in (-1, 1):
        n = (0, 0, s)
        p.append(colar(placa([(-1.10, -.035), (1.10, -.035), (1.10, .035), (-1.10, .035)], .008, "papelao2"), corpo, (0, 0, 0), n, (0, 1, 0)))
        p.append(colar(placa([(-1.10, -.20), (1.10, -.20), (1.10, .20), (-1.10, .20)], .018, "fita"), corpo, (0, 0, 0), n, (0, 1, 0)))
    for x in (-1, 1):
        nx = (x, 0, 0)
        p.append(colar(placa([(-.20, .52), (.20, .52), (.20, 1.10), (.10, 1.02), (0, 1.10), (-.10, 1.02), (-.20, 1.10)][::-1][::-1], .018, "fita"), corpo, (0, 0, 0), nx))
    for s in (-1, 1):
        n = (0, s, 0)
        p.append(colar(placa([(-.80, -.62), (.80, -.62), (.80, .42), (-.80, .42)], .012, "creme"), corpo, (0, 0, -.10), n, giro=s * 2))
        p.append(colar(placa([(-.70, -.52), (.70, -.52), (.70, .32), (-.70, .32)], .020, "tinta"), corpo, (0, 0, -.10), n, giro=s * 2))
    return p


LISTA = {
    "produto_arroz": arroz, "produto_feijao": feijao, "produto_biscoito": biscoito, "produto_papel": papel,
    "produto_banana": banana, "produto_leite": leite, "produto_refri": refri, "produto_pao": pao,
    "produto_cafe": cafe, "produto_sabao": sabao, "produto_carne": carne, "produto_sorvete": sorvete,
}
