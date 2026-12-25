-- Fonte única das coordenadas do mercado. O construtor do mapa, a navegação dos
-- clientes e os testes leem daqui. Piso em Y=0. Frente da loja = +Z.
local V = Vector3.new
local L = {}
L.interior = { x0 = -44, x1 = 44, z0 = -36, z1 = 44, altura = 18 }
L.deposito = { x0 = -30, x1 = 30, z0 = -66, z1 = -36, altura = 16 }
L.estacionamento = { x0 = -70, x1 = 70, z0 = 44, z1 = 104 }
L.portas = {
	entrada = { pos = V(26, 0, 44), largura = 10 },
	saida = { pos = V(-13, 0, 44), largura = 10 },
	deposito = { pos = V(0, 0, -36), largura = 12 },
	doca = { pos = V(0, 0, -66), largura = 14 },
}
-- centro, tamanho da base (x,z), direção para onde a prateleira "olha" (onde o cliente fica)
-- `abordagem` = ponto central em que alguém para em frente; `ao` = eixo ao longo do qual espalhar gente
L.prateleiras = {
	arroz = { tipo = "gondola", pos = V(-21, 0, -4), tam = V(2, 7, 24), face = V(-1, 0, 0), abordagem = V(-25, 0, -4), ao = V(0, 0, 1) },
	feijao = { tipo = "gondola", pos = V(-19, 0, -4), tam = V(2, 7, 24), face = V(1, 0, 0), abordagem = V(-15, 0, -4), ao = V(0, 0, 1) },
	biscoito = { tipo = "gondola", pos = V(-1, 0, -4), tam = V(2, 7, 24), face = V(-1, 0, 0), abordagem = V(-5, 0, -4), ao = V(0, 0, 1) },
	papel = { tipo = "gondola", pos = V(1, 0, -4), tam = V(2, 7, 24), face = V(1, 0, 0), abordagem = V(5, 0, -4), ao = V(0, 0, 1) },
	cafe = { tipo = "gondola", pos = V(19, 0, -4), tam = V(2, 7, 24), face = V(-1, 0, 0), abordagem = V(15, 0, -4), ao = V(0, 0, 1) },
	sabao = { tipo = "gondola", pos = V(21, 0, -4), tam = V(2, 7, 24), face = V(1, 0, 0), abordagem = V(25, 0, -4), ao = V(0, 0, 1) },
	leite = { tipo = "geladeira", pos = V(-42, 0, 10), tam = V(4, 9, 13), face = V(1, 0, 0), abordagem = V(-37, 0, 10), ao = V(0, 0, 1) },
	refri = { tipo = "geladeira", pos = V(-42, 0, -4), tam = V(4, 9, 13), face = V(1, 0, 0), abordagem = V(-37, 0, -4), ao = V(0, 0, 1) },
	sorvete = { tipo = "freezer", pos = V(-41, 0, -18), tam = V(6, 4, 13), face = V(1, 0, 0), abordagem = V(-35, 0, -18), ao = V(0, 0, 1) },
	banana = { tipo = "banca", pos = V(40, 0, -4), tam = V(7, 4, 16), face = V(-1, 0, 0), abordagem = V(33.5, 0, -4), ao = V(0, 0, 1) },
	pao = { tipo = "padaria", pos = V(-24, 0, -29), tam = V(14, 5, 3), face = V(0, 0, 1), abordagem = V(-24, 0, -24.5), ao = V(1, 0, 0) },
	carne = { tipo = "acougue", pos = V(24, 0, -29), tam = V(16, 5, 3), face = V(0, 0, 1), abordagem = V(24, 0, -24.5), ao = V(1, 0, 0) },
}
-- Forno fica atrás do balcão da padaria, encostado na parede do fundo; acesso pela lateral direita (x≈-14).
L.forno = { pos = V(-24, 0, -34), tam = V(7, 7, 3), abordagem = V(-24, 0, -31.5) }
L.caixas = {
	{ id = 1, faixaX = -26, balcao = V(-29.5, 0, 28), operador = V(-33, 0, 28), auto = false },
	{ id = 2, faixaX = -13, balcao = V(-16.5, 0, 28), operador = V(-20, 0, 28), auto = false },
	{ id = 3, faixaX = 0, balcao = V(-3.5, 0, 28), operador = V(-7, 0, 28), auto = true }, -- autoatendimento ranzinza
}
L.balcaoTam = V(3, 3.4, 11)
L.filaZ = { 28, 24, 20.5, 17, 13.5, 10 } -- posição 1 = sendo atendido
L.pedidos = { pos = V(42, 0, 20), tam = V(3, 4, 12), abordagem = V(38, 0, 20) }
L.telefone = V(41.5, 4, 24)
L.disjuntor = V(43, 5, 38) -- na parede direita, dentro da sala do gerente
L.gerencia = { x0 = 34, x1 = 44, z0 = 32, z1 = 44 } -- sala aberta para -X
L.armarios = V(-41.5, 0, 38) -- quiosque de uniformes (abre a loja)
L.esfregoes = V(-42, 0, 22)
L.baiaCarrinhos = { V(4, 0, 40), V(8, 0, 40), V(12, 0, 40), V(16, 0, 40) }
L.piramides = { V(12, 0, 17), V(27, 0, 16) }
L.galinheiro = V(22, 0, -39.5)
L.quadroRecordes = V(9, 9, 43.4)
L.paletes = {}
for i, id in { "arroz", "feijao", "biscoito", "papel", "banana", "leite" } do
	L.paletes[id] = V(-27, 0, -38.5 - (i - 1) * 4.8)
