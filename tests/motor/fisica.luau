--!nocheck
-- Geometria e física mínima: peças, modelos, juntas, consultas espaciais (Raycast, GetPartBounds...),
-- montagens (peças soldadas movem juntas), gravidade, colisão aproximada, forças e Touched.
-- Fidelidade: colisão é "apoio da caixa orientada contra o ponto mais próximo da outra caixa", sem
-- torque de contato; serve para caixa arremessada, carrinho e item solto, não para empilhar torre.
local roblox = require("@lune/roblox")
local Classes = require("./classes")
local Dom = require("./dom")
local V3, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local vec, falha, noDe, eu = V3.new, Dom.falha, Dom.noDe, Dom.eu
local abs, floor, sqrt, max, min = math.abs, math.floor, math.sqrt, math.max, math.min
local IDENT, ZERO = CF.identity, V3.zero
local CELULA = 8

local Fisica = {}
Fisica.__index = Fisica

function Fisica.novo(dom)
	local f = setmetatable({
		dom = dom, grade = {}, grandes = {}, selo = 0, pendentes = {}, dinamicas = {}, forcas = {},
		ouvintes = setmetatable({}, { __mode = "k" }), contatos = setmetatable({}, { __mode = "k" }),
		semColisao = {}, grupos = { Default = {} }, partes = 0, resto = 0,
		simula = function()
			return true
		end,
	}, Fisica)
	dom.fis = f
	return f
end

---------------------------------------------------------------- geometria em números (rápida)
local function cfDe(no)
	return no.v.CFrame or IDENT
end
local function tamDe(no)
	return no.v.Size or no.c.padroes.Size
end
Fisica.cfDe = cfDe
-- { x,y,z, r00..r22 (linhas), meia-extensões hx,hy,hz, extensões no mundo ex,ey,ez }
local function geo(no)
	local g = no.g
	if g then
		return g
	end
	local x, y, z, a, b, c, d, e, f, h, i, j = cfDe(no):GetComponents()
	local s = tamDe(no)
	local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
	g = {
		x, y, z, a, b, c, d, e, f, h, i, j, hx, hy, hz,
		abs(a) * hx + abs(b) * hy + abs(c) * hz, abs(d) * hx + abs(e) * hy + abs(f) * hz, abs(h) * hx + abs(i) * hy + abs(j) * hz,
	}
	no.g = g
	return g
end
Fisica.geo = geo
local function interessa(no): boolean
	local v = no.v
	return v.CanCollide ~= false or v.CanQuery ~= false or v.CanTouch ~= false
end
function Fisica:retirarDaGrade(no)
	local cel = no.cel
	if cel then
		for _, c in cel do
			c[no] = nil
		end
		no.cel = nil
	end
	self.grandes[no] = nil
end
function Fisica:porNaGrade(no)
	if not interessa(no) then
		self:retirarDaGrade(no)
		return
	end
	local g = geo(no)
	local x0, x1 = floor((g[1] - g[16]) / CELULA), floor((g[1] + g[16]) / CELULA)
	local z0, z1 = floor((g[3] - g[18]) / CELULA), floor((g[3] + g[18]) / CELULA)
	local faixa = no.faixa
	if no.cel and faixa and faixa[1] == x0 and faixa[2] == x1 and faixa[3] == z0 and faixa[4] == z1 then
		return
	end
	self:retirarDaGrade(no)
	no.faixa = { x0, x1, z0, z1 }
	if (x1 - x0 + 1) * (z1 - z0 + 1) > 60 then
		self.grandes[no] = true
		return
	end
	local cel = {}
	for x = x0, x1 do
		for z = z0, z1 do
			local k = x * 65536 + z
			local c = self.grade[k]
			if not c then
				c = {}
				self.grade[k] = c
			end
			c[no] = true
			table.insert(cel, c)
		end
	end
	no.cel = cel
end
-- Chama f(no) uma vez para cada peça cuja célula toca o retângulo; f devolve true para parar.
function Fisica:perto(x0, z0, x1, z1, f)
	self.selo += 1
	local selo = self.selo
	for no in self.grandes do
		if f(no) then
			return
		end
	end
	for x = floor(x0 / CELULA), floor(x1 / CELULA) do
		for z = floor(z0 / CELULA), floor(z1 / CELULA) do
			local c = self.grade[x * 65536 + z]
			if c then
				for no in c do
					if no.selo ~= selo then
						no.selo = selo
						if f(no) then
							return
						end
					end
				end
			end
		end
	end
end
-- Ponto da caixa mais próximo de (px,py,pz).
local function maisPerto(g, px, py, pz)
	local dx, dy, dz = px - g[1], py - g[2], pz - g[3]
	local hx, hy, hz = g[13], g[14], g[15]
	local lx = dx * g[4] + dy * g[7] + dz * g[10]
	local ly = dx * g[5] + dy * g[8] + dz * g[11]
	local lz = dx * g[6] + dy * g[9] + dz * g[12]
	local cx, cy, cz = max(-hx, min(hx, lx)), max(-hy, min(hy, ly)), max(-hz, min(hz, lz))
	return g[1] + cx * g[4] + cy * g[5] + cz * g[6], g[2] + cx * g[7] + cy * g[8] + cz * g[9], g[3] + cx * g[10] + cy * g[11] + cz * g[12], lx, ly, lz
end
-- Separating axis theorem entre duas caixas orientadas.
local function sobrepoe(a, b, folga): boolean
	local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	if abs(dx) > a[16] + b[16] + folga or abs(dy) > a[17] + b[17] + folga or abs(dz) > a[18] + b[18] + folga then
		return false
	end
	local function separa(x, y, z): boolean
		local n = sqrt(x * x + y * y + z * z)
		if n < 1e-4 then
			return false
		end
		x, y, z = x / n, y / n, z / n
		local ra = abs(x * a[4] + y * a[7] + z * a[10]) * a[13] + abs(x * a[5] + y * a[8] + z * a[11]) * a[14] + abs(x * a[6] + y * a[9] + z * a[12]) * a[15]
		local rb = abs(x * b[4] + y * b[7] + z * b[10]) * b[13] + abs(x * b[5] + y * b[8] + z * b[11]) * b[14] + abs(x * b[6] + y * b[9] + z * b[12]) * b[15]
		return abs(x * dx + y * dy + z * dz) > ra + rb + folga
	end
	for i = 0, 2 do
		if separa(a[4 + i], a[7 + i], a[10 + i]) or separa(b[4 + i], b[7 + i], b[10 + i]) then
			return false
		end
	end
	for i = 0, 2 do
		local ax, ay, az = a[4 + i], a[7 + i], a[10 + i]
		for j = 0, 2 do
			local bx, by, bz = b[4 + j], b[7 + j], b[10 + j]
			if separa(ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx) then
				return false
			end
		end
	end
	return true
end
Fisica.sobrepoe = sobrepoe

---------------------------------------------------------------- filtros de consulta
local function filtroDe(params)
	local mt = params ~= nil and getmetatable(params)
	return type(mt) == "table" and mt.dados or nil
end
function Fisica:gruposColidem(a, b): boolean
	local ga = self.grupos[a]
	return not (ga and ga[b])
