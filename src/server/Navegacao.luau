-- Caminhos dos clientes: grafo de visibilidade sobre Layout.nos, com todas as distâncias pré-calculadas.
-- Como todo par de nós que "se enxerga" vira aresta, o menor caminho já sai com os atalhos cortados.
local L = require(game:GetService("ReplicatedStorage").Shared.Layout)
local V = Vector3.new
local M = {}
local FOLGA = 1.5 -- meia largura de um cliente bem alimentado

-- ===== Obstáculos no chão: { x0, z0, x1, z1 } =====
local rets: { { number } } = {}
local function ret(x0: number, z0: number, x1: number, z1: number)
	table.insert(rets, { x0, z0, x1, z1 })
end
local function bloco(p: Vector3, tx: number, tz: number)
	ret(p.X - tx / 2, p.Z - tz / 2, p.X + tx / 2, p.Z + tz / 2)
end
for _, p in L.prateleiras do
	bloco(p.pos, p.tam.X, p.tam.Z)
end
for _, c in L.caixas do
	bloco(c.balcao, L.balcaoTam.X, L.balcaoTam.Z)
end
for _, p in L.piramides do
	bloco(p, 4, 4)
end
for _, p in L.paletes do
	bloco(p, 4, 4)
end
bloco(L.pedidos.pos, L.pedidos.tam.X, L.pedidos.tam.Z)
bloco(L.armarios, 5, 5)
bloco(L.esfregoes, 4, 4)
bloco(L.galinheiro, 6, 6)
ret(L.gerencia.x0, L.gerencia.z0, L.gerencia.x1, L.gerencia.z1)
local baia = L.baiaCarrinhos
ret(baia[1].X - 2, baia[1].Z - 2.5, baia[#baia].X + 2, baia[1].Z + 2.5)
-- A linha de caixas inteira conta como barreira: só atravessa quem já está numa faixa (veja `cruza`).
local c1, cn = L.caixas[1], L.caixas[#L.caixas]
local meiaFaixa = L.balcaoTam.Z / 2
ret(c1.operador.X - 2, c1.balcao.Z - meiaFaixa, cn.faixaX + 2, c1.balcao.Z + meiaFaixa)
-- Paredes, com os vãos das portas.
local i, P = L.interior, L.portas
local function parede(z: number, vaos: { any })
	local x = i.x0 - 0.5
	for _, v in vaos do
		ret(x, z - 0.5, v.pos.X - v.largura / 2, z + 0.5)
		x = v.pos.X + v.largura / 2
	end
	ret(x, z - 0.5, i.x1 + 0.5, z + 0.5)
end
parede(i.z1, { P.saida, P.entrada })
parede(i.z0, { P.deposito })
ret(i.x0 - 0.5, i.z0, i.x0 + 0.5, i.z1)
ret(i.x1 - 0.5, i.z0, i.x1 + 0.5, i.z1)
-- Na rua anda-se só na calçada (z≈58) e nas faixas das portas: carros e canteiros ficam nos blocos entre elas.
local e, calcada, borda = L.estacionamento, L.nos.foraEnt.Z, 3.5
local s, d = P.saida.pos.X, P.entrada.pos.X
for _, x in { { e.x0, s - borda }, { s + borda, d - borda }, { d + borda, e.x1 } } do
	ret(x[1], i.z1 + 1.5, x[2], calcada - borda)
end
ret(e.x0, calcada + borda, d - borda, e.z1)
ret(d + borda, calcada + borda, e.x1, e.z1)

local function dentro(r: { number }, f: number, p: Vector3): boolean
	return p.X > r[1] - f and p.X < r[3] + f and p.Z > r[2] - f and p.Z < r[4] + f
end
-- Trecho [t0, t1] do segmento que fica entre `lo` e `hi` num eixo.
local function eixo(t0: number, t1: number, o: number, v: number, lo: number, hi: number): (number, number)
	if math.abs(v) < 1e-6 then
		if o <= lo or o >= hi then
			return 1, 0
		end
		return t0, t1
	end
	local a, b = (lo - o) / v, (hi - o) / v
	return math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
end
local function cruza(r: { number }, a: Vector3, b: Vector3): boolean
	local f = FOLGA
	if dentro(r, f, a) or dentro(r, f, b) then
		-- Ponta colada no obstáculo: aperta a folga. Ponta dentro dele (faixa do caixa, tombo): deixa sair.
		if dentro(r, 0, a) or dentro(r, 0, b) then
			return false
		end
		f = 0
	end
	local t0, t1 = eixo(0, 1, a.X, b.X - a.X, r[1] - f, r[3] + f)
	t0, t1 = eixo(t0, t1, a.Z, b.Z - a.Z, r[2] - f, r[4] + f)
	return t0 < t1
end
-- Dá para andar em linha reta de `a` até `b`?
function M.livre(a: Vector3, b: Vector3): boolean
	for _, r in rets do
		if cruza(r, a, b) then
			return false
		end
	end
	return true
end

-- O ponto está dentro (ou colado) de algum móvel ou parede?
function M.ocupado(p: Vector3): boolean
	for _, r in rets do
		if dentro(r, 0.4, p) then
			return true
		end
	end
	return false
end

-- ===== Grafo =====
local pos: { Vector3 } = {}
local idx: { [string]: number } = {}
local function no(nome: string, p: Vector3)
	table.insert(pos, p)
	idx[nome] = #pos
end
for nome, p in L.nos do
	no(nome, p)
end
-- Contorno da linha de caixas, para quem vai embora sem pagar não atropelar as filas.
no("voltaDir1", V(cn.faixaX + 5, 0, 21))
no("voltaDir2", V(cn.faixaX + 4.4, 0, 35.3))
no("voltaEsq1", V(-37.2, 0, 20))
no("voltaEsq2", V(-37.2, 0, 35.8))
local N = #pos
local dist: { { number } } = {}
local prox: { { number } } = {}
for a = 1, N do
	dist[a], prox[a] = table.create(N, math.huge), table.create(N, 0)
	dist[a][a] = 0
end
local function ligar(a: number, b: number)
	local k = (pos[a] - pos[b]).Magnitude
	dist[a][b], dist[b][a], prox[a][b], prox[b][a] = k, k, b, a
end
for a = 1, N do
	for b = a + 1, N do
		if M.livre(pos[a], pos[b]) then
			ligar(a, b)
		end
	end
end
for _, ar in L.arestas do
	ligar(idx[ar[1]], idx[ar[2]])
end
for k = 1, N do
	for a = 1, N do
		for b = 1, N do
			local t = dist[a][k] + dist[k][b]
			if t < dist[a][b] then
				dist[a][b], prox[a][b] = t, prox[a][k]
			end
		end
	end
end

-- Pontos do caminho de `de` até `para` (sem o ponto de partida). `lado` desloca as curvas, para
-- cada cliente ter a própria trilha em vez de todos pisarem na mesma linha.
function M.rota(de: Vector3, para: Vector3, lado: number?): { Vector3 }
	if M.livre(de, para) then
		return { para }
	end
	local fim = {}
	for b, p in pos do
		if M.livre(p, para) then
			fim[b] = (p - para).Magnitude
		end
	end
	local melhor, na, nb = math.huge, 0, 0
	for a, p in pos do
		if M.livre(de, p) then
			local da = (p - de).Magnitude
			for b, db in fim do
				local t = da + dist[a][b] + db
				if t < melhor then
					melhor, na, nb = t, a, b
				end
			end
		end
	end
	if na == 0 then
		return { para } -- cercado: melhor atravessar uma gôndola do que travar a loja
	end
	local pts = { pos[na] }
	while na ~= nb do
		na = prox[na][nb]
		table.insert(pts, pos[na])
	end
	table.insert(pts, para)
	if lado then
		local ant = de
		for k = 1, #pts - 1 do
			local r = pts[k + 1] - ant
			if r.Magnitude > 0.1 then
				local q = pts[k] + V(-r.Z, 0, r.X).Unit * lado
				if M.livre(ant, q) and M.livre(q, pts[k + 1]) then
					pts[k] = q
				end
			end
			ant = pts[k]
		end
	end
	return pts
end
return M
