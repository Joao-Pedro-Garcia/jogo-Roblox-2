--!nocheck
-- Bots que jogam de verdade: só mandam remotes e movem o próprio personagem, andando por uma grade feita das
-- peças com colisão do mapa. Escolhem o que fazer com as mesmas regras do cliente (Shared/Regras).
local roblox = require("@lune/roblox")
local Dom = require("./dom")
local Fisica = require("./fisica")
local VM = require("./vm")
local V3 = roblox.Vector3
local Bot = {}
Bot.__index = Bot

---------------------------------------------------------------- grade de navegação
local RAIO = 1 -- meia largura do personagem
local X0, X1, Z0, Z1 = -72, 72, -80, 106
local LARG = X1 - X0 + 1
local function celula(x, z): number
	return (math.clamp(math.floor(z + 0.5), Z0, Z1) - Z0) * LARG + math.clamp(math.floor(x + 0.5), X0, X1) - X0
end
local function centro(c): (number, number)
	return c % LARG + X0, c // LARG + Z0
end
local VIZINHOS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local Grade = {}
Grade.__index = Grade
Bot.Grade = Grade
-- Bloqueia as células onde um personagem em pé tocaria peça ancorada com colisão (degrau de até 0,7 passa).
function Grade.nova(dom)
	local g = setmetatable({ livre = table.create(LARG * (Z1 - Z0 + 1), true), campos = {} }, Grade)
	Dom.cadaDescendente(dom.ws, function(no)
		if not no.c.eh.BasePart or no.v.CanCollide == false or not no.v.Anchored or no.personagem then
			return
		end
		local q = Fisica.geo(no)
		if q[2] + q[17] < 0.7 or q[2] - q[17] > 5 then
			return
		end
		for z = math.floor(q[3] - q[18] - RAIO), math.ceil(q[3] + q[18] + RAIO) do
			for x = math.floor(q[1] - q[16] - RAIO), math.ceil(q[1] + q[16] + RAIO) do
				if x >= X0 and x <= X1 and z >= Z0 and z <= Z1 then
					-- distância horizontal do centro da célula à caixa orientada
					local dx, dz = x - q[1], z - q[3]
					local lx = dx * q[4] + dz * q[10]
					local lz = dx * q[6] + dz * q[12]
					local ex, ez = math.max(0, math.abs(lx) - q[13]), math.max(0, math.abs(lz) - q[15])
					local inclinada = math.abs(q[8]) < 0.99 -- tombada: usa o retângulo envolvente
					if inclinada then
						ex, ez = math.max(0, math.abs(dx) - q[16]), math.max(0, math.abs(dz) - q[18])
					end
					if ex * ex + ez * ez < RAIO * RAIO - 1e-6 then
						g.livre[celula(x, z) + 1] = false
					end
				end
			end
		end
	end)
	return g
end
-- Distância (em passos) de cada célula até o alvo; `perto(x, z)` diz quais células do retângulo já servem de
-- destino. Alvo móvel (sem chave) para assim que alcança `de`, a célula de quem anda.
function Grade:campo(chave, x0, z0, x1, z1, perto, de: number?)
	local c = chave and self.campos[chave]
	if c then
		return c
	end
	c = {}
	local fila, ini = {}, 1
	for z = math.max(Z0, math.floor(z0)), math.min(Z1, math.ceil(z1)) do
		for x = math.max(X0, math.floor(x0)), math.min(X1, math.ceil(x1)) do
			local i = celula(x, z)
			if self.livre[i + 1] and perto(x, z) then
				c[i] = 0
				table.insert(fila, i)
			end
		end
	end
	while ini <= #fila and not (de and c[de]) do
		local a = fila[ini]
		ini += 1
		local x, z = centro(a)
		for k, v in VIZINHOS do
			local nx, nz = x + v[1], z + v[2]
			if nx >= X0 and nx <= X1 and nz >= Z0 and nz <= Z1 then
				local b = celula(nx, nz)
				if c[b] == nil and self.livre[b + 1] and (k <= 4 or (self.livre[celula(nx, z) + 1] and self.livre[celula(x, nz) + 1])) then
					c[b] = c[a] + 1
					table.insert(fila, b)
				end
			end
		end
	end
	if chave then
		self.campos[chave] = c
	end
	return c