end
function Fisica:passa(no, dados, agora): boolean
	if no.v.CanQuery == false or not (no.v.CanCollide ~= false or not (dados and dados.RespectCanCollide)) then
		return false
	end
	if not dados then
		return true
	end
	if dados.CollisionGroup ~= "Default" and not self:gruposColidem(dados.CollisionGroup, no.v.CollisionGroup or "Default") then
		return false
	end
	local dentro = false
	if #dados.FilterDescendantsInstances > 0 then
		local conj = dados.conj
		if dados.selo ~= agora then
			conj = {}
			for _, px in dados.FilterDescendantsInstances do
				conj[noDe(px)] = true
			end
			dados.conj, dados.selo = conj, agora
		end
		local a = no
		while a do
			if conj[a] then
				dentro = true
				break
			end
			a = a.p
		end
	end
	return dentro == (dados.FilterType == Enum.RaycastFilterType.Include)
end
local consultas = 0
local function novaConsulta()
	consultas += 1
	return consultas
end
-- Raio contra caixa orientada (bola: esfera). Devolve distância normalizada t e normal.
local function raioCaixa(no, ox, oy, oz, dx, dy, dz)
	local g = geo(no)
	local rx, ry, rz = ox - g[1], oy - g[2], oz - g[3]
	if no.v.Shape == Enum.PartType.Ball then
		local r = min(g[13], g[14], g[15])
		local a, b, c = dx * dx + dy * dy + dz * dz, rx * dx + ry * dy + rz * dz, rx * rx + ry * ry + rz * rz - r * r
		local d = b * b - a * c
		if d < 0 or c < 0 then
			return nil
		end
		local t = (-b - sqrt(d)) / a
		if t < 0 or t > 1 then
			return nil
		end
		return t, (rx + dx * t) / r, (ry + dy * t) / r, (rz + dz * t) / r
	end
	local perto, longe, eixo, sinal = -math.huge, math.huge, 0, 0
	for i = 0, 2 do
		local ax, ay, az = g[4 + i], g[7 + i], g[10 + i]
		local o, d, h = rx * ax + ry * ay + rz * az, dx * ax + dy * ay + dz * az, g[13 + i]
		if abs(d) < 1e-9 then
			if abs(o) > h then
				return nil
			end
		else
			local t1, t2 = (-h - o) / d, (h - o) / d
			local s = -1
			if t1 > t2 then
				t1, t2, s = t2, t1, 1
			end
			if t1 > perto then
				perto, eixo, sinal = t1, i, s
			end
			longe = min(longe, t2)
			if perto > longe then
				return nil
			end
		end
	end
	if perto < 0 or perto > 1 then
		return nil -- origem dentro da peça não conta, como no Roblox
	end
	return perto, g[4 + eixo] * sinal, g[7 + eixo] * sinal, g[10 + eixo] * sinal
end
function Fisica:raio(origem, direcao, params, raioExtra)
	local ox, oy, oz, dx, dy, dz = origem.X, origem.Y, origem.Z, direcao.X, direcao.Y, direcao.Z
	local dados, sel = filtroDe(params), novaConsulta()
	local melhor, mn, nx, ny, nz = math.huge, nil, 0, 0, 0
	local e = raioExtra or 0
	-- percorre em trechos para não varrer o retângulo inteiro de um raio diagonal longo
	local passos = max(1, math.ceil(sqrt(dx * dx + dz * dz) / 24))
	for i = 1, passos do
		local a, b = (i - 1) / passos, i / passos
		local xa, xb, za, zb = ox + dx * a, ox + dx * b, oz + dz * a, oz + dz * b
		self:perto(min(xa, xb) - e, min(za, zb) - e, max(xa, xb) + e, max(za, zb) + e, function(no)
			local t, x, y, z = raioCaixa(no, ox, oy, oz, dx, dy, dz)
			if t and t < melhor and self:passa(no, dados, sel) then
				melhor, mn, nx, ny, nz = t, no, x, y, z
			end
			return false
		end)
		if melhor <= b then
			break
		end
	end
	if not mn then
		return nil
	end
	local r = {
		Instance = mn.px, Position = vec(ox + dx * melhor, oy + dy * melhor, oz + dz * melhor), Normal = vec(nx, ny, nz),
		Distance = melhor * sqrt(dx * dx + dy * dy + dz * dz), Material = Dom.ler(mn, "Material"),
	}
	return (Dom.objeto("RaycastResult", function(_, k)
		return r[k] or falha(`{k} is not a valid member of RaycastResult`)
	end))
end
function Fisica:consultar(x0, z0, x1, z1, params, teste)
	local dados, sel, r = filtroDe(params), novaConsulta(), {}
	local limite = dados and dados.MaxParts and dados.MaxParts > 0 and dados.MaxParts or math.huge
	self:perto(x0, z0, x1, z1, function(no)
		if teste(geo(no)) and self:passa(no, dados, sel) then
			table.insert(r, no)
		end
		return #r >= limite
	end)
	table.sort(r, function(a, b)
		return a.id < b.id
	end)
	return Dom.proxies(r)
end

---------------------------------------------------------------- montagens (peças soldadas)
local function junta(no) -- parte0, parte1 de uma junta ativa
	local c = no.c.eh
	if c.JointInstance or c.WeldConstraint then
		if no.v.Enabled == false then
			return nil
		end
		return noDe(no.v.Part0), noDe(no.v.Part1)
	elseif c.RigidConstraint then
		local a, b = noDe(no.v.Attachment0), noDe(no.v.Attachment1)
		return a and a.p, b and b.p
	end
	return nil
end
local EH_JUNTA = { "JointInstance", "WeldConstraint", "RigidConstraint" }
local function ehJunta(no): boolean
	for _, c in EH_JUNTA do
		if no.c.eh[c] then
			return true
		end
	end
	return false
end
local function massa(no): number
	if no.v.Massless and not no.raizDe then
		return 0
	end
	local s = tamDe(no)
	local cp = no.v.CustomPhysicalProperties
	return s.X * s.Y * s.Z * (cp and cp.Density or 0.7)
end
function Fisica:soltarMontagem(no)
	local m = no.m
	if m then
		self.dinamicas[m] = nil
		for _, p in m.partes do
			p.m = nil
			if p.d == self.dom.ws then
				self.pendentes[p] = true
			end
		end
	elseif no.d == self.dom.ws then
		self.pendentes[no] = true
	end
end
function Fisica:montagem(no)
	if no.m then
		return no.m
	end
	local partes, visto, fila = {}, { [no] = true }, { no }
	local ancorada, raiz, peso = false, no, -1
	while #fila > 0 do
		local p = table.remove(fila) :: any
		table.insert(partes, p)
		if p.m then
			self.dinamicas[p.m] = nil -- montagem velha, incompleta
		end
		local anc = p.v.Anchored == true
		local s = tamDe(p)
		local w = (if anc then 1e12 else 0) + (if p.n == "HumanoidRootPart" then 1e9 else 0) + (p.v.RootPriority or 0) * 1e6 + s.X * s.Y * s.Z * (if p.v.Massless then 1e-4 else 1)
		if w > peso then
			raiz, peso = p, w
		end
		ancorada = ancorada or anc
		for j in p.juntas or {} do
			local a, b = junta(j)
			local outro = if a == p then b else a
			if outro and not visto[outro] and outro.d == self.dom.ws then
				visto[outro] = true
				table.insert(fila, outro)
			end
		end
	end
	local m = { partes = partes, raiz = raiz, ancorada = ancorada, rel = {}, parado = 0, colisores = {}, massa = 0 }
	local inv = cfDe(raiz):Inverse()
	for _, p in partes do
		p.m = m
		m.rel[p] = inv * cfDe(p)
		m.massa += massa(p)
		if p.v.CanCollide ~= false then
			table.insert(m.colisores, p)
		end
		if p ~= raiz and p.vel and not raiz.vel then
			raiz.vel, raiz.giro = p.vel, p.giro
		end
	end
	if m.massa <= 0 then
		local s = tamDe(raiz)
		m.massa = s.X * s.Y * s.Z * 0.7
	end
	if not ancorada and no.d == self.dom.ws then
		self.dinamicas[m] = true
	end
	return m
