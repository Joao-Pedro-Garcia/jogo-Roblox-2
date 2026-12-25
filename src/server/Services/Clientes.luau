-- Clientes: um laço só (8 Hz) leva todo mundo por uma máquina de estados. O servidor guarda a rota inteira e
-- publica um trecho reto por vez (De, Para, T0, Vel); cada cliente do jogo interpola e desenha o boneco.
-- Atributos além do contrato: Itens ("arroz,leite"), Quer (produto em falta), Gesto (dancar, foto, conversa,
-- panico, moonwalk), Olhar (ponto para onde olha parado).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Layout = require(RS.Shared.Layout)
local Config = require(RS.Shared.Config)
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local Pers = require(RS.Shared.Personalidades)
local Nav = require(script.Parent.Parent.Navegacao)
local S = require(script.Parent.Parent.Contexto)
local M = {}

local TIQUE = 0.125
local ANTECEDENCIA = 0.2 -- o trecho seguinte é publicado um pouco antes da curva, para compensar a rede
local MAX_FALAS = 7 -- balões ao mesmo tempo
local MAX_FILA = 10
local LIMITE = Config.CLIENTES_MAX + 8 -- folga para excursões e para quem já está indo embora
local REP = { otimo = 2, bom = 1, faltou = -2 }
local INDO = { saindo = true, bravo = true, fugindo = true } -- estados a caminho da rua
local POSTOS = { "f2", "f3", "c2", "c3", "t2", "t3" } -- onde o exigente empaca
local PASSEIO = { "f1", "f2", "f3", "f4", "c1", "c2", "c3", "c4", "t1", "t2", "t3", "t4" }

type C = {
	m: Model, tipo: string, p: Pers.Tipo, vel: number, lado: number, grupo: boolean?,
	estado: string, desde: number, limite: number, ate: number, travadas: number, -- `ate` = fim do passo atual
	antes: string?, pausaAte: number?, imune: number, pisouEm: number, -- tombos e pausas (dança, foto, susto)
	pac: number, pacVista: number, falaFim: number?, falaEm: number, arteEm: number, reacao: { em: number, ctx: string }?,
	lista: { string }, cesta: { string }, alvo: string?, vaga: number?, esperando: number?, decepcoes: number,
	rota: { Vector3 }, tempos: { number }, seg: number, velRota: number, depois: string?,
	fila: number?, naFila: boolean, lugar: number?, andaEm: number?, fechada: number?, olhaEm: number,
	pedido: string?, devolver: string?, devolverEm: string?, manias: { [string]: number }, vendido: boolean?,
}
local pasta: Folder
local todos: { C } = {}
local porModelo: { [Instance]: C } = {}
local filas: { { C } } = {}
local vagas: { [string]: { [number]: C } } = {}
local agenda: { { t: number, tipo: string, de: Vector3, lista: { string } } } = {} -- chegadas em grupo
local pocas: { { pos: Vector3, raio: number } } = {}
local turno = 0 -- muda a cada turno: o laço antigo percebe e para
local info: any
local inicio, proxima, galinhaEm, falando, apagado = 0, 0, 0, 0, false
local promo: { id: string, ate: number }?
local rng = Random.new()

local proximo, irFila, irEmbora, fugir -- chamam uma à outra em círculo

local function agora(): number
	return workspace:GetServerTimeNow()