end
function Grade:reta(ax, az, bx, bz): boolean
	local n = math.ceil(math.max(math.abs(bx - ax), math.abs(bz - az)) * 1.5)
	for i = 0, n do
		local t = i / math.max(1, n)
		if not self.livre[celula(ax + (bx - ax) * t, az + (bz - az) * t) + 1] then
			return false
		end
	end
	return true
end
-- Caminho suavizado de (x, z) descendo o campo; nil se o destino é inalcançável.
function Grade:caminho(campo, x, z)
	local c = celula(x, z)
	if campo[c] == nil then -- empurrado para dentro de algo: sai pela célula boa mais próxima
		local melhor, d = nil, 5
		for dz = -4, 4 do
			for dx = -4, 4 do
				local v = celula(x + dx, z + dz)
				local q = math.sqrt(dx * dx + dz * dz)
				if campo[v] and q < d then
					melhor, d = v, q
				end
			end
		end
		if not melhor then
			return nil
		end
		c = melhor
	end
	local pontos = {}
	while true do
		local px, pz = centro(c)
		table.insert(pontos, { px, pz })
		if campo[c] == 0 then
			break
		end
		local prox, m = c, campo[c]
		for k, v in VIZINHOS do
			local nx, nz = px + v[1], pz + v[2]
			if nx >= X0 and nx <= X1 and nz >= Z0 and nz <= Z1 and (k <= 4 or (self.livre[celula(nx, pz) + 1] and self.livre[celula(px, nz) + 1])) then
				local b = celula(nx, nz)
				if campo[b] and campo[b] < m then
					prox, m = b, campo[b]
				end
			end
		end
		c = prox
	end
	local r, i = {}, 1
	while i < #pontos do
		local j = math.min(#pontos, i + 40)
		while j > i + 1 and not self:reta(pontos[i][1], pontos[i][2], pontos[j][1], pontos[j][2]) do
			j -= 1
		end
		table.insert(r, V3.new(pontos[j][1], 3, pontos[j][2]))
		i = j
	end
	if #r == 0 then
		r[1] = V3.new(pontos[1][1], 3, pontos[1][2])
	end
	return r
end

---------------------------------------------------------------- bot
-- Quanto vale cada ação antes de descontar a distância. Ação desconhecida vale 35: tudo novo é experimentado.
local VALOR = {
	["Prateleira.segurar"] = 120, ["Prateleira.arrumar"] = 60, ["Prateleira.pancada"] = 70, ["Prateleira.repor"] = 150, ["Prateleira.devolver"] = 40, ["Prateleira.pegarItem"] = 0,
	["Palete.guardar"] = 45, ["Palete.pegarCaixa"] = 0, ["Caixa.pegar"] = 55, ["ItemSolto.recolher"] = 34, ["Poca.esfregar"] = 120, ["Esfregoes.pegar"] = 0, ["Esfregoes.guardar"] = 8,
	["Forno.assar"] = 150, ["Forno.tirar"] = 75, ["Forno.apagar"] = 60, ["Registradora.operar"] = 0, ["Registradora.destravar"] = 60, ["Pedidos.entregar"] = 160, ["Telefone.atender"] = 85,
	["Cliente.agarrar"] = 110, ["Cliente.entregar"] = 160, ["Cliente.ajudar"] = 60, ["Galinha.pegar"] = 60, ["Galinheiro.guardar"] = 150, ["Carrinho.domar"] = 70, ["Carrinho.empurrar"] = -1e9,
	["Carrinho.carregar"] = -1e9, ["Carrinho.descarregar"] = -1e9, ["Disjuntor.ligar"] = 130, ["Armario.abrir"] = -1e9,
}
-- opc: { papel?: "caixa"|"repositor"|"apoio", semente?, reacao? (s), arremessa? (chance), acerto? (chance no caixa) }
function Bot.novo(mundo, jogador, opc)
	opc = opc or {}
	local vm = mundo.servidor.vm
	local RS = vm.env.game:GetService("ReplicatedStorage")
	local self = setmetatable({
		m = mundo, j = jogador, px = jogador.px, papel = opc.papel, reacao = opc.reacao or 0.35, arremessa = opc.arremessa or 0.25, acerto = opc.acerto or 0.92,
		rng = VM.gerador((opc.semente or 1) * 7919 + jogador.id), feitas = {}, inalcancaveis = {}, evitar = {}, parado = false, andou = 0,
		dono = { nome = "bot " .. jogador.nome, mundo = mundo },
	}, Bot)
	for _, n in { "Regras", "Config", "Layout", "Produtos", "Carga" } do
		self[n] = vm:requerer(RS.Shared:FindFirstChild(n))
	end
	self.CS = vm.env.game:GetService("CollectionService")
	mundo.grade = mundo.grade or Grade.nova(mundo.servidor)
	mundo.reservas = mundo.reservas or {} -- alvo -> bot: dois não correm para a mesma coisa
	mundo.relogio:spawn(self.dono, function()
		self:viver()
	end)
	return self
end
function Bot:esperar(seg: number)
	self.m.relogio:wait(self.dono, seg)
end
function Bot:estado(k: string)
	return self.m:S().Estado.get(k)
end
function Bot:emTurno(): boolean
	return self:estado("Fase") == "Turno" and not self.j.saiu
end
function Bot:mao()
	return self.Carga.ler(self.px:GetAttribute("Carga"))
end
function Bot:posDe(alvo)
	return self.m:S().Interacao.posicao(alvo)
end
function Bot:distancia(alvo): number
	return self.m:S().Interacao.distancia(self.px, alvo)
end
function Bot:interagir(alvo, acao: string)
	self.feitas[acao] = (self.feitas[acao] or 0) + 1
	self.j:enviar("Interagir", alvo, acao)
end
-- Anda pela grade até ficar a `alcance` studs. Devolve false se o alvo sumiu, o turno acabou ou demorou demais.
function Bot:ate(alvo, alcance: number?, limite: number?): boolean
	alcance = alcance or 6
	local r, j = self.m.relogio, self.j
	local no = Dom.noDe(alvo)
	local movel = alvo:GetAttribute("Tipo") == "Cliente" or alvo:GetAttribute("Tipo") == "Galinha" or alvo:GetAttribute("Tipo") == "Carrinho" or not (no.c.eh.Model and Dom.ehDescendente(no, Dom.filhoPorNome(self.m.servidor.ws, "Mercado")))
	local fim = r.agora + (limite or 14)
	while r.agora < fim do
		if no.morto or not j.raiz or not self:emTurno() then
			return false
		elseif self:distancia(alvo) <= alcance then
			return true
		end
		local p = j:pos()
		local campo
		if movel then
			local q = self:posDe(alvo)
			if not q then
				return false
			end
			local r1 = alcance * 0.7
			campo = self.m.grade:campo(nil, q.X - r1, q.Z - r1, q.X + r1, q.Z + r1, function(x, z)
				return (x - q.X) ^ 2 + (z - q.Z) ^ 2 < r1 * r1
			end, celula(p.X, p.Z))
		else
			local cf, tam = alvo:GetBoundingBox()
			local mx, mz = tam.X / 2, tam.Z / 2
			local r1 = math.max(tam.X, tam.Z) + alcance
			campo = self.m.grade:campo(`{no.id}:{alcance}`, cf.X - r1, cf.Z - r1, cf.X + r1, cf.Z + r1, function(x, z)
				local l = cf:PointToObjectSpace(V3.new(x, cf.Y, z))
				return math.max(0, math.abs(l.X) - mx) ^ 2 + math.max(0, math.abs(l.Z) - mz) ^ 2 < (alcance * 0.75) ^ 2
			end)
		end
		local rota = self.m.grade:caminho(campo, p.X, p.Z)
		if not rota and alcance < 11 then -- atrás de móvel ou parede: serve o alcance máximo do cliente (8,5)
			alcance = 11
			continue
		elseif not rota then
			local q = self:posDe(alvo)
			self.inalcancaveis[string.format("%s em (%d, %d, %d) a partir de (%d, %d)", alvo:GetFullName(), q.X, q.Y, q.Z, p.X, p.Z)] = true
			return false
		end
		local ate = r.agora + (if movel then 0.8 else 1e9)
		for _, ponto in rota do
			while true do
				p = j:pos()
				if not p or not self:emTurno() or no.morto then
					return false
				end
				local d = (ponto - p) * V3.new(1, 0, 1)
				local passo = self.Config.VELOCIDADE * r.dt
				if d.Magnitude <= passo then
					j:irPara(ponto, ponto + d)
					break
				end
				j:irPara(p + d.Unit * passo, ponto)
				self.andou += passo
				self:esperar(0)
				if r.agora > ate or r.agora > fim then
					break
				end
			end
			if r.agora > ate or r.agora > fim then
				break
			end
		end
		self:esperar(0)
	end
	return false
end
-- Quem está pedindo produto que dá para buscar na prateleira.
function Bot:pedidos(): { [string]: boolean }
	local r = {}
	for _, a in self.CS:GetTagged("Interativo") do
		local t = a:GetAttribute("Tipo")
		if t == "Cliente" and (a:GetAttribute("Pedindo") or "") ~= "" then
			r[a:GetAttribute("Pedindo")] = true
		elseif t == "Pedidos" then
			for id in string.gmatch(a:GetAttribute("Falta") or "", "[^,]+") do
				r[id] = true
			end
		end
	end
	return r
end
function Bot:avaliar()
	local mao, fase = self:mao(), self:estado("Fase")
	local alvos = self.CS:GetTagged("Interativo")
	local pedidos = self:pedidos()
	local pocas, prat, fila = 0, {}, {}
	for _, a in alvos do
		local t = a:GetAttribute("Tipo")
		if t == "Poca" then
			pocas += 1
		elseif t == "Prateleira" then
			prat[a:GetAttribute("Produto")] = a:GetAttributes()
		elseif t == "Cliente" and a:GetAttribute("Estado") == "fila" then
			local p = self:posDe(a)
			for _, c in self.Layout.caixas do
				if p and math.abs(p.X - c.faixaX) < 3 and p.Z < 32 and p.Z > 8 then
					fila[c.id] = (fila[c.id] or 0) + 1
				end
			end
		end
	end
	local filaTotal = 0
	for _, n in fila do
		filaTotal += n
	end
	local melhor, acaoM, nota = nil, nil, -40
	for _, a in alvos do
		local attrs = a:GetAttributes()
		local tipo = attrs.Tipo
		if (self.evitar[a] or 0) > self.m.relogio.agora then
			continue
		end
		local a1, a2 = self.Regras.resolver(tipo, attrs, mao, fase)
		for _, ac in { a1 or false, a2 or false } do
			if not ac then
				continue
			end
			local v = VALOR[`{tipo}.{ac.id}`] or 35
			if tipo == "Palete" and ac.id == "pegarCaixa" then
				local destino = if attrs.Produto == "massa" then "pao" else attrs.Produto
				local p = prat[destino]
				local falta = p and not p.Bloqueada and not p.Desabada and (p.Capacidade - p.Estoque) or 0
				v = if falta >= 6 then 20 + falta * 3 + (if p.Estoque <= 4 then 30 else 0) else -100
			elseif tipo == "Caixa" and ac.id == "pegar" then
				local p = prat[if attrs.Produto == "massa" then "pao" else attrs.Produto]
				v += if p and p.Estoque and p.Estoque <= 6 then 25 else 0
			elseif tipo == "Prateleira" and ac.id == "pegarItem" then
				v = if pedidos[attrs.Produto] then 70 else -100
			elseif tipo == "Esfregoes" and ac.id == "pegar" then
				v = if pocas > 0 then 30 + pocas * 12 else -100
			elseif tipo == "Esfregoes" and ac.id == "guardar" then
				v = if pocas > 0 then -100 else 60
			elseif tipo == "Registradora" and ac.id == "operar" then
				v = 6 + 14 * filaTotal + (if self.papel == "caixa" then 60 else 0)
			elseif tipo == "Poca" then
				v = 120
			end
			if self.papel == "repositor" and (tipo == "Palete" or tipo == "Caixa") then
				v += 25
			elseif self.papel == "apoio" and (tipo == "Cliente" or tipo == "Poca" or tipo == "Esfregoes" or tipo == "Galinha" or tipo == "ItemSolto") then
				v += 25
			end
			local dono = self.m.reservas[a]
			if dono and dono ~= self and not dono.j.saiu and dono.alvo == a then
				v -= 80
			end
			v -= math.min(self:distancia(a), 120) * 0.6
			if v > nota then
				melhor, acaoM, nota = a, ac, v
			end
		end
	end
	return melhor, acaoM, nota
end
-- Força que faz a caixa passar pela prateleira a `d` studs, com a mesma fórmula de lançamento do servidor.
local function forcaPara(d: number, sobe: number): number
	local melhor, erro = 1, math.huge
	for f = 0.2, 1, 0.05 do
		local v, vy = 18 + f * 44, 10 + 14 * f
		vy += v * sobe
		local t = (vy + math.sqrt(vy * vy + 2 * 196.2 * 1)) / 196.2
		local e = math.abs(v * math.sqrt(1 - sobe * sobe) * t - d)
		if e < erro then
			melhor, erro = f, e
		end
	end
	return melhor
end
function Bot:arremessar(alvo): boolean
	local p, q = self.j:pos(), self:posDe(alvo)
	local d = (q - p) * V3.new(1, 0, 1)
	if d.Magnitude < 9 or d.Magnitude > 26 or not self.m.grade:reta(p.X, p.Z, p.X + d.X * 0.6, p.Z + d.Z * 0.6) then
		return false
	end
	self.j:irPara(p, q)
	self.feitas.arremesso = (self.feitas.arremesso or 0) + 1
	self.j:enviar("Soltar", (d.Unit + V3.new(0, 0.35, 0)).Unit, forcaPara(d.Magnitude - 3, 0.33))
	return true
end
-- Minijogo do caixa: responde ao que o servidor manda em EstadoCaixa.
function Bot:operarCaixa()
	local desde = self.m.relogio.agora
	while self:emTurno() and self.px:GetAttribute("Caixa") do
		local e = self.j:ultimo("EstadoCaixa")
		local agora = self.m.relogio.agora
		if type(e) ~= "table" then
			self:esperar(0.2)
		elseif e.fase == "bipar" then
			desde = agora
			self:esperar(self.reacao * 0.7)
			self.j:enviar("Caixa", "bipar")
			self.feitas.bipar = (self.feitas.bipar or 0) + 1
			self:esperar(0.12)
		elseif e.fase == "codigo" then
			desde = agora
			self:esperar(self.reacao * 2.2)
			local id = e.itens[e.indice]
			local certa = table.find(e.opcoes, id) and id or e.opcoes[1]
			self.j:enviar("Caixa", "produto", if self.rng() < self.acerto then certa else e.opcoes[1 + math.floor(self.rng() * #e.opcoes)])
			self.feitas.codigo = (self.feitas.codigo or 0) + 1
			self:esperar(0.15)
		elseif e.fase == "troco" then
			desde = agora
			self:esperar(self.reacao * 3)
			local certa = 1
			for i, v in e.opcoes do
				if math.abs(v - (e.pago - e.total)) < 0.005 then
					certa = i
				end
			end
			self.j:enviar("Caixa", "troco", if self.rng() < self.acerto then certa else 1 + math.floor(self.rng() * #e.opcoes))
			self.feitas.troco = (self.feitas.troco or 0) + 1
			self:esperar(0.15)
		else -- espera: fica um pouco se é o caixa titular, senão vai ser útil
			if agora - desde > (if self.papel == "caixa" then 12 else 5) then
				self.j:enviar("Caixa", "sair")
				self:esperar(0.4)
				return
			end
			self:esperar(0.25)
		end
	end
end
-- Melancia: fica do lado oposto à saída mais próxima e corre para cima dela, nó por nó do grafo do Layout.
function Bot:empurrarMelancia(ev)
	local L = self.Layout
	local viz = {}
	for _, a in L.arestas do
		viz[a[1]], viz[a[2]] = viz[a[1]] or {}, viz[a[2]] or {}
		table.insert(viz[a[1]], a[2])
		table.insert(viz[a[2]], a[1])
	end
	local dist, fila = { ent = 0, sai = 0, dep = 0 }, { "ent", "sai", "dep" }
	local FORA = { ent = L.nos.foraEnt, sai = L.nos.foraSai, dep = L.nos.depC }
	while #fila > 0 do
		local n = table.remove(fila, 1)
		for _, v in viz[n] do
			local d = dist[n] + (L.nos[n] - L.nos[v]).Magnitude
			if not dist[v] or d < dist[v] - 0.1 then
				dist[v] = d
				table.insert(fila, v)
			end
		end
	end
	local fim = self.m.relogio.agora + 3
	while self.m.relogio.agora < fim and self:emTurno() and ev.fase == "ativo" and ev.corpo.Parent and self.j.raiz do
		local pos, eu = ev.corpo.Position * V3.new(1, 0, 1), self.j:pos() * V3.new(1, 0, 1)
		local melhor, nota = nil, math.huge
		for n, d in dist do
			local reta = (L.nos[n] - pos).Magnitude
			if reta > 5 and self.m.grade:reta(pos.X, pos.Z, L.nos[n].X, L.nos[n].Z) and d + reta < nota then
				melhor, nota = L.nos[n], d + reta
			end
		end
		for n, p in FORA do
			if (L.nos[n] - pos).Magnitude <= 6 then
				melhor = p
			end
		end
		if not melhor then
			return self:esperar(0.3)
		end
		local dir = ((melhor - pos) * V3.new(1, 0, 1)).Unit
		local atras = pos - dir * 6
		local alvo = if (eu - pos):Dot(dir) < -2.5 then pos else atras
		local d = alvo - eu
		self.j:irPara(eu + d.Unit * math.min(d.Magnitude, self.Config.VELOCIDADE * self.m.relogio.dt), pos)
		self.empurrou = (self.empurrou or 0) + 1
		self:esperar(0)
	end
end
function Bot:trabalhar()
	local ev = self.m:S().Caos.ativo("melancia")
	if ev and ev.fase == "ativo" and ev.pousou and self.papel ~= "caixa" and not self:mao() then
		return self:empurrarMelancia(ev)
	end
	if self.px:GetAttribute("Caixa") then
		return self:operarCaixa()
	elseif self.px:GetAttribute("Empurrando") then
		self.j:enviar("Carrinho", "soltar")
		return self:esperar(0.3)
	end
	local alvo, acao = self:avaliar()
	if not alvo then
		if self:mao() then -- nada a fazer com isto: larga
			self.j:enviar("Soltar", V3.new(0, 0, -1), 0)
		end
		return self:esperar(0.5)
	end
	self.alvo = alvo
	self.m.reservas[alvo] = self
	if acao.id == "repor" and self.rng() < self.arremessa then
		-- chega à distância de arremesso e joga
		if self:ate(alvo, 16) and self:mao() and self:arremessar(alvo) then
			return self:esperar(1.2)
		end
	end
	local antes = self.px:GetAttribute("Carga")
	local corre = acao.id == "domar" or acao.id == "agarrar" or alvo:GetAttribute("Tipo") == "Galinha"
	if self:ate(alvo, if corre then 8 else 6) then -- atrás de alvo que foge, o dedo já vai na tecla
		self:esperar(self.reacao * (if corre then 0.25 else 0.6 + self.rng() * 0.8))
		self:esperar(acao.segurar or 0)
		if Dom.noDe(alvo).morto then
			return
		end
		self:interagir(alvo, acao.id)
		self:esperar(self.m.latencia * 2 + 0.05)
		-- insistiu e nada mudou: tenta outra coisa por um tempo
		if self.px:GetAttribute("Carga") == antes and acao.id ~= "pancada" and acao.id ~= "esfregar" then
			local a1, a2 = self.Regras.resolver(alvo:GetAttribute("Tipo"), alvo:GetAttributes(), self:mao(), self:estado("Fase"))
			if (a1 and a1.id == acao.id) or (a2 and a2.id == acao.id) then
				self.evitar[alvo] = self.m.relogio.agora + 4
			end
		end
	else
		self.evitar[alvo] = self.m.relogio.agora + 6
	end
end
function Bot:viver()
	self:esperar(0.5 + self.rng())
	while not self.j.saiu do
		if self.parado or not self.j.raiz or not self.m:S().Perfil.get(self.px) then
			self:esperar(0.5)
		elseif self:estado("Fase") == "Turno" then
			self:trabalhar()
			self:esperar(0.05)
		else
			if self:estado("Fase") == "Intervalo" and self.voto and self.votou ~= self:estado("Turno") then
				self.votou = self:estado("Turno")
				self.j:enviar("Votar", self.voto)
			end
			self:esperar(1)
		end
	end
end
return Bot