end
function Fisica:acordar(no)
	if no.d == self.dom.ws then
		local m = self:montagem(no)
		m.parado, m.dormindo = 0, false
	end
end
-- Acorda o que dormia apoiado numa peça que mexeu ou sumiu.
function Fisica:acordarVizinhos(no)
	local g = geo(no)
	self:perto(g[1] - g[16] - 1, g[3] - g[18] - 1, g[1] + g[16] + 1, g[3] + g[18] + 1, function(o)
		if o.m and o.m.dormindo then
			o.m.dormindo, o.m.parado = false, 0
		end
		return false
	end)
end

local function avisarCF(no)
	if no.sp or no.s then
		Dom.mudou(no, "CFrame")
		Dom.mudou(no, "Position")
		Dom.mudou(no, "Orientation")
		Dom.mudou(no, "Rotation")
	end
end
-- Grava o CFrame de UMA peça e atualiza a grade. `calado`: movimento físico, sem sinais nem réplica própria.
function Fisica:gravar(no, cf, calado)
	no.v.CFrame = cf
	no.g = nil
	if no.d == self.dom.ws then
		self:porNaGrade(no)
	end
	if not calado then
		if self.dom.replicar and no.d then
			self.dom.replicar("prop", no, "CFrame", cf)
		end
		avisarCF(no)
	end
end
function Fisica:posicionar(m, cfRaiz, calado)
	for _, p in m.partes do
		if p == m.raiz then
			self:gravar(p, cfRaiz, calado)
		elseif not (m.ancorada and p.v.Anchored) then
			self:gravar(p, cfRaiz * m.rel[p], calado)
		end
	end
end
-- Script gravou CFrame/Position: a montagem inteira acompanha (Position só arrasta juntas do tipo Weld/Motor).
function Fisica:mover(no, cf, soPosicao)
	if Dom.temNaN(cf) then
		falha(`[SIMULADOR] NaN gravado no CFrame de {Dom.caminho(no)}`)
	end
	local p = cf.Position
	if abs(p.X) > 1e5 or abs(p.Y) > 1e5 or abs(p.Z) > 1e5 then
		self.dom:avisar(`[SIMULADOR] posição absurda em {Dom.caminho(no)}: {p} ({Dom.posicao()})`)
	end
	if no.d ~= self.dom.ws then
		self:gravar(no, cf)
		return
	end
	local m = self:montagem(no)
	if #m.partes == 1 then
		self:gravar(no, cf)
	elseif m.ancorada and no ~= m.raiz then
		self:gravar(no, cf)
		m.rel[no] = cfDe(m.raiz):Inverse() * cf
	else
		local sozinha = soPosicao
		if soPosicao then
			for j in no.juntas or {} do
				sozinha = sozinha and j.c.nome == "WeldConstraint"
			end
		end
		if sozinha then
			self:gravar(no, cf)
			self:soltarMontagem(no)
		else
			self:posicionar(m, cf * m.rel[no]:Inverse())
		end
	end
	m.parado, m.dormindo = 0, false
	if m.ancorada then
		self:acordarVizinhos(no)
	end
end
-- Weld/Motor6D: ao ativar, encaixa a parte "leve" na posição ditada por C0/C1.
function Fisica:encaixar(no)
	if not no.c.eh.JointInstance then
		return
	end
	local a, b = junta(no)
	if not a or not b or a == b or a.d ~= self.dom.ws or b.d ~= self.dom.ws then
		return
	end
	local c0, c1 = no.v.C0 or IDENT, no.v.C1 or IDENT
	local alvoB = cfDe(a) * c0 * (no.v.Transform or IDENT) * c1:Inverse()
	if alvoB:FuzzyEq(cfDe(b), 1e-3) then
		return
	end
	local function peso(p)
		local w = 0
		local visto, fila = { [p] = true }, { p }
		while #fila > 0 do
			local q = table.remove(fila) :: any
			local s = tamDe(q)
			w += (if q.v.Anchored then 1e12 else 0) + (if q.n == "HumanoidRootPart" then 1e9 else 0) + (if q.v.Massless then 0 else s.X * s.Y * s.Z)
			for j in q.juntas or {} do
				local x, y = junta(j)
				local o = if x == q then y else x
				if j ~= no and o and not visto[o] then
					visto[o] = true
					table.insert(fila, o)
				end
			end
		end
		return w, visto
	end
	local pa, ga = peso(a)
	local pb, gb = peso(b)
	if ga[b] then
		return -- laço de juntas: a posição já é ditada pelas outras
	end
	local grupo, delta
	if pb > pa then
		grupo, delta = ga, (cfDe(b) * c1 * (no.v.Transform or IDENT):Inverse() * c0:Inverse()) * cfDe(a):Inverse()
	else
		grupo, delta = gb, alvoB * cfDe(b):Inverse()
	end
	for p in grupo do
		if not p.v.Anchored then
			self:gravar(p, delta * cfDe(p))
		end
	end
end
function Fisica:atualizarJunta(no)
	local ativa = no.d == self.dom.ws
	local a, b
	if ativa then
		a, b = junta(no)
	end
	local ligadas = no.ligadas
	if ligadas and (ligadas[1] ~= a or ligadas[2] ~= b) then
		for _, p in ligadas do
			if p.juntas then
				p.juntas[no] = nil
			end
			self:soltarMontagem(p)
		end
		no.ligadas = nil
	end
	if a and b then
		if not no.ligadas then
			for _, p in { a, b } do
				p.juntas = p.juntas or {}
				p.juntas[no] = true
				self:soltarMontagem(p)
			end
			no.ligadas = { a, b }
		end
		self:encaixar(no)
		self:soltarMontagem(a)
	end
end

---------------------------------------------------------------- entrar/sair do Workspace
local FORCAS = { AlignPosition = 1, AlignOrientation = 1, LinearVelocity = 1, AngularVelocity = 1, VectorForce = 1, Torque = 1, BodyVelocity = 1, BodyPosition = 1, BodyGyro = 1, BodyForce = 1, BodyAngularVelocity = 1, BodyThrust = 1 }
local SEM_FISICA = { "RopeConstraint", "RodConstraint", "SpringConstraint", "HingeConstraint", "PrismaticConstraint", "CylindricalConstraint", "BallSocketConstraint", "PlaneConstraint", "UniversalConstraint", "TorsionSpringConstraint", "LineForce" }
function Fisica:trocou(no, _velho, servico)
	local dentro = servico == self.dom.ws
	if no.c.eh.BasePart and no.c.nome ~= "Terrain" then
		if dentro then
			if not no.noMundo then
				no.noMundo = true
				self.partes += 1
				no.g = nil
				self:porNaGrade(no)
				self.pendentes[no] = true
				for j in table.clone(no.juntas or {}) do
					self:atualizarJunta(j) -- a junta entrou antes desta peça
				end
			end
		elseif no.noMundo then
			no.noMundo = false
			self.partes -= 1
			if no.v.CanCollide ~= false then
				self:acordarVizinhos(no)
			end
			self:retirarDaGrade(no)
			self:soltarMontagem(no)
			self.pendentes[no] = nil
			self.contatos[no] = nil
			no.m = nil
			for j in table.clone(no.juntas or {}) do
				self:atualizarJunta(j)
			end
		end
	elseif ehJunta(no) then
		self:atualizarJunta(no)
	elseif FORCAS[no.c.nome] then
		self.forcas[no] = dentro or nil
	elseif no.c.nome == "NoCollisionConstraint" then
		self.semColisao[no] = dentro or nil
	elseif dentro and table.find(SEM_FISICA, no.c.nome) then
		Dom.naoSimulados[`física de {no.c.nome}`] = Dom.posicao()
	end