end
for i, id in { "refri", "massa", "cafe", "sabao", "carne", "sorvete" } do
	L.paletes[id] = V(27, 0, -39 - i * 4.6 + 0.6)
end
L.zonaEntrega = { centro = V(0, 0, -60), tam = V(16, 0, 9) }
L.caminhao = { parado = V(0, 0, -81), longe = V(0, 0, -190) } -- traseira aberta para +Z em z≈-69
L.spawnJogadores = { V(20, 0, 62), V(24, 0, 62), V(28, 0, 62), V(32, 0, 62), V(20, 0, 67), V(24, 0, 67), V(28, 0, 67), V(32, 0, 67) }
L.spawnClientes = { V(-62, 0, 58), V(62, 0, 58), V(26, 0, 92) }
-- Grafo de navegação: nós e arestas (bidirecionais). Todas as arestas têm folga ≥2 studs dos obstáculos.
L.nos = {
	ruaO = V(-62, 0, 58), ruaL = V(62, 0, 58), ruaS = V(26, 0, 92),
	foraEnt = V(26, 0, 58), ent = V(26, 0, 44), dentro = V(26, 0, 36),
	foraSai = V(-13, 0, 58), sai = V(-13, 0, 44), sai1 = V(-26, 0, 38), sai2 = V(-13, 0, 38), sai3 = V(0, 0, 36),
	f1 = V(-31, 0, 11.5), f2 = V(-10, 0, 11.5), f3 = V(7, 0, 12), f3b = V(18, 0, 11), f4 = V(33, 0, 11), f4b = V(33, 0, 24), hall = V(20, 0, 25),
	c1 = V(-31, 0, -4), c2 = V(-10, 0, -4), c3 = V(10, 0, -4), c4 = V(30, 0, -4),
	t1 = V(-31, 0, -21), t2 = V(-10, 0, -21), t3 = V(10, 0, -21), t4 = V(30, 0, -21), t0 = V(0, 0, -22),
	dep = V(0, 0, -36), depC = V(0, 0, -48),
}
L.arestas = {
	{ "ruaO", "foraSai" }, { "foraSai", "foraEnt" }, { "ruaL", "foraEnt" }, { "ruaS", "foraEnt" },
	{ "foraEnt", "ent" }, { "ent", "dentro" }, { "dentro", "hall" }, { "hall", "f4b" }, { "f4b", "f4" }, { "hall", "f3b" },
	{ "f3b", "f3" }, { "f1", "f2" }, { "f2", "f3" }, { "f3b", "f4" },
	{ "f1", "c1" }, { "f2", "c2" }, { "f3", "c3" }, { "f4", "c4" }, { "c1", "t1" }, { "c2", "t2" }, { "c3", "t3" }, { "c4", "t4" },
	{ "t1", "t2" }, { "t2", "t0" }, { "t0", "t3" }, { "t3", "t4" }, { "t0", "dep" }, { "dep", "depC" },
	{ "sai1", "sai2" }, { "sai2", "sai3" }, { "sai2", "sai" }, { "sai", "foraSai" },
}
function L.posFila(caixa: number, lugar: number): Vector3
	local c = L.caixas[caixa]
	local z = L.filaZ[math.min(lugar, #L.filaZ)]
	return V(c.faixaX, 0, z)
end
return L
