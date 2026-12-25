"""A galinha do jogo. Mesmas convenções de kit.py."""
from kit import bloco, esfera, olhos, torno, tubo


def galinha():
    corpo = torno([(0.0, .34), (.42, .38), (.66, .66), (.70, .98), (.56, 1.34), (.40, 1.62), (.36, 1.92), (.24, 2.12), (0.0, 2.18)], 12, "branco", ang=70)
    corpo.cada(lambda p: (p.x, p.y * 1.12 + (.16 if p.z > 1.5 else .0) - .10, p.z))
    p = [corpo]
    # rabo em leque
    for g, c in ((-24, "branco"), (0, "vermelho"), (24, "branco")):
        p.append(esfera(.13, .22, .48, 6, 4, c).mover(0, -.02, .42).girar("X", 34).girar("Y", g).mover(0, -.78, 1.02))
    # asas
    for s in (-1, 1):
        p.append(esfera(.14, .46, .34, 7, 5, "creme").girar("X", -14).mover(s * .72, -.10, 1.04))
    # crista, bico e barbela
    for y, z, r in ((.34, 2.14, .15), (.14, 2.28, .19), (-.08, 2.20, .16)):
        p.append(esfera(.09, r, r * 1.15, 6, 4, "vermelho").mover(0, y, z))
    p.append(tubo([(0, .42, 1.80), (0, .64, 1.76), (0, .84, 1.70)], [.17, .11, .02], 6, "laranja", cima=(0, 0, 1)))
    p.append(esfera(.09, .09, .17, 6, 4, "vermelho").mover(0, .56, 1.52))
    p += olhos(corpo, (0, 0, 1.92), .15, .165, (.1, 0), .5, "noite", n=8)
    for s in (-1, 1):
        p.append(tubo([(s * .26, 0, .44), (s * .26, .02, .10)], [.07, .07], 5, "laranja"))
        for g in (-26, 0, 26):
            p.append(bloco(.11, .36, .10, .03, "laranja").mover(0, .16, .05).girar("Z", g).mover(s * .26, 0, 0))
    return p


LISTA = {
    "galinha": (galinha, dict(limite=1800)),
}