end

---------------------------------------------------------------- passo
local G = 196.2
local function velDe(m)
	return m.raiz.vel or ZERO
end
function Fisica:aplicarForcas(dt)
	for no in self.forcas do
		local v, c = no.v, no.c.nome
		local corpo = no.c.eh.BodyMover
		local a0 = noDe(v.Attachment0)
		local parte = if corpo then no.p else a0 and a0.p
		if v.Enabled == false or not parte or not parte.c.eh.BasePart or parte.d ~= self.dom.ws then
			continue
		end
		local m = self:montagem(parte)
		if m.ancorada or not self.simula(m) then
			continue
		end
		m.dormindo, m.parado = false, 0
		local raiz, vel = m.raiz, velDe(m)
		local function rumoA(alvo, forcaMax)
			local d = alvo - vel
			local lim = forcaMax / m.massa * dt
			raiz.vel = if d.Magnitude <= lim or lim == math.huge then alvo else vel + d.Unit * lim
		end
		local l = function(k)
			return Dom.ler(no, k)
		end
		if c == "AlignPosition" then
			local a1 = noDe(v.Attachment1)
			local alvo = if l("Mode") == Enum.PositionAlignmentMode.OneAttachment then l("Position") else a1 and Dom.ler(a1, "WorldPosition")
			if alvo then
				local d = alvo - Dom.ler(a0, "WorldPosition")
				if v.RigidityEnabled then
					raiz.vel = d / dt
				else
					local u = d * min(l("Responsiveness"), 1 / dt)
					local lim = l("MaxVelocity")
					rumoA(if u.Magnitude > lim then u.Unit * lim else u, l("MaxForce") + m.massa * G)
				end
				m.semQueda = true
			end
		elseif c == "LinearVelocity" then
			local rel = l("RelativeTo")
			local base = if rel == Enum.ActuatorRelativeTo.Attachment0 then Dom.ler(a0, "WorldCFrame").Rotation else IDENT
			local modo = l("VelocityConstraintMode")
			local lim = if l("ForceLimitsEnabled") == false then math.huge else l("MaxForce")
			if modo == Enum.VelocityConstraintMode.Line then
				local eixo = base * l("LineDirection").Unit
				rumoA(vel + eixo * (l("LineVelocity") - vel:Dot(eixo)), lim)
			elseif modo == Enum.VelocityConstraintMode.Plane then
				local e1, e2, pv = base * l("PrimaryTangentAxis").Unit, base * l("SecondaryTangentAxis").Unit, l("PlaneVelocity")
				rumoA(vel + e1 * (pv.X - vel:Dot(e1)) + e2 * (pv.Y - vel:Dot(e2)), lim)
			else
				rumoA(base * l("VectorVelocity"), lim)
				m.semQueda = true
			end
		elseif c == "VectorForce" then
			local base = if l("RelativeTo") == Enum.ActuatorRelativeTo.Attachment0 then Dom.ler(a0, "WorldCFrame").Rotation else IDENT
			raiz.vel = vel + base * l("Force") * (dt / m.massa)
		elseif c == "BodyForce" then
			raiz.vel = vel + l("Force") * (dt / m.massa)
		elseif c == "BodyVelocity" then
			rumoA(l("Velocity"), l("MaxForce").Magnitude)
		elseif c == "BodyPosition" then
			rumoA((l("Position") - cfDe(parte).Position) * 6, l("MaxForce").Magnitude)
			m.semQueda = true
		elseif c == "AngularVelocity" then
			raiz.giro = l("AngularVelocity")
		elseif c == "BodyAngularVelocity" then
			raiz.giro = l("AngularVelocity")
		elseif c == "AlignOrientation" or c == "BodyGyro" then
			local a1 = noDe(v.Attachment1)
			local alvo = if c == "BodyGyro" then l("CFrame").Rotation elseif l("Mode") == Enum.OrientationAlignmentMode.OneAttachment then l("CFrame").Rotation else a1 and Dom.ler(a1, "WorldCFrame").Rotation
			if alvo then
				local atual = if a0 then Dom.ler(a0, "WorldCFrame").Rotation else cfDe(parte).Rotation
				local k = if v.RigidityEnabled then 1 else min(1, dt * (if c == "BodyGyro" then 10 else l("Responsiveness")))
				local r = cfDe(raiz)
				raiz.giro = nil
				self:posicionar(m, CF.new(r.Position) * (atual:Lerp(alvo, k) * atual:Inverse()) * r.Rotation, true)
			end
		end
	end
end
local function atrito(no): number
	local cp = no.v.CustomPhysicalProperties
	return cp and cp.Friction or 0.3
end
local function quique(no): number
	local cp = no.v.CustomPhysicalProperties
	return cp and cp.Elasticity or 0.2
end
function Fisica:podemColidir(a, b): boolean
	if not self:gruposColidem(a.v.CollisionGroup or "Default", b.v.CollisionGroup or "Default") then
		return false
	end
	for no in self.semColisao do
		local p, q = noDe(no.v.Part0), noDe(no.v.Part1)
		if no.v.Enabled ~= false and ((p == a and q == b) or (p == b and q == a)) then
			return false
		end
	end
	return true
end
local function porId(a, b): boolean
	return a.id < b.id