end
local function entre(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local function chance(x: number): boolean
	return rng:NextNumber() < x
end
local function um(lista: { any }): any
	return lista[rng:NextInteger(1, #lista)]
end
local function efeito(nome: string, pos: Vector3?, dados: any?)
	Rede.remoto("Efeito"):FireAllClients(nome, pos, dados)
end
local function aviso(t)
	Rede.remoto("Aviso"):FireAllClients(t)
end
local function atributo(c: C, k: string, v: any)
	if c.m:GetAttribute(k) ~= v then
		c.m:SetAttribute(k, v)
	end
end
local function falar(c: C, contexto: string, forcar: boolean?, produto: string?)
	local t = agora()
	if not forcar and (t < c.falaEm or falando >= MAX_FALAS) then
		return
	end
	local texto = Pers.fala(c.tipo, contexto, produto and Produtos.porId[produto].nome)
	c.falaFim = t + 1.6 + #texto * 0.045
	c.falaEm = t + entre(8, 15)
	c.m:SetAttribute("Fala", texto)
end
M.falar = falar

-- ===== Movimento =====
local function posEm(c: C, t: number): Vector3
	local r, ts = c.rota, c.tempos
	for i = #r - 1, 1, -1 do
		if t >= ts[i] then
			return r[i]:Lerp(r[i + 1], math.min(1, (t - ts[i]) / (ts[i + 1] - ts[i])))
		end
	end
	return r[1]
end
local function publicar(c: C)
	local i = c.seg
	c.m:SetAttribute("De", c.rota[i])
	c.m:SetAttribute("Para", c.rota[i + 1] or c.rota[i])
	c.m:SetAttribute("Vel", c.velRota)
	c.m:SetAttribute("T0", c.tempos[i])
end
-- Chegada antecipada de propósito: a rota seguinte emenda na atual sem o cliente parar em cada esquina.
local function chegou(c: C, t: number): boolean
	return t + ANTECEDENCIA >= c.tempos[#c.tempos]
end
local function andar(c: C, pontos: { Vector3 }, vel: number)
	local t = agora()
	local fim = c.tempos[#c.tempos]
	if fim > t and fim <= t + ANTECEDENCIA then
		t = fim
	end
	local de = posEm(c, t)
	c.rota, c.tempos, c.seg, c.velRota = { de }, { t }, 1, vel
	atributo(c, "Olhar", nil)
	for _, p in pontos do
		local d = (p - de).Magnitude
		if d > 0.2 then
			t += d / vel
			table.insert(c.rota, p)
			table.insert(c.tempos, t)
			de = p
		end
	end
	publicar(c)
end
local function parar(c: C)
	local t = agora()
	c.rota, c.tempos, c.seg, c.velRota = { posEm(c, t) }, { t }, 1, 0
	publicar(c)
end
local function ritmo(c: C): number
	local v = c.vel
	if promo and agora() < promo.ate then
		v = math.max(v * 1.5, 12)
	end
	return if apagado then v * 0.65 else v
end
local function irPara(c: C, destino: Vector3, vel: number?)
	andar(c, Nav.rota(posEm(c, agora()), destino, c.lado), vel or ritmo(c))
end
local function duracao(c: C): number
	return c.tempos[#c.tempos] - agora()
end

-- ===== Estado, cesta, prateleiras =====
local function mudar(c: C, estado: string, limite: number)
	c.estado, c.desde, c.limite = estado, agora(), limite
	c.depois = nil
	atributo(c, "Estado", estado)
	atributo(c, "Gesto", nil)
end
local function gastar(c: C, dt: number, taxa: number)
	c.pac = math.max(0, c.pac - dt * taxa / c.p.paciencia * (if apagado then 1.3 else 1))
	if math.abs(c.pac - c.pacVista) >= 0.05 or (c.pac == 0 and c.pacVista > 0) then
		c.pacVista = c.pac
		c.m:SetAttribute("Paciencia", c.pac)
	end
end
-- Muda a paciência de uma vez: d > 0 acalma, d < 0 irrita.
local function humor(c: C, d: number)
	c.pac = math.clamp(c.pac + d, 0, 1)
	c.pacVista = c.pac
	c.m:SetAttribute("Paciencia", c.pac)
end
local function mostrarCesta(c: C)
	atributo(c, "Itens", table.concat(c.cesta, ","))
end
-- Um produto cai no chão perto de `p`.
local function cairItem(id: string, p: Vector3, forca: number)
	local a = entre(0, math.pi * 2)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	S.Estoque.soltarItem(id, CFrame.new(p + dir * 1.3 + Vector3.new(0, 4, 0)), dir * forca + Vector3.new(0, forca * 0.7, 0))
end
local function derrubar(c: C, n: number, forca: number)
	local p = posEm(c, agora())
	for _ = 1, math.min(n, #c.cesta) do
		cairItem(table.remove(c.cesta) :: string, p, forca)
	end
	mostrarCesta(c)
end
local function temProduto(id: string): boolean
	local pr = S.Estoque.prateleira(id)
	return S.Estoque.estoque(id) > 0 and not (pr and pr:GetAttribute("Desabada"))
end
local function liberados(): { string }
	local r = {}
	for _, p in Produtos.lista do
		if S.Estoque.liberado(p.id) then
			table.insert(r, p.id)
		end
	end
	return r
end
-- Prateleira com produto a até `raio` studs, para quem apronta de passagem.
local function prateleiraPerto(p: Vector3, raio: number): string?
	for id, pr in Layout.prateleiras do
		local d = p - pr.abordagem
		local ao = math.clamp(d:Dot(pr.ao), -5, 5)
		if (d - pr.ao * ao).Magnitude <= raio and S.Estoque.liberado(id) and temProduto(id) then
			return id
		end
	end
	return nil
end
local function soltarVaga(c: C)
	if c.vaga and c.alvo then
		vagas[c.alvo][c.vaga] = nil
	end
	c.vaga = nil
end
-- Lugar em frente à prateleira. Lotou, fica na segunda fileira, na ponta dos pés.
local function reservar(c: C, id: string): Vector3
	local pr = Layout.prateleiras[id]
	local n = math.floor(((if pr.ao.X ~= 0 then pr.tam.X else pr.tam.Z) / 2 - 1.8) / 2.7)
	local livres = {}
	for k = -n, n do
		if not vagas[id][k] then
			table.insert(livres, k)
		end
	end
	if #livres == 0 then
		return pr.abordagem + pr.ao * (entre(-n, n) * 2.7) + pr.face * 2.4
	end
	local k = um(livres)
	vagas[id][k], c.vaga = c, k
	return pr.abordagem + pr.ao * (k * 2.7)
end
local function irPrateleira(c: C, id: string)
	soltarVaga(c)
	c.alvo = id
	mudar(c, "andando", 0)
	irPara(c, reservar(c, id))
	c.limite = duracao(c) + 6
	if c.tipo == "maluco" and chance(0.35) then
		atributo(c, "Gesto", "moonwalk")
	end
end

-- ===== Filas =====
local function posLugar(id: number, lugar: number): Vector3
	if lugar <= #Layout.filaZ then
		return Layout.posFila(id, lugar)
	end
	return Vector3.new(Layout.caixas[id].faixaX + 3.2, 0, Layout.filaZ[13 - lugar] or 10) -- a fila dobra ao lado
end
local function sairDaFila(c: C)
	local i = c.fila and table.find(filas[c.fila], c)
	if i then
		table.remove(filas[c.fila :: number], i)
	end
	c.fila, c.naFila, c.lugar, c.andaEm, c.fechada = nil, false, nil, nil, nil
end
-- Tempo de espera aparente: a máquina é lenta e, no escuro, inútil.
local function nota(id: number, gente: number): number
	return gente * (if Layout.caixas[id].auto then (if apagado then 4 else 1.7) else 1)
end
local function melhorFila(c: C): (number?, number)
	local p = posEm(c, agora())
	local melhor, valor = nil, math.huge
	for _, cx in Layout.caixas do
		local n = #filas[cx.id]
		for _, o in todos do
			if o ~= c and o.fila == cx.id and not o.naFila then
				n += 1
			end
		end
		local v = nota(cx.id, n)
		if n < MAX_FILA and S.Caixas.aberto(cx.id) and v + math.abs(p.X - cx.faixaX) * 0.02 < valor then
			melhor, valor = cx.id, v
		end
	end
	return melhor, valor
end
function irFila(c: C)
	soltarVaga(c)
	sairDaFila(c)
	local id = melhorFila(c)
	mudar(c, "fila", 420)
	c.ate = agora() + 3
	if id then
		c.fila = id
		local fim = posLugar(id, #filas[id] + 1)
		local boca = Vector3.new(fim.X, 0, math.min(fim.Z, 20.5))
		local r = Nav.rota(posEm(c, agora()), boca, c.lado)
		table.insert(r, fim)
		andar(c, r, ritmo(c))
	end
end

-- ===== Saídas =====
local function remover(c: C)
	sairDaFila(c)
	soltarVaga(c)
	porModelo[c.m] = nil
	local i = table.find(todos, c)
	if i then
		table.remove(todos, i)
	end
	c.m:Destroy()
end
function irEmbora(c: C, estado: string)
	soltarVaga(c)
	sairDaFila(c)
	atributo(c, "Pedindo", nil)
	atributo(c, "Quer", nil)
	mudar(c, estado, 0)
	local rua = Layout.nos[if chance(0.7) then "ruaO" else "ruaL"]
	local vel = if estado == "fugindo" then 15.5 elseif estado == "bravo" then math.max(c.vel * 1.3, 9) else ritmo(c)
	irPara(c, rua + Vector3.new(0, 0, entre(-1, 1)), vel)
	c.limite = duracao(c) + 5
end
local function pausar(c: C, seg: number, gesto: string?)
	parar(c)
	c.pausaAte = agora() + seg
	atributo(c, "Gesto", gesto)
end
-- Perdeu a paciência: larga tudo no chão, xinga em nível de novela das seis e vai embora.
local function explodir(c: C)
	efeito("raiva", posEm(c, agora()))
	S.Economia.reputacao(-Config.PENALIDADE_REPUTACAO.clienteBravo)
	derrubar(c, #c.cesta, if c.tipo == "impaciente" then 14 else 7)
	soltarVaga(c)
	sairDaFila(c)
	atributo(c, "Pedindo", nil)
	atributo(c, "Quer", nil)
	mudar(c, "bravo", 10)
	humor(c, -1)
	pausar(c, 1.4)
	falar(c, "bravo", true)
end
function fugir(c: C)
	irEmbora(c, "fugindo")
	falar(c, "foge", true)
	efeito("alarme", posEm(c, agora()))
	aviso({ texto = "PEGA LADRÃO!", sub = `O ninja está levando {#c.cesta}x {Produtos.porId[c.cesta[1]].nome}`, cor = "caos", dur = 4, som = "alarme" })
end
-- Volta ao que fazia depois de um tombo, dança ou susto.
local function retomar(c: C)
	local e = c.estado
	if e == "fugindo" or e == "bravo" or e == "saindo" then
		irEmbora(c, e)
	elseif e == "fila" then
		if c.naFila then
			c.lugar = nil
		else
			irFila(c)
		end
	elseif e ~= "pedindo" and e ~= "perdido" then
		proximo(c)
	end
end
local function cair(c: C, seg: number): boolean
	local t = agora()
	if c.estado == "caido" or c.estado == "pagando" or t < c.imune then
		return false
	end
	c.antes, c.pausaAte = c.estado, nil
	parar(c)
	mudar(c, "caido", seg + 3)
	c.ate = t + seg * (1 - 0.2 * S.Estado.melhoria("piso"))
	c.imune = c.ate + 3
	humor(c, -0.08)
	derrubar(c, 1, 6)
	falar(c, "escorrega", true)
	efeito("poeira", posEm(c, t))
	return true
end

-- ===== Lista de compras e próximo passo =====
local function sortearLista(c: C)
	local libs = liberados()
	if #libs == 0 then
		return
	end
	local n = rng:NextInteger(c.p.itens[1], c.p.itens[2])
	if c.tipo == "ninja" then -- vai direto na prateleira mais cheia
		local melhor = libs[1]
		for _, id in libs do
			if S.Estoque.estoque(id) > S.Estoque.estoque(melhor) then
				melhor = id
			end
		end
		c.lista = table.create(n, melhor)
		return
	end
	local oferta = S.Estado.get("Promo")
	if table.find(libs, oferta) and chance(0.6) then
		table.insert(c.lista, oferta)
	end
	while #c.lista < n do
		local id = um(libs)
		for _ = 1, math.min(c.p.lote or 1, n - #c.lista) do
			table.insert(c.lista, id)
		end
	end
	if c.tipo == "exigente" then
		c.pedido = table.remove(c.lista)
	end
end
function proximo(c: C)
	soltarVaga(c)
	c.alvo, c.esperando = nil, nil
	atributo(c, "Quer", nil)
	if c.tipo == "ninja" and #c.cesta > 0 then
		return fugir(c)
	elseif c.devolver then
		if c.devolverEm == c.devolver and not c.manias.passeou then -- dá uma volta antes de se arrepender
			c.manias.passeou = 1
			mudar(c, "andando", 0)
			c.depois = "passear"
			irPara(c, Layout.nos[um(PASSEIO)])
			c.limite = duracao(c) + 6
			return
		end
		return irPrateleira(c, c.devolverEm :: string)
	elseif c.pedido and (#c.lista == 0 or chance(0.5)) then
		mudar(c, "andando", 0)
		c.depois = "pedir"
		irPara(c, Layout.nos[um(POSTOS)] + Vector3.new(entre(-1.5, 1.5), 0, entre(-1.5, 1.5)))
		c.limite = duracao(c) + 6
		return
	elseif #c.lista == 0 then
		if #c.cesta > 0 then
			return irFila(c)
		end
		irEmbora(c, "saindo")
		return falar(c, "nada", true)
	end
	local id = c.lista[1]
	if promo and agora() < promo.ate and table.find(c.lista, promo.id) then
		id = promo.id
	elseif c.tipo == "indeciso" then
		id = um(c.lista)
	elseif not c.grupo then
		local p, perto = posEm(c, agora()), math.huge
		for _, x in c.lista do
			local d = (Layout.prateleiras[x].abordagem - p).Magnitude
			if d < perto then
				id, perto = x, d
			end
		end
	end
	irPrateleira(c, id)
end

-- ===== Estados =====
local E: { [string]: (C, number, number) -> () } = {}
function E.entrando(c, t)
	if chegou(c, t) then
		falar(c, "entrada")
		proximo(c)
	end
end
function E.andando(c, t)
	if not chegou(c, t) then
		return falar(c, "papo")
	end
	if c.depois == "passear" then
		return proximo(c)
	elseif c.depois == "pedir" then
		if not temProduto(c.pedido :: string) then -- pede algo que exista, senão ninguém consegue entregar
			for _, id in liberados() do
				if temProduto(id) then
					c.pedido = id
				end
			end
		end
		mudar(c, "pedindo", 150)
		humor(c, 1)
		atributo(c, "Pedindo", c.pedido)
		return falar(c, "pedindo", true, c.pedido)
	end
	local pr = Layout.prateleiras[c.alvo :: string]
	mudar(c, "olhando", 60)
	atributo(c, "Olhar", posEm(c, t) - pr.face * 4)
	c.ate = t + entre(c.p.olhar[1], c.p.olhar[2])
end
function E.olhando(c, t, dt)
	if t < c.ate then
		return falar(c, "papo")
	end
	local id = c.alvo :: string
	if c.devolver then
		local d = c.devolver
		c.devolver, c.manias.passeou = nil, nil
		local i = table.find(c.cesta, d)
		if i then
			table.remove(c.cesta, i)
			mostrarCesta(c)
			if id == d then
				S.Estoque.por(d, 1)
			else
				cairItem(d, posEm(c, t), 1) -- arroz abandonado na frente do sorvete
			end
			falar(c, "devolve", true)
			if chance(0.6) then
				table.insert(c.lista, um(liberados()))
			end
		end
		return proximo(c)
	end
	if temProduto(id) then
		if c.esperando then
			falar(c, "chegou", true)
			atributo(c, "Quer", nil)
			c.esperando = nil
		end
		mudar(c, "pegando", 30)
		c.ate = t + c.p.pegar
		return
	end
	if not c.esperando then
		c.esperando = t
		atributo(c, "Quer", id)
		falar(c, "vazia", true, id)
	end
	gastar(c, dt, 0.5)
	if t - c.esperando > c.p.espera or c.pac <= 0 then
		for i = #c.lista, 1, -1 do
			if c.lista[i] == id then
				table.remove(c.lista, i)
			end
		end
		c.decepcoes += 1
		if c.tipo ~= "ninja" then
			S.Economia.reputacao(REP.faltou)
			if c.pac <= 0 or c.decepcoes >= 3 then
				return explodir(c)
			end
			falar(c, "desiste", true)
		end
		proximo(c)
	end
end
function E.pegando(c, t)
	if t < c.ate then
		return
	end
	local id = c.alvo :: string
	local i = table.find(c.lista, id)
	if not i then
		return proximo(c)
	end
	if not S.Estoque.tirar(id, 1) then -- levaram o último na cara dele
		mudar(c, "olhando", 60)
		c.ate = t
		return
	end
	table.remove(c.lista, i)
	table.insert(c.cesta, id)
	mostrarCesta(c)
	c.ate = t + c.p.pegar
	if c.tipo == "apressado" and chance(0.3) and S.Estoque.tirar(id, 1) then
		cairItem(id, posEm(c, t), 5)
	elseif c.tipo == "indeciso" and (c.manias.arrependeu or 0) < 2 and chance(0.55) then
		c.manias.arrependeu = (c.manias.arrependeu or 0) + 1
		c.devolver, c.devolverEm = id, if chance(0.4) then id else um(liberados())
		return proximo(c)
	end
	if not table.find(c.lista, id) then
		proximo(c)
	end
end
function E.pedindo(c, _, dt)
	gastar(c, dt, 1)
	falar(c, "pedindo", false, c.pedido)
	if c.pac <= 0 then
		explodir(c)
	end
end
function E.perdido(c, t)
	if t >= c.ate then
		falar(c, "acheiSo", true)
		return proximo(c)
	end
	falar(c, "perdido")
	if chegou(c, t) then
		irPara(c, Layout.nos[um(PASSEIO)], c.vel * 0.7)
	end
end
function E.fila(c, t, dt)
	if not c.fila then -- tudo lotado: espera onde está e tenta de novo
		gastar(c, dt, 0.5)
		if c.pac <= 0 then
			explodir(c)
		elseif t >= c.ate then
			irFila(c)
		end
		return
	end
	local id = c.fila :: number
	local f = filas[id]
	if not c.naFila then
		if not chegou(c, t) then
			return
		elseif not S.Caixas.aberto(id) or #f >= MAX_FILA then
			return irFila(c)
		end
		table.insert(f, c)
		c.naFila = true
	end
	local lugar = table.find(f, c) :: number
	if lugar ~= c.lugar then
		c.andaEm = t + (if c.lugar then entre(0.1, 0.5) else 0) -- cada um demora a notar que a fila andou
		c.lugar = lugar
	end
	if c.andaEm and t >= c.andaEm then
		c.andaEm = nil
		andar(c, { posLugar(id, lugar) }, math.max(ritmo(c), 5))
		atributo(c, "Olhar", if lugar > 1 then posLugar(id, lugar - 1) else Layout.caixas[id].operador)
	end
	gastar(c, dt, 1)
	falar(c, "fila")
	if c.pac <= 0 then
		return explodir(c)
	end
	if not S.Caixas.aberto(id) then
		c.fechada = c.fechada or t + entre(3, 6)
		if t > c.fechada :: number then
			irFila(c)
			falar(c, "caixaFechou", chance(0.5))
		end
		return
	end
	c.fechada = nil
	if lugar >= 3 and t >= c.olhaEm then
		c.olhaEm = t + entre(1, 2)
		local outra, valor = melhorFila(c)
		if outra and outra ~= id and valor + 1 < nota(id, lugar - 1) then
			irFila(c)
			falar(c, "caixaAbriu", chance(0.5))
		end
	end
end
function E.pagando(c, _, dt) -- quem conduz é o serviço Caixas
	gastar(c, dt, 0.3)
	if c.pac <= 0 then
		explodir(c)
	end
end
function E.caido(c, t)
	if t >= c.ate then
		mudar(c, c.antes :: string, if c.antes == "fila" then 420 else 90)
		retomar(c)
	end
end
function E.saindo(c, t)
	if chegou(c, t) then
		if c.estado == "fugindo" and #c.cesta > 0 then
			S.Economia.reputacao(-Config.PENALIDADE_REPUTACAO.roubo)
			aviso({ texto = "O ninja escapou...", sub = `Lá se vão {#c.cesta}x {Produtos.porId[c.cesta[1]].nome}. E a nossa reputação.`, cor = "ruim", dur = 4 })
		end
		remover(c)
	elseif c.estado == "fugindo" then
		falar(c, "foge")
	end
end
E.bravo, E.fugindo = E.saindo, E.saindo

-- ===== Artes: o que cada personalidade apronta de tempos em tempos =====
local LIVRE = { entrando = true, andando = true, olhando = true, pegando = true } -- dá para interromper
local function distancia(a: C, b: C, t: number): number
	return (posEm(a, t) - posEm(b, t)).Magnitude
end
local ARTE: { [string]: (C, number) -> () } = {}
function ARTE.apressado(c, t)
	if chegou(c, t) or t < c.imune then
		return
	end
	for _, o in todos do
		if o ~= c and o.estado ~= "caido" and o.estado ~= "pagando" and not o.pausaAte and distancia(c, o, t) < 2.2 then
			falar(c, "tromba", true)
			falar(o, "tromba", true)
			derrubar(c, 1, 9)
			efeito("batida", posEm(c, t), { forca = 0.3 })
			c.imune = t + 5
			if not chance(0.4) or not cair(o, 1.3) then
				humor(o, -0.06)
			end
			return
		end
	end
end
function ARTE.indeciso(c)
	if c.estado == "fila" and c.naFila and (c.lugar or 1) >= 2 and not c.manias.esqueceu and chance(0.4) then
		c.manias.esqueceu = 1
		sairDaFila(c)
		table.insert(c.lista, um(liberados()))
		proximo(c)
		falar(c, "esqueci", true)
	end
end
function ARTE.impaciente(c)
	local lugar = c.lugar
	if c.estado ~= "fila" or not lugar or lugar < 3 or c.pac > 0.75 then
		return
	end
	local f = filas[c.fila :: number]
	local o = f[lugar - 1]
	if o.tipo ~= "impaciente" and o.tipo ~= "vovo" then -- da vovó ninguém tem coragem
		f[lugar - 1], f[lugar] = c, o
		falar(c, "fura", true)
		falar(o, "furado", true)
		humor(o, -0.12)
	end
end
function ARTE.comprador(c, t)
	local id = LIVRE[c.estado] and #c.cesta + #c.lista < 9 and prateleiraPerto(posEm(c, t), 2)
	if id and S.Estoque.tirar(id, 1) then
		table.insert(c.cesta, id)
		mostrarCesta(c)
		falar(c, "maisum", true)
	end
end
function ARTE.distraido(c, t)
	if not LIVRE[c.estado] then
		return
	end
	local p = posEm(c, t)
	local id = prateleiraPerto(p, 3)
	if id and chance(0.5) and S.Estoque.tirar(id, 1) then
		cairItem(id, p, 3)
		falar(c, "derruba", true)
	elseif (c.manias.derramou or 0) < 2 and p.Z < Layout.interior.z1 - 4 and chance(0.55) then
		c.manias.derramou = (c.manias.derramou or 0) + 1
		c.pisouEm = t + 3 -- a primeira vítima não é ele
		if S.Limpeza and S.Limpeza.criarPoca(p, Produtos.porId.refri.cor, entre(1.6, 2.3)) then
			falar(c, "derrama", true)
		end
	elseif c.estado == "andando" and not c.manias.perdeu then
		c.manias.perdeu = 1
		soltarVaga(c)
		mudar(c, "perdido", 60)
		c.ate = t + entre(20, 28)
		falar(c, "perdido", true)
	end
end
function ARTE.maluco(c, t)
	if not LIVRE[c.estado] and not c.naFila then
		return
	end
	pausar(c, 3.6, "dancar")
	falar(c, "danca", true)
	for _, o in todos do -- dança pega; e quem dança não reclama da fila
		local pode = LIVRE[o.estado] or (o.estado == "fila" and o.naFila)
		if o ~= c and pode and not o.pausaAte and o.tipo ~= "ninja" and distancia(c, o, t) < 9 and chance(0.6) then
			pausar(o, entre(2.6, 3.4), "dancar")
			humor(o, 0.18)
			falar(o, "danca")
		end
	end
end
function ARTE.vovo(c, t)
	for _, o in todos do
		local pode = LIVRE[o.estado] or (o.estado == "fila" and o.naFila)
		if o ~= c and pode and not o.pausaAte and o.tipo ~= "vovo" and o.tipo ~= "ninja" and distancia(c, o, t) < 6 then
			if LIVRE[c.estado] and LIVRE[o.estado] then
				local seg = entre(3.4, 4.6)
				pausar(c, seg, "conversa")
				pausar(o, seg, "conversa")
				atributo(c, "Olhar", posEm(o, t))
				atributo(o, "Olhar", posEm(c, t))
			elseif not c.naFila then
				return
			end
			falar(c, "conversa", true)
			o.reacao = { em = t + 1.6, ctx = "aham" }
			return
		end
	end
end
function ARTE.turista(c, t)
	if not LIVRE[c.estado] then
		return
	end
	if c.estado == "andando" and not c.grupo and not c.manias.perdeu and chance(0.4) then
		c.manias.perdeu = 1
		soltarVaga(c)
		mudar(c, "perdido", 60)
		c.ate = t + entre(20, 28)
		return falar(c, "perdido", true)
	end
	pausar(c, 1.7, "foto")
	falar(c, "foto", chance(0.4))
end
function ARTE.ninja(c)
	if LIVRE[c.estado] then
		falar(c, "papo", true)
	end
end

-- ===== Mundo em volta: poças, apagão, galinhas =====
local function ambiente(t: number)
	table.clear(pocas)
	if S.Limpeza then
		for _, x in S.Limpeza.pocas() do
			local p = S.Interacao.posicao(x)
			if p then
				table.insert(pocas, { pos = p, raio = x:GetAttribute("Raio") or 2 })
			end
		end
	end
	local escuro = S.Estado.get("Apagao") == true
	if escuro ~= apagado then
		apagado = escuro
		for _, c in todos do
			if chance(0.7) then
				c.reacao = { em = t + entre(0.1, 1.8), ctx = if escuro then "apagao" else "luz" }
			end
		end
	end
	local soltos = workspace:FindFirstChild("Soltos")
	if t < galinhaEm or not soltos then
		return
	end
	galinhaEm = t + 1
	for _, x in soltos:GetChildren() do
		local p = if x:GetAttribute("Tipo") == "Galinha" then S.Interacao.posicao(x) else nil
		if p then
			for _, c in todos do
				if t >= (c.manias.galinha or 0) and (posEm(c, t) - p).Magnitude < 7 then
					c.manias.galinha = t + 18
					falar(c, "galinha", true)
					if LIVRE[c.estado] and not c.pausaAte and c.tipo ~= "vovo" and chance(0.35) then
						pausar(c, 1.2, "panico")
					end
					break
				end
			end
		end
	end
end
local function pisar(c: C, t: number)
	if #pocas == 0 or t < c.pisouEm or chegou(c, t) then
		return
	end
	local p = posEm(c, t)
	for _, po in pocas do
		if (Vector3.new(po.pos.X, 0, po.pos.Z) - p).Magnitude < po.raio * 0.85 then
			c.pisouEm = t + 5
			if not chance(c.p.escorrega) or not cair(c, entre(1.6, 2.4)) then
				falar(c, "quase")
			end
			return
		end
	end
end

-- ===== Laço =====
local function passo(c: C, t: number, dt: number)
	local curva = false
	while c.seg < #c.rota - 1 and t + ANTECEDENCIA >= c.tempos[c.seg + 1] do
		c.seg += 1
		curva = true
	end
	if curva then
		publicar(c)
	end
	if c.falaFim and t >= c.falaFim then
		c.falaFim = nil
		c.m:SetAttribute("Fala", "")
	end
	if c.reacao and t >= c.reacao.em then
		falar(c, c.reacao.ctx, true)
		c.reacao = nil
	end
	if c.pausaAte then
		if t >= c.pausaAte then
			c.pausaAte = nil
			atributo(c, "Gesto", nil)
			retomar(c)
		end
		return
	end
	-- Vigia: nenhum estado dura para sempre.
	if t - c.desde > c.limite then
		if INDO[c.estado] then
			return remover(c)
		elseif c.estado == "fila" or c.estado == "pagando" or c.travadas >= 2 then
			return explodir(c)
		end
		c.travadas += 1
		return proximo(c)
	end
	pisar(c, t)
	if t >= c.arteEm and c.estado ~= "caido" and not INDO[c.estado] then
		c.arteEm = t + entre(c.p.arte[1], c.p.arte[2])
		local arte = ARTE[c.tipo]
		if arte then
			arte(c, t)
		end
	end
	if not c.pausaAte then
		E[c.estado](c, t, dt)
	end
end
local function sortearTipo(): string
	local total = 0
	for _, p in Pers.tipos do
		total += p.peso
	end
	local ultimo = todos[#todos]
	local r = rng:NextNumber() * total
	for id, p in Pers.tipos do
		r -= p.peso
		if r <= 0 and p.peso > 0 and not (ultimo and ultimo.tipo == id and chance(0.7)) then
			return id
		end
	end
	return "comprador"
end
local function novo(tipo: string, de: Vector3, lista: { string }?): Model?
	if #todos >= LIMITE then
		return nil
	end
	local p = Pers.tipos[tipo]
	local t = agora()
	local escala = (if info.mod == "gigantes" then 1.45 elseif info.mod == "mini" then 0.55 else 1) * entre(0.94, 1.06)
	local m = Instance.new("Model")
	m.Name = "Cliente"
	local raiz = Instance.new("Part")
	raiz.Name = "Raiz"
	raiz.Size = Vector3.new(2.2, 5.4, 2.2) * escala
	raiz.PivotOffset = CFrame.new(0, -raiz.Size.Y / 2, 0)
	raiz.CFrame = CFrame.new(de + Vector3.new(0, raiz.Size.Y / 2, 0))
	raiz.Anchored = true
	raiz.CanCollide = false
	raiz.CanTouch = false
	raiz.CanQuery = false
	raiz.CastShadow = false
	raiz.Transparency = 1
	raiz.Parent = m
	m.PrimaryPart = raiz
	for k, v in { Tipo = "Cliente", Visual = tipo, Semente = rng:NextInteger(1, 1e6), Escala = escala, Paciencia = 1, Fala = "", Itens = "" } do
		m:SetAttribute(k, v)
	end
	local c: C = {
		m = m, tipo = tipo, p = p, vel = p.vel * entre(0.92, 1.08), lado = entre(-1.2, 1.2), grupo = lista ~= nil,
		estado = "entrando", desde = t, limite = 0, ate = 0, travadas = 0, imune = 0, pisouEm = 0,
		pac = 1, pacVista = 1, falaEm = t + entre(3, 9), arteEm = t + entre(p.arte[1], p.arte[2]) + 5,
		lista = if lista then table.clone(lista) else {}, cesta = {}, decepcoes = 0,
		rota = { de }, tempos = { t }, seg = 1, velRota = 0, naFila = false, olhaEm = 0, manias = {},
	}
	if not lista then
		sortearLista(c)
	end
	mudar(c, "entrando", 0)
	irPara(c, Layout.nos.dentro + Vector3.new(c.lado, 0, 0))
	c.limite = duracao(c) + 6
	table.insert(todos, c)
	porModelo[m] = c
	CollectionService:AddTag(m, "Interativo")
	m.Parent = pasta
	return m
end
local function chegadas(t: number)
	for i = #agenda, 1, -1 do
		local a = agenda[i]
		if t >= a.t then
			table.remove(agenda, i)
			novo(a.tipo, a.de, a.lista)
		end
	end
	if t < proxima or S.Estado.get("FimEm") - t < 15 then -- quem chega no fim não teria tempo de comprar
		return
	end
	local alvo = Config.CLIENTES_BASE + Config.CLIENTES_POR_JOGADOR * (#Players:GetPlayers() - 1)
	alvo = math.clamp(math.floor(alvo * info.modo.clientes + 0.5), 3, Config.CLIENTES_MAX)
	local ativos = 0
	for _, c in todos do
		if not INDO[c.estado] then
			ativos += 1
		end
	end
	if ativos >= alvo then
		proxima = t + 0.5
		return
	end
	M.criar()
	proxima = t + 44 / alvo * entre(0.6, 1.3) * (if t < inicio + 9 then 0.35 elseif promo and t < promo.ate then 0.6 else 1)
end
local function laco(meu: number)
	local ant = agora()
	while true do
		task.wait(TIQUE)
		if turno ~= meu then
			return
		end
		local t = agora()
		local dt = math.min(t - ant, 0.5)
		ant = t
		chegadas(t)
		ambiente(t)
		falando = 0
		for _, c in todos do
			falando += if c.falaFim then 1 else 0
		end
		for _, c in table.clone(todos) do
			if porModelo[c.m] then
				local ok, e = pcall(passo, c, t, dt)
				if not ok then
					warn(`[Clientes] {c.tipo} em "{c.estado}": {e}`)
					remover(c)
				end
			end
		end
		S.Estado.set("Clientes", #todos)
	end
end

-- ===== API =====
function M.criar(tipo: string?): Model?
	if not S.Estado.emTurno() or not info then
		return nil
	end
	return novo(if tipo and Pers.tipos[tipo] then tipo else sortearTipo(), um(Layout.spawnClientes) + Vector3.new(0, 0, entre(-1, 1)))
end
function M.ladrao(): Model?
	return M.criar("ninja")
end
-- Ônibus de turistas: todos com o mesmo roteiro, um atrás do outro.
function M.excursao(n: number)
	local libs = liberados()
	if not S.Estado.emTurno() or #libs == 0 then
		return
	end
	local roteiro = { um(libs), um(libs) }
	local de = um(Layout.spawnClientes)
	for i = 1, n do
		table.insert(agenda, { t = agora() + i * 0.7, tipo = "turista", de = de, lista = roteiro })
	end
end
-- Por `seg` segundos todo mundo larga o que faz e corre atrás de `produto`.
function M.correria(produto: string, seg: number)
	if not Layout.prateleiras[produto] or not S.Estoque.liberado(produto) then
		return
	end
	local t = agora()
	promo = { id = produto, ate = t + seg }
	for _, c in table.clone(todos) do
		if LIVRE[c.estado] and not c.grupo and c.tipo ~= "ninja" and #c.cesta + #c.lista < 9 then
			for _ = 1, rng:NextInteger(1, 2) do
				table.insert(c.lista, produto)
			end
			if c.estado ~= "entrando" and not c.pausaAte and not c.devolver then
				proximo(c)
			end
			falar(c, "correria", chance(0.5), produto)
		end
	end
end
function M.posicaoDe(m: Instance): Vector3?
	local c = porModelo[m]
	return if c then posEm(c, agora()) else nil
end
function M.contar(): number
	return #todos
end
local function modelos(lista: { C }): { Model }
	local r = {}
	for _, c in lista do
		table.insert(r, c.m)
	end
	return r
end
function M.lista(): { Model }
	return modelos(todos)
end
function M.fila(caixa: number): { Model }
	return modelos(filas[caixa] or {})
end
-- Derruba quem estiver a até `raio` de `pos`. Devolve quantos caíram.
function M.escorregarPerto(pos: Vector3, raio: number): number
	local t, n = agora(), 0
	for _, c in table.clone(todos) do
		if (posEm(c, t) - Vector3.new(pos.X, 0, pos.Z)).Magnitude <= raio and cair(c, entre(1.4, 2.2)) then
			n += 1
		end
	end
	return n
end
-- Todo mundo a até `raio` corre para longe de `pos` aos berros.
function M.assustar(pos: Vector3, raio: number)
	local t = agora()
	for _, c in table.clone(todos) do
		local p = posEm(c, t)
		local d = Vector3.new(p.X - pos.X, 0, p.Z - pos.Z)
		if d.Magnitude <= raio and not c.pausaAte and c.estado ~= "caido" and c.estado ~= "pagando" and c.estado ~= "fugindo" then
			if chance(0.35) then
				derrubar(c, 1, 8)
			end
			local dir = if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis
			for _, giro in { 0, 0.9, -0.9, 1.8, -1.8 } do
				local alvo = p + CFrame.Angles(0, giro, 0):VectorToWorldSpace(dir) * 9
				if not Nav.ocupado(alvo) and Nav.livre(p, alvo) then
					andar(c, { alvo }, 16)
					break
				end
			end
			c.pausaAte = t + 1.3
			atributo(c, "Gesto", "panico")
			falar(c, "susto", chance(0.5))
		end
	end
end
function M.devolverNoChao(m: Instance)
	local c = porModelo[m]
	if c then
		derrubar(c, #c.cesta, 7)
	end
end
-- Atendimento encerrado: satisfacao 0..1 vira reputação. Chamar de novo não faz nada.
function M.concluir(m: Instance, satisfacao: number)
	local c = porModelo[m]
	if not c or INDO[c.estado] then
		return
	end
	S.Economia.reputacao(if satisfacao >= 0.8 then REP.otimo elseif satisfacao >= 0.4 then REP.bom else 0)
	if satisfacao >= 0.8 then
		efeito("coracao", posEm(c, agora()))
	end
	c.pausaAte = nil
	irEmbora(c, "saindo")
	falar(c, "pago", true)
end

-- ===== Uso do serviço Caixas (registros internos) =====
-- Quem está parado no lugar 1, pronto para passar as compras.
function M.primeiro(caixa: number): C?
	local c = filas[caixa][1]
	if c and c.lugar == 1 and not c.andaEm and not c.pausaAte and (c.estado == "fila" or c.estado == "pagando") and agora() >= c.tempos[#c.tempos] then
		return c
	end
	return nil
end
-- atendendo = true: começou a passar as compras; false: o caixa parou no meio e ele volta a esperar.
function M.atender(c: C, atendendo: boolean)
	if porModelo[c.m] and not INDO[c.estado] then
		mudar(c, if atendendo then "pagando" else "fila", if atendendo then 150 else 420)
	end
end
M.humor = humor

local function interagir(p: Player, alvo: Instance, acao: string)
	local c = porModelo[alvo]
	if not c then
		return
	end
	local pos = posEm(c, agora())
	if acao == "agarrar" then
		derrubar(c, #c.cesta, 10)
		parar(c)
		mudar(c, "caido", 6)
		c.antes, c.ate, c.pausaAte = "saindo", agora() + 2.2, nil
		falar(c, "preso", true)
		efeito("pancada", pos)
		S.Rodada.stat(p, "ladroes", 1)
		S.Economia.ganhar(p, Config.RECOMPENSA.ladrao, "ladrao", pos)
		aviso({ texto = "Ninja capturado!", sub = `{p.DisplayName} agarrou o ladrão pelo alho-poró`, cor = "bom", dur = 4 })
		return
	end
	local premio = Config.RECOMPENSA.ajudar
	if acao == "entregar" then -- Regras já conferiu que o item na mão é o pedido
		S.Carga.set(p, nil)
		table.insert(c.cesta, c.pedido :: string)
		mostrarCesta(c)
		premio += math.floor(Produtos.porId[c.pedido].preco * 0.5)
		c.pedido = nil
		atributo(c, "Pedindo", nil)
	end
	humor(c, 1)
	c.pausaAte = nil
	proximo(c)
	falar(c, if acao == "entregar" then "entregue" else "ajudado", true)
	efeito("coracao", pos)
	S.Rodada.stat(p, "ajudas", 1)
	S.Economia.reputacao(REP.bom)
	S.Economia.ganhar(p, premio, "ajudar", pos)
end
function M.iniciar()
	pasta = Instance.new("Folder")
	pasta.Name = "Clientes"
	pasta.Parent = workspace
	M.aoTerminarTurno() -- filas e vagas vazias
	S.Interacao.registrar("Cliente", interagir)
end
function M.aoTerminarTurno()
	turno += 1
	for _, c in table.clone(todos) do
		remover(c)
	end
	table.clear(agenda)
	for i in Layout.caixas do
		filas[i] = {}
	end
	for id in Layout.prateleiras do
		vagas[id] = {}
	end
	promo, apagado = nil, false
	S.Estado.set("Clientes", 0)
end
function M.aoIniciarTurno(i)
	M.aoTerminarTurno()
	info = i
	inicio = agora()
	proxima = inicio + 0.8
	task.spawn(laco, turno)
end
return M