end
-- Empurra a montagem para fora do que ela penetrou e corrige a velocidade.
function Fisica:colidir(m, dt)
	local raiz = m.raiz
	local apoiado = false
	for _, p in m.colisores do
		local g = geo(p)
		local bola = p.v.Shape == Enum.PartType.Ball
		local perto = {}
		self:perto(g[1] - g[16], g[3] - g[18], g[1] + g[16], g[3] + g[18], function(o)
			if o.v.CanCollide ~= false and o.m ~= m and not o.personagem and not p.personagem then
				table.insert(perto, o)
			end
			return false
		end)
		table.sort(perto, porId)
		for _, o in perto do
			g = geo(p)
			local h = geo(o)
			if abs(g[1] - h[1]) > g[16] + h[16] or abs(g[2] - h[2]) > g[17] + h[17] or abs(g[3] - h[3]) > g[18] + h[18] then
				continue
			end
			local qx, qy, qz, lx, ly, lz = maisPerto(h, g[1], g[2], g[3])
			local nx, ny, nz = g[1] - qx, g[2] - qy, g[3] - qz
			local d = sqrt(nx * nx + ny * ny + nz * nz)
			local fundo = 0
			if d < 1e-4 then -- centro dentro da outra: sai pelo lado mais próximo
				local fx, fy, fz = h[13] - abs(lx), h[14] - abs(ly), h[15] - abs(lz)
				local i = if fy <= fx and fy <= fz then 1 elseif fx <= fz then 0 else 2
				local s = if (if i == 0 then lx elseif i == 1 then ly else lz) < 0 then -1 else 1
				nx, ny, nz = h[4 + i] * s, h[7 + i] * s, h[10 + i] * s
				fundo = if i == 0 then fx elseif i == 1 then fy else fz
				d = 0
			else
				nx, ny, nz = nx / d, ny / d, nz / d
			end
			local e = if bola then min(g[13], g[14], g[15]) else abs(nx * g[4] + ny * g[7] + nz * g[10]) * g[13] + abs(nx * g[5] + ny * g[8] + nz * g[11]) * g[14] + abs(nx * g[6] + ny * g[9] + nz * g[12]) * g[15]
			local pen = e + fundo - d
			if pen <= 0 or not self:podemColidir(p, o) then
				continue
			end
			local n = vec(nx, ny, nz)
			local outro = self:montagem(o)
			local movel = not outro.ancorada and self.simula(outro)
			local parte = if movel and not outro.dormindo then 0.5 else 1
			self:posicionar(m, cfDe(raiz) + n * (pen * parte), true)
			local vel = velDe(m)
			local rel = vel - (if outro.ancorada then ZERO else velDe(outro))
			local vn = rel:Dot(n)
			if vn < 0 then
				-- só quica o que chega mais rápido do que a gravidade de um passo: senão nada para quieto
				local imp = -vn * (1 + (if vn < -(G * dt * 1.5 + 2) then max(quique(p), quique(o)) else 0))
				local tang = rel - n * vn
				local tm = tang.Magnitude
				local freio = if tm > 1e-4 then min(tm, (atrito(p) + atrito(o)) / 2 * imp) else 0
				local dv = n * imp - (if freio > 0 then tang.Unit * freio else ZERO)
				raiz.vel = vel + dv * (if movel then outro.massa / (m.massa + outro.massa) else 1)
				if movel then
					outro.raiz.vel = velDe(outro) - dv * (m.massa / (m.massa + outro.massa))
					if outro.dormindo and dv.Magnitude > 3 then
						outro.dormindo, outro.parado = false, 0
					end
				end
				if raiz.giro then
					raiz.giro = raiz.giro * 0.8
				end
			end
			apoiado = apoiado or ny > 0.5
		end
	end
	m.apoiado = apoiado
end
function Fisica:passo(dt)
	for no in table.clone(self.pendentes) do
		self.pendentes[no] = nil
		if no.d == self.dom.ws then
			self:montagem(no)
		end
	end
	self:aplicarForcas(dt)
	local limite = Dom.ler(self.dom.ws, "FallenPartsDestroyHeight")
	local g = Dom.ler(self.dom.ws, "Gravity")
	local lista = {}
	for m in self.dinamicas do
		table.insert(lista, m)
	end
	table.sort(lista, function(a, b)
		return a.raiz.id < b.raiz.id
	end)
	for _, m in lista do
		local raiz = m.raiz
		if m.dormindo or raiz.personagem or not self.dinamicas[m] or not self.simula(m) then
			continue
		end
		local vel = velDe(m)
		if not m.semQueda then
			vel -= vec(0, g * dt, 0)
			raiz.vel = vel
		end
		m.semQueda = nil
		local passos = 1
		for _, p in m.colisores do
			local h = geo(p)
			passos = max(passos, math.ceil(vel.Magnitude * dt / (0.6 * min(h[13], h[14], h[15]))))
		end
		passos = min(passos, 12)
		local sub = dt / passos
		for _ = 1, passos do
			local cf = cfDe(raiz)
			local giro = raiz.giro
			local rot = if giro and giro.Magnitude > 0.01 then CF.fromAxisAngle(giro.Unit, giro.Magnitude * sub) * cf.Rotation else cf.Rotation
			self:posicionar(m, CF.new(cf.Position + velDe(m) * sub) * rot, true)
			if #m.colisores > 0 then
				self:colidir(m, sub)
			end
		end
		m.movida = true
		if velDe(m).Magnitude < 0.6 and (not raiz.giro or raiz.giro.Magnitude < 0.5) and m.apoiado then
			m.parado += dt
			if m.parado > 0.4 then
				m.dormindo = true
				raiz.vel, raiz.giro = nil, nil
			end
		else
			m.parado = 0
		end
		if self.dom.replicar then
			self.dom.replicar("fis", raiz, m)
		end
		if cfDe(raiz).Position.Y < limite then
			for _, p in m.partes do
				Dom.destruir(p) -- o Roblox apaga as PEÇAS; o Model vazio fica para trás
			end
		end
	end
	self:toques()
end
function Fisica:toques()
	local prontos = {}
	for no in self.ouvintes do
		local a, b = no.s and no.s.Touched, no.s and no.s.TouchEnded
		if no.d == self.dom.ws and no.v.CanTouch ~= false and ((a and #a.lista > 0) or (b and #b.lista > 0)) then
			table.insert(prontos, no)
		end
	end
	table.sort(prontos, function(a, b)
		return a.id < b.id
	end)
	for _, no in prontos do
		local g, antes, agora = geo(no), self.contatos[no] or {}, {}
		local minha = self:montagem(no)
		self:perto(g[1] - g[16], g[3] - g[18], g[1] + g[16], g[3] + g[18], function(o)
			if o ~= no and o.v.CanTouch ~= false then
				local m = self:montagem(o)
				if m ~= minha and not (m.ancorada and minha.ancorada) and sobrepoe(g, geo(o), 0.02) then
					agora[o] = true
				end
			end
			return false
		end)
		self.contatos[no] = agora
		for i, par in { { agora, antes }, { antes, agora } } do
			local novos = {}
			for o in par[1] do
				if not par[2][o] then
					table.insert(novos, o)
				end
			end
			table.sort(novos, porId)
			for _, o in novos do
				Dom.disparar(no, if i == 1 then "Touched" else "TouchEnded", o.px)
			end
		end
	end
end

---------------------------------------------------------------- BasePart
local function exigir(v, tipo: string, prop: string)
	if Dom.tipoDe(v) ~= tipo then
		falha(`Unable to assign property {prop}. {tipo} expected, got {Dom.tipoDe(v)}`)
	end
	return v
end
local rad, deg = math.rad, math.deg
local function orientacao(cf)
	local x, y, z = cf:ToOrientation()
	return vec(deg(x), deg(y), deg(z))
end
local function comEuler(cf, v)
	return CF.new(cf.Position) * CF.fromOrientation(rad(v.X), rad(v.Y), rad(v.Z))
end
local function raizVel(no)
	return if no.d == no.dom.ws then no.dom.fis:montagem(no).raiz else no
end
local function flag(nome)
	return function(no, v)
		if type(v) ~= "boolean" then
			falha(`Unable to assign property {nome}. boolean expected, got {Dom.tipoDe(v)}`)
		end
		if Dom.definir(no, nome, v) and no.d == no.dom.ws then
			local f = no.dom.fis
			if nome == "CanCollide" and not v then
				f:acordarVizinhos(no)
			end
			if nome ~= "CanQuery" then
				f:soltarMontagem(no)
			end
			if nome == "Anchored" and v then
				no.vel, no.giro = nil, nil
			end
			if nome ~= "Anchored" and nome ~= "Massless" then
				f:porNaGrade(no)
			end
		end
	end
end
Classes.ler.BasePart = {
	Position = function(no)
		return cfDe(no).Position
	end,
	Orientation = function(no)
		return orientacao(cfDe(no))
	end,
	Rotation = function(no)
		local x, y, z = cfDe(no):ToEulerAnglesXYZ()
		return vec(deg(x), deg(y), deg(z))
	end,
	AssemblyLinearVelocity = function(no)
		return raizVel(no).vel or ZERO
	end,
	AssemblyAngularVelocity = function(no)
		return raizVel(no).giro or ZERO
	end,
	AssemblyRootPart = function(no)
		return no.d == no.dom.ws and no.dom.fis:montagem(no).raiz.px or nil
	end,
	AssemblyMass = function(no)
		if no.d ~= no.dom.ws then
			return massa(no)
		end
		local m = no.dom.fis:montagem(no)
		return if m.ancorada then math.huge else m.massa
	end,
	AssemblyCenterOfMass = function(no)
		return cfDe(raizVel(no)).Position
	end,
	Mass = function(no)
		return massa(no)
	end,
	CenterOfMass = function()
		return ZERO
	end,
	ExtentsSize = function(no)
		return tamDe(no)
	end,
	ExtentsCFrame = cfDe,
	BrickColor = function(no)
		return roblox.BrickColor.new(Dom.ler(no, "Color"))
	end,
}
local EB = {
	CFrame = function(no, v)
		no.dom.fis:mover(no, exigir(v, "CFrame", "CFrame"))
	end,
	Position = function(no, v)
		no.dom.fis:mover(no, cfDe(no).Rotation + exigir(v, "Vector3", "Position"), true)
	end,
	Orientation = function(no, v)
		no.dom.fis:mover(no, comEuler(cfDe(no), exigir(v, "Vector3", "Orientation")), true)
	end,
	Rotation = function(no, v)
		exigir(v, "Vector3", "Rotation")
		no.dom.fis:mover(no, CF.new(cfDe(no).Position) * CF.Angles(rad(v.X), rad(v.Y), rad(v.Z)), true)
	end,
	Size = function(no, v)
		exigir(v, "Vector3", "Size")
		if Dom.temNaN(v) then
			falha(`[SIMULADOR] NaN gravado em Size de {Dom.caminho(no)}`)
		end
		local function lim(n)
			return math.clamp(n, 0.001, 2048)
		end
		if Dom.definir(no, "Size", vec(lim(v.X), lim(v.Y), lim(v.Z))) then
			no.g = nil
			if no.d == no.dom.ws then
				no.dom.fis:porNaGrade(no)
				no.dom.fis:soltarMontagem(no)
			end
		end
	end,
	AssemblyLinearVelocity = function(no, v)
		exigir(v, "Vector3", "AssemblyLinearVelocity")
		if Dom.temNaN(v) then
			falha(`[SIMULADOR] NaN em AssemblyLinearVelocity de {Dom.caminho(no)}`)
		end
		raizVel(no).vel = v
		if no.d == no.dom.ws then
			no.dom.fis:acordar(no)
			if no.dom.aoVelocidade then
				no.dom.aoVelocidade(raizVel(no), v)
			end
		end
	end,
	AssemblyAngularVelocity = function(no, v)
		exigir(v, "Vector3", "AssemblyAngularVelocity")
		raizVel(no).giro = v
		if no.d == no.dom.ws then
			no.dom.fis:acordar(no)
		end
	end,
	BrickColor = function(no, v)
		if Dom.tipoDe(v) == "string" then
			v = roblox.BrickColor.new(v)
		end
		Dom.definir(no, "Color", exigir(v, "BrickColor", "BrickColor").Color)
	end,
}
for _, nome in { "Anchored", "CanCollide", "CanQuery", "CanTouch", "Massless" } do
	EB[nome] = flag(nome)
end
Classes.escrever.BasePart = EB
local function vivaNoMundo(no, api: string)
	if no.d ~= no.dom.ws then
		falha(`{api} can only be called on a part that is a descendant of Workspace`)
	end
end
local function donoDe(no, api: string)
	if not no.dom.servidor then
		falha(`Network Ownership API can only be called from the Server`)
	end
	vivaNoMundo(no, "Network Ownership API")
	local m = no.dom.fis:montagem(no)
	if m.ancorada then
		falha(`Network Ownership API cannot be called on Anchored parts or parts welded to Anchored parts. ({api} em {Dom.caminho(no)})`)
	end
	return m
end
Classes.metodos.BasePart = {
	GetMass = function(px)
		return massa(eu(px, "GetMass"))
	end,
	ApplyImpulse = function(px, j)
		local no = eu(px, "ApplyImpulse")
		if no.d == no.dom.ws then
			local m = no.dom.fis:montagem(no)
			if not m.ancorada then
				m.raiz.vel = velDe(m) + exigir(j, "Vector3", "ApplyImpulse") / m.massa
				no.dom.fis:acordar(no)
			end
		end
	end,
	ApplyImpulseAtPosition = function(px, j)
		Classes.metodos.BasePart.ApplyImpulse(px, j)
	end,
	ApplyAngularImpulse = function(px, j)
		local no = eu(px, "ApplyAngularImpulse")
		if no.d == no.dom.ws then
			local m = no.dom.fis:montagem(no)
			m.raiz.giro = (m.raiz.giro or ZERO) + exigir(j, "Vector3", "ApplyAngularImpulse") / (m.massa * 2)
			no.dom.fis:acordar(no)
		end
	end,
	SetNetworkOwner = function(px, jogador)
		local no = eu(px, "SetNetworkOwner")
		local m = donoDe(no, "SetNetworkOwner")
		if jogador ~= nil and not (noDe(jogador) and noDe(jogador).c.nome == "Player") then
			falha("SetNetworkOwner: argumento deve ser Player ou nil")
		end
		for _, p in m.partes do
			p.dono, p.donoManual = jogador, true
		end
	end,
	GetNetworkOwner = function(px)
		return donoDe(eu(px, "GetNetworkOwner"), "GetNetworkOwner").raiz.dono
	end,
	SetNetworkOwnershipAuto = function(px)
		for _, p in donoDe(eu(px, "SetNetworkOwnershipAuto"), "SetNetworkOwnershipAuto").partes do
			p.dono, p.donoManual = nil, nil
		end
	end,
	GetNetworkOwnershipAuto = function(px)
		return not donoDe(eu(px, "GetNetworkOwnershipAuto"), "GetNetworkOwnershipAuto").raiz.donoManual
	end,
	CanSetNetworkOwnership = function(px)
		local no = eu(px, "CanSetNetworkOwnership")
		if no.d ~= no.dom.ws then
			return false, "Part is not in Workspace"
		end
		local anc = no.dom.fis:montagem(no).ancorada
		return not anc, if anc then "Part is anchored" else nil
	end,
	GetTouchingParts = function(px)
		local no = eu(px, "GetTouchingParts")
		if no.d ~= no.dom.ws then
			return {}
		end
		local f, g, r = no.dom.fis, geo(no), {}
		f:perto(g[1] - g[16], g[3] - g[18], g[1] + g[16], g[3] + g[18], function(o)
			if o ~= no and o.m ~= no.m and o.v.CanCollide ~= false and sobrepoe(g, geo(o), 0) then
				table.insert(r, o.px)
			end
			return false
		end)
		return r
	end,
	GetConnectedParts = function(px)
		local no = eu(px, "GetConnectedParts")
		return if no.d == no.dom.ws then Dom.proxies(no.dom.fis:montagem(no).partes) else { px }
	end,
	GetJoints = function(px)
		local r = {}
		for j in eu(px, "GetJoints").juntas or {} do
			table.insert(r, j.px)
		end
		return r
	end,
	GetRootPart = function(px)
		return raizVel(eu(px, "GetRootPart")).px
	end,
	IsGrounded = function(px)
		local no = eu(px, "IsGrounded")
		return no.d == no.dom.ws and no.dom.fis:montagem(no).ancorada
	end,
	GetVelocityAtPosition = function(px)
		return raizVel(eu(px, "GetVelocityAtPosition")).vel or ZERO
	end,
	GetClosestPointOnSurface = function(px, p)
		local x, y, z = maisPerto(geo(eu(px, "GetClosestPointOnSurface")), p.X, p.Y, p.Z)
		return vec(x, y, z)
	end,
	CanCollideWith = function(px, outra)
		local a, b = eu(px, "CanCollideWith"), noDe(outra)
		return a.v.CanCollide ~= false and b.v.CanCollide ~= false and a.dom.fis:podemColidir(a, b)
	end,
	BreakJoints = function(px)
		for j in table.clone(eu(px, "BreakJoints").juntas or {}) do
			Dom.destruir(j)
		end
	end,
}

---------------------------------------------------------------- PVInstance / Model
local function partesDe(no, r)
	r = r or {}
	for _, f in no.f do
		if f.c.eh.BasePart then
			table.insert(r, f)
		end
		partesDe(f, r)
	end
	return r
end
Fisica.partesDe = partesDe
-- Caixa que envolve as peças, no referencial de `base`.
local function limites(partes, base)
	if #partes == 0 then
		return base, ZERO
	end
	local bx, by, bz, a, b, c, d, e, f, h, i, j = base:GetComponents()
	local x0, y0, z0, x1, y1, z1 = math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge
	for _, p in partes do
		local g = geo(p)
		local dx, dy, dz = g[1] - bx, g[2] - by, g[3] - bz
		local cx, cy, cz = dx * a + dy * d + dz * h, dx * b + dy * e + dz * i, dx * c + dy * f + dz * j
		local hx, hy, hz = g[13], g[14], g[15]
		local ex = abs(a * g[4] + d * g[7] + h * g[10]) * hx + abs(a * g[5] + d * g[8] + h * g[11]) * hy + abs(a * g[6] + d * g[9] + h * g[12]) * hz
		local ey = abs(b * g[4] + e * g[7] + i * g[10]) * hx + abs(b * g[5] + e * g[8] + i * g[11]) * hy + abs(b * g[6] + e * g[9] + i * g[12]) * hz
		local ez = abs(c * g[4] + f * g[7] + j * g[10]) * hx + abs(c * g[5] + f * g[8] + j * g[11]) * hy + abs(c * g[6] + f * g[9] + j * g[12]) * hz
		x0, y0, z0 = min(x0, cx - ex), min(y0, cy - ey), min(z0, cz - ez)
		x1, y1, z1 = max(x1, cx + ex), max(y1, cy + ey), max(z1, cz + ez)
	end
	return base * CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), vec(x1 - x0, y1 - y0, z1 - z0)
end
local function principal(no)
	local p = noDe(no.v.PrimaryPart)
	return p and Dom.ehDescendente(p, no) and p or nil
end
local function pivo(no)
	if no.c.eh.BasePart then
		return cfDe(no) * (no.v.PivotOffset or IDENT)
	end
	local p = principal(no)
	if p then
		return cfDe(p) * (p.v.PivotOffset or IDENT)
	end
	return no.v.WorldPivot or (limites(partesDe(no), IDENT))
end
Fisica.pivo = pivo
local function pivotar(no, cf)
	exigir(cf, "CFrame", "PivotTo")
	if Dom.temNaN(cf) then
		falha(`[SIMULADOR] NaN em PivotTo de {Dom.caminho(no)}`)
	end
	local f = no.dom.fis
	if no.c.eh.BasePart then
		f:mover(no, cf * (no.v.PivotOffset or IDENT):Inverse())
		return
	end
	local delta = cf * pivo(no):Inverse()
	local partes = partesDe(no)
	local montagens = {}
	for _, p in partes do
		f:gravar(p, delta * cfDe(p))
		if p.m then
			montagens[p.m] = true
		end
	end
	for m in montagens do
		-- o que está soldado de fora (caixa nas mãos, chapéu) acompanha a raiz
		if #m.partes > 1 then
			local raiz = cfDe(m.raiz)
			for _, p in m.partes do
				if p ~= m.raiz and not p.v.Anchored and not Dom.ehDescendente(p, no) then
					f:gravar(p, raiz * m.rel[p])
				end
			end
		end
		m.dormindo, m.parado = false, 0
	end
	if not principal(no) then
		no.v.WorldPivot = cf
	end
end
Classes.metodos.PVInstance = {
	GetPivot = function(px)
		return pivo(eu(px, "GetPivot"))
	end,
	PivotTo = function(px, cf)
		pivotar(eu(px, "PivotTo"), cf)
	end,
}
Classes.ler.Model = {
	PrimaryPart = function(no)
		local p = principal(no)
		return p and p.px or nil
	end,
	WorldPivot = pivo,
}
Classes.escrever.Model = {
	PrimaryPart = function(no, v)
		local p = noDe(v)
		if v ~= nil and not (p and p.c.eh.BasePart) then
			falha("Unable to assign property PrimaryPart. BasePart expected")
		elseif p and not Dom.ehDescendente(p, no) then
			falha(`PrimaryPart must be a descendant of the model ({Dom.caminho(no)})`)
		end
		Dom.definir(no, "PrimaryPart", v)
	end,
	WorldPivot = function(no, v)
		Dom.definir(no, "WorldPivot", exigir(v, "CFrame", "WorldPivot"))
	end,
}
Classes.metodos.Model = {
	GetBoundingBox = function(px)
		local no = eu(px, "GetBoundingBox")
		local p = principal(no)
		return limites(partesDe(no), if p then cfDe(p) else IDENT)
	end,
	GetExtentsSize = function(px)
		local no = eu(px, "GetExtentsSize")
		local p = principal(no)
		local _, s = limites(partesDe(no), if p then cfDe(p) else IDENT)
		return s
	end,
	MoveTo = function(px, pos)
		local no = eu(px, "MoveTo")
		pivotar(no, pivo(no).Rotation + exigir(pos, "Vector3", "MoveTo"))
	end,
	TranslateBy = function(px, d)
		local no = eu(px, "TranslateBy")
		pivotar(no, pivo(no) + exigir(d, "Vector3", "TranslateBy"))
	end,
	SetPrimaryPartCFrame = function(px, cf)
		pivotar(eu(px, "SetPrimaryPartCFrame"), cf)
	end,
	GetPrimaryPartCFrame = function(px)
		return pivo(eu(px, "GetPrimaryPartCFrame"))
	end,
	GetScale = function(px)
		return eu(px, "GetScale").escala or 1
	end,
	ScaleTo = function(px, alvo)
		local no = eu(px, "ScaleTo")
		if type(alvo) ~= "number" or alvo <= 0 or alvo ~= alvo then
			falha("ScaleTo: newScaleFactor must be greater than 0")
		end
		local k = alvo / (no.escala or 1)
		if k == 1 then
			return
		end
		no.escala = alvo
		local base = pivo(no)
		local f = no.dom.fis
		Dom.cadaDescendente(no, function(x)
			if x.c.eh.BasePart then
				local r = base:ToObjectSpace(cfDe(x))
				Dom.definir(x, "Size", tamDe(x) * k)
				f:gravar(x, base * (r.Rotation + r.Position * k))
				f:soltarMontagem(x)
			elseif x.c.eh.Attachment then
				local c = x.v.CFrame or IDENT
				Dom.definir(x, "CFrame", c.Rotation + c.Position * k)
			elseif x.c.eh.JointInstance then
				for _, n in { "C0", "C1" } do
					local c = x.v[n]
					if c then
						Dom.definir(x, n, c.Rotation + c.Position * k)
					end
				end
			elseif x.c.eh.Model then
				x.escala = (x.escala or 1) * k
			end
		end)
	end,
	BreakJoints = function(px)
		for _, p in partesDe(eu(px, "BreakJoints")) do
			for j in table.clone(p.juntas or {}) do
				Dom.destruir(j)
			end
		end
	end,
	AddPersistentPlayer = function() end,
}

---------------------------------------------------------------- Attachment, juntas e forças
local function cfMundo(no)
	local p = no.p
	local c = no.v.CFrame or IDENT
	return if p and p.c.eh.BasePart then cfDe(p) * c elseif p and p.c.eh.Attachment then cfMundo(p) * c else c
end
Classes.ler.Attachment = {
	Position = function(no)
		return cfDe(no).Position
	end,
	Orientation = function(no)
		return orientacao(cfDe(no))
	end,
	Rotation = function(no)
		return orientacao(cfDe(no))
	end,
	WorldCFrame = cfMundo,
	WorldPosition = function(no)
		return cfMundo(no).Position
	end,
	WorldOrientation = function(no)
		return orientacao(cfMundo(no))
	end,
	WorldAxis = function(no)
		return cfMundo(no).XVector
	end,
	WorldSecondaryAxis = function(no)
		return cfMundo(no).YVector
	end,
	Axis = function(no)
		return cfDe(no).XVector
	end,
	SecondaryAxis = function(no)
		return cfDe(no).YVector
	end,
}
local function gravarAtt(no, cf)
	if Dom.temNaN(cf) then
		falha(`[SIMULADOR] NaN em Attachment {Dom.caminho(no)}`)
	end
	Dom.definir(no, "CFrame", cf)
end
Classes.escrever.Attachment = {
	CFrame = function(no, v)
		gravarAtt(no, exigir(v, "CFrame", "CFrame"))
	end,
	Position = function(no, v)
		gravarAtt(no, cfDe(no).Rotation + exigir(v, "Vector3", "Position"))
	end,
	Orientation = function(no, v)
		gravarAtt(no, comEuler(cfDe(no), exigir(v, "Vector3", "Orientation")))
	end,
	WorldCFrame = function(no, v)
		gravarAtt(no, (no.p and no.p.c.eh.BasePart and cfDe(no.p) or IDENT):ToObjectSpace(exigir(v, "CFrame", "WorldCFrame")))
	end,
	WorldPosition = function(no, v)
		local base = no.p and no.p.c.eh.BasePart and cfDe(no.p) or IDENT
		gravarAtt(no, cfDe(no).Rotation + base:PointToObjectSpace(exigir(v, "Vector3", "WorldPosition")))
	end,
}
local function refJunta(nome, classe)
	return function(no, v)
		local p = noDe(v)
		if v ~= nil and not (p and p.c.eh[classe]) then
			falha(`Unable to assign property {nome}. {classe} expected, got {p and p.c.nome or Dom.tipoDe(v)}`)
		end
		if Dom.definir(no, nome, v) then
			no.dom.fis:atualizarJunta(no)
		end
	end
end
local function religar(nome, tipo)
	return function(no, v)
		if not Dom.definir(no, nome, exigir(v, tipo, nome)) then
			return
		end
		-- boneco animado por C0 a cada quadro: peça só decorativa (sem colisão, consulta nem toque) não é reposicionada
		if tipo == "CFrame" and no.ligadas and not interessa(no.ligadas[1]) and not interessa(no.ligadas[2]) then
			return
		end
		no.dom.fis:atualizarJunta(no)
	end
end
Classes.escrever.JointInstance = {
	Part0 = refJunta("Part0", "BasePart"), Part1 = refJunta("Part1", "BasePart"),
	C0 = religar("C0", "CFrame"), C1 = religar("C1", "CFrame"), Enabled = religar("Enabled", "boolean"),
}
Classes.escrever.Motor6D = {
	-- Pose de animação: local, não replica e não refaz a montagem a cada quadro.
	Transform = function(no, v)
		no.v.Transform = exigir(v, "CFrame", "Transform")
	end,
}
Classes.ler.JointInstance = {
	Active = function(no)
		return no.ligadas ~= nil
	end,
}
Classes.escrever.WeldConstraint = {
	Part0 = refJunta("Part0", "BasePart"), Part1 = refJunta("Part1", "BasePart"), Enabled = religar("Enabled", "boolean"),
}
Classes.escrever.Constraint = {
	Attachment0 = refJunta("Attachment0", "Attachment"), Attachment1 = refJunta("Attachment1", "Attachment"),
}

---------------------------------------------------------------- WorldRoot (Workspace)
local function params(v, tipo: string, n: number)
	if v ~= nil and Dom.tipoDe(v) ~= tipo then
		falha(`Argument {n} deve ser {tipo}, veio {Dom.tipoDe(v)}`)
	end
	return v
end
Classes.metodos.WorldRoot = {
	Raycast = function(px, origem, direcao, p)
		local no = eu(px, "Raycast")
		exigir(origem, "Vector3", "Raycast origem")
		exigir(direcao, "Vector3", "Raycast direção")
		if Dom.temNaN(origem) or Dom.temNaN(direcao) then
			falha("[SIMULADOR] NaN em Raycast")
		end
		return no.dom.fis:raio(origem, direcao, params(p, "RaycastParams", 3))
	end,
	Spherecast = function(px, origem, r, direcao, p)
		return eu(px, "Spherecast").dom.fis:raio(origem, direcao, params(p, "RaycastParams", 4), r)
	end,
	Blockcast = function(px, cf, tam, direcao, p)
		return eu(px, "Blockcast").dom.fis:raio(cf.Position, direcao, params(p, "RaycastParams", 4), tam.X / 2)
	end,
	GetPartBoundsInRadius = function(px, pos, r, p)
		local x, y, z = exigir(pos, "Vector3", "GetPartBoundsInRadius").X, pos.Y, pos.Z
		return eu(px, "GetPartBoundsInRadius").dom.fis:consultar(x - r, z - r, x + r, z + r, params(p, "OverlapParams", 3), function(g)
			local qx, qy, qz = maisPerto(g, x, y, z)
			return (qx - x) ^ 2 + (qy - y) ^ 2 + (qz - z) ^ 2 <= r * r
		end)
	end,
	GetPartBoundsInBox = function(px, cf, tam, p)
		local falsa = { v = { CFrame = exigir(cf, "CFrame", "GetPartBoundsInBox"), Size = exigir(tam, "Vector3", "GetPartBoundsInBox") } }
		local a = geo(falsa)
		return eu(px, "GetPartBoundsInBox").dom.fis:consultar(a[1] - a[16], a[3] - a[18], a[1] + a[16], a[3] + a[18], params(p, "OverlapParams", 3), function(g)
			return sobrepoe(a, g, 0)
		end)
	end,
	GetPartsInPart = function(px, parte, p)
		local no = noDe(parte)
		local a = geo(no)
		return eu(px, "GetPartsInPart").dom.fis:consultar(a[1] - a[16], a[3] - a[18], a[1] + a[16], a[3] + a[18], params(p, "OverlapParams", 2), function(g)
			return g ~= no.g and sobrepoe(a, g, 0)
		end)
	end,
	BulkMoveTo = function(px, partes, cfs)
		local f = eu(px, "BulkMoveTo").dom.fis
		for i, p in partes do
			f:mover(noDe(p), cfs[i])
		end
	end,
}
return Fisica
