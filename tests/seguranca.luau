--!nocheck
-- Segurança: o servidor diante de clientes mal-intencionados ou malucos. Tudo entra pelos remotes de verdade.
-- Uso: lune run tests/seguranca   (FILTRO=trecho roda só os testes com esse nome)
local roblox = require("@lune/roblox")
local Lugar = require("./motor/lugar")
local Mundo = require("./motor/mundo")
local Prova = require("./motor/prova")
local V3 = roblox.Vector3
local teste, igual, certo, limpo = Prova.teste, Prova.igual, Prova.certo, Prova.limpo
local Dom = Mundo.Dom
local NAN, INF = 0 / 0, math.huge

-- Mundo já no meio de um turno, com n jogadores carregados.
local function emTurno(n: number, opc)
	opc = opc or {}
	opc.molde, opc.dt = Lugar.molde(), 1 / 30
	local m = Mundo.novo(opc)
	local js = {}
	for i = 1, n do
		js[i] = m:entrar({ nome = "Jog" .. i, id = 100 + i })
	end
	local S = m:S()
	certo(
		m:avancar(60, function()
			return S.Estado.emTurno() and S.Perfil.get(js[n].px) and js[n].raiz
		end),
		"turno não começou"
	)
	m:avancar(0.5)
	return m, S, js
end
local function alvo(m, tipo: string, cond)
	for _, a in m.servidor.vm.env.game:GetService("CollectionService"):GetTagged("Interativo") do
		if a:GetAttribute("Tipo") == tipo and (not cond or cond(a)) then
			return a
		end
	end
	return nil
end
local function encostar(m, j, a)
	local cf, tam = a:GetBoundingBox()
	j:irPara(cf.Position + V3.new(0, 0, tam.Z / 2 + 3), cf.Position)
end
local function agir(m, j, a, acao: string, seg: number?)
	j:enviar("Interagir", a, acao)
	m:avancar(seg or 0.2)
end
local function carga(j): string
	return j.px:GetAttribute("Carga")
end
local function dar(m, j, c)
	m:noServidor(function(S)
		S.Carga.set(j.px, c)
	end)
end
local function moedas(S, j): number
	return S.Perfil.get(j.px).moedas
end
local CAIXA = { tipo = "caixa", produto = "arroz", qtd = 6 }

teste("lixo em todos os remotes, em todas as fases, sem nenhum erro", function()
	local m, S, js = emTurno(8)
	local env = m.servidor.vm.env
	local circular = {}
	for i = 1, 30 do
		circular = { circular, x = i }
	end
	local prateleira = alvo(m, "Prateleira")
	local LIXO = {
		false, true, 0, -1, 1.5, NAN, INF, -INF, 2 ^ 53, "", "comprar", "bipar", "sair", "soltar", "repor", "h_bone", "normal", string.rep("A", 5000), "\0\255", {}, { 1, 2, 3 }, { id = "h_bone" }, circular,
		V3.new(NAN, 0, 0), V3.new(INF, 0, 0), V3.new(0, 1, 0), roblox.CFrame.new(), roblox.Color3.new(), roblox.Enum.KeyCode.E, env.workspace, env.game, js[1].px, prateleira, "nil",
	}
	local PRIMEIROS = {
		Interagir = { prateleira, alvo(m, "Palete"), alvo(m, "Carrinho") or prateleira, alvo(m, "Registradora"), alvo(m, "Telefone"), alvo(m, "Armario") },
		Soltar = { V3.new(0, 0, -1), V3.new(0, 1, 0) }, Caixa = { "bipar", "produto", "troco", "sair" }, Carrinho = { "soltar", "turbo" },
		Loja = { "comprar", "equipar", "melhoria", "titulo" }, Votar = { "normal", "lotado" }, Pronto = {}, Tombo = { "poca" },
	}
	local Rede = m.servidor.vm:requerer(env.game:GetService("ReplicatedStorage").Shared.Rede)
	local fila = {}
	for nome in Rede.entrada do
		local primeiros = table.clone(PRIMEIROS[nome] or {})
		for _, x in LIXO do
			table.insert(primeiros, x)
		end
		for i, a in primeiros do
			-- os primeiros válidos cruzam com todo o lixo; lixo com lixo, só uma amostra
			for k, b in LIXO do
				if i <= #(PRIMEIROS[nome] or {}) or (i * 7 + k) % 9 == 0 then
					table.insert(fila, { nome, if a == "nil" then nil else a, if b == "nil" then nil else b })
				end
			end
		end
	end
	local vez, enviados = 0, 0
	local fases = {}
	while #fila > 0 do
		vez += 1
		local j = js[vez % #js + 1]
		fases[S.Estado.get("Fase")] = true
		if j.raiz and vez % 5 == 0 then -- varia lugar e mãos
			local a = ({ prateleira, alvo(m, "Palete"), alvo(m, "Registradora"), alvo(m, "Carrinho") or prateleira })[vez // 5 % 4 + 1]
			encostar(m, j, a)
			if vez % 15 == 0 and S.Estado.emTurno() then
				S.Carga.set(j.px, ({ CAIXA, { tipo = "item", produto = "leite" }, { tipo = "esfregao" }, { tipo = "galinha" }, false })[vez // 15 % 5 + 1] or nil)
			end
		end
		for _ = 1, 3 do
			local x = table.remove(fila)
			if x then
				j:enviar(x[1], x[2], x[3])
				enviados += 1
			end
		end
		m:avancar(0.12)
	end
	certo(enviados > 900, `só {enviados} mensagens`)
	certo(S.Interacao.rejeitados < enviados * 0.5, `limite de taxa engoliu {S.Interacao.rejeitados} de {enviados}: o teste não testou nada`)
	limpo(m)
	for _, j in js do
		local p = S.Perfil.get(j.px)
		certo(p.moedas == p.moedas and p.moedas >= 0 and p.moedas < 2000, `moedas estranhas: {p.moedas}`)
	end
end)
teste("Soltar com direção e força absurdas: caixa cai por perto ou fica na mão", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	j:irPara(V3.new(10, 0, 20))
	for _, d in { V3.new(NAN, 0, 0), V3.new(0, NAN, 1), V3.new(INF, 0, 0), V3.new(-INF, INF, 0), V3.new(1e30, 0, 0), V3.new(0, 0, 0), V3.new(0, 1e-9, 0), V3.new(0, 1, 0), V3.new(3, 4, 5), "norte", false } do
		for _, f in { 0, 1, -5, 1e9, INF, -INF, NAN, "1", false } do
			dar(m, j, CAIXA)
			j:enviar("Soltar", d, f)
			m:avancar(0.4)
			local caiu = alvo(m, "Caixa")
			if carga(j) == "" then
				certo(caiu, `a caixa evaporou com direção {d} e força {f}`)
				certo((caiu:GetPivot().Position - j:pos()).Magnitude < 60, `caixa foi parar em {caiu:GetPivot().Position}`)
			end
			if caiu then
				caiu:Destroy()
			end
		end
	end
	limpo(m)
end)
teste("distância: longe do alvo nada acontece", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	j:irPara(V3.new(60, 0, 100))
	for _, mao in { false, CAIXA, { tipo = "caixa", produto = "massa", qtd = 6 }, { tipo = "item", produto = "arroz" }, { tipo = "esfregao" }, { tipo = "galinha" } } do
		dar(m, j, mao or nil)
		local antes, m0 = carga(j), moedas(S, j)
		for _, a in m.servidor.vm.env.game:GetService("CollectionService"):GetTagged("Interativo") do
			if S.Interacao.distancia(j.px, a) > 14 and a.Parent then
				local Regras = m.servidor.vm:requerer(m.servidor.vm.env.game:GetService("ReplicatedStorage").Shared.Regras)
				local a1, a2 = Regras.resolver(a:GetAttribute("Tipo"), a:GetAttributes(), S.Carga.get(j.px), "Turno")
				for _, ac in { a1 or false, a2 or false } do
					if ac then
						agir(m, j, a, ac.id, 0.15)
						igual(carga(j), antes, `{a.Name}.{ac.id} funcionou de longe`)
					end
				end
			end
		end
		igual(moedas(S, j), m0)
	end
	limpo(m)
end)
teste("spam: 600 mensagens num instante rendem no máximo a rajada", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	local pal = alvo(m, "Palete", function(a)
		return not a:GetAttribute("Bloqueada")
	end)
	encostar(m, j, pal)
	local q = pal:GetAttribute("Estoque")
	for _ = 1, 300 do
		j:enviar("Interagir", pal, "pegarCaixa")
		j:enviar("Interagir", pal, "guardar")
	end
	m:avancar(0.3)
	certo(S.Interacao.rejeitados >= 580, `rejeitou só {S.Interacao.rejeitados}`)
	local mao = if carga(j) == "" then 0 else 1
	igual(pal:GetAttribute("Estoque") + mao, q, "caixa criada ou destruída no meio do spam")
	limpo(m)
end)
teste("ação fora da regra, da fase ou da mão é ignorada", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	local prat = alvo(m, "Prateleira", function(a)
		return a:GetAttribute("Produto") == "arroz"
	end)
	encostar(m, j, prat)
	local antes = prat:GetAttribute("Estoque")
	for _, ac in { "repor", "devolver", "segurar", "arrumar", "pancada", "operar", "inventada", "" } do
		agir(m, j, prat, ac)
	end
	igual(prat:GetAttribute("Estoque"), antes)
	dar(m, j, { tipo = "caixa", produto = "feijao", qtd = 6 })
	agir(m, j, prat, "repor", 0.5)
	igual(prat:GetAttribute("Estoque"), antes, "repôs feijão na prateleira de arroz")
	igual(carga(j), "caixa:feijao:6")
	-- prateleira cheia
	prat:SetAttribute("Estoque", prat:GetAttribute("Capacidade"))
	dar(m, j, CAIXA)
	agir(m, j, prat, "repor", 0.5)
	igual(carga(j), "caixa:arroz:6")
	-- alvo que existe mas não está no Workspace, sem tag, ou de outro tipo de instância
	local env = m.servidor.vm.env
	local falso = env.Instance.new("Model")
	falso:SetAttribute("Tipo", "Prateleira")
	falso.Parent = env.game:GetService("ReplicatedStorage")
	falso:AddTag("Interativo")
	agir(m, j, falso, "repor")
	agir(m, j, j.px, "repor")
	igual(carga(j), "caixa:arroz:6")
	-- morto não trabalha
	prat:SetAttribute("Estoque", 0)
	j.px.Character.Humanoid.Health = 0
	m:avancar(0.1)
	agir(m, j, prat, "repor", 0.3)
	igual(prat:GetAttribute("Estoque"), 0, "fantasma repôs a prateleira")
	-- fora do turno
	m:avancar(300, function()
		return not S.Estado.emTurno()
	end)
	m:avancar(1)
	igual(carga(j), "", "mãos vazias no fim do turno")
	encostar(m, j, prat)
	local q = prat:GetAttribute("Estoque")
	agir(m, j, prat, "pegarItem")
	igual(prat:GetAttribute("Estoque"), q)
	local m0 = moedas(S, j)
	igual(
		m:noServidor(function(S2)
			return S2.Economia.ganhar(j.px, 50, "x")
		end),
		0,
		"dinheiro de tarefa fora do turno"
	)
	igual(moedas(S, j), m0)
	limpo(m)
end)
teste("ação de segurar exige o tempo de segurar", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	local prat = alvo(m, "Prateleira", function(a)
		return a:GetAttribute("Produto") == "arroz"
	end)
	encostar(m, j, prat)
	m:noServidor(function(S2)
		certo(S2.Estoque.tremer("arroz", 30))
	end)
	agir(m, j, prat, "nada")
	S.Carga.set(j.px, nil)
	-- uma ação qualquer válida marca o relógio; segurar logo depois não vale
	local pal = alvo(m, "Palete", function(a)
		return a:GetAttribute("Produto") == "arroz"
	end)
	encostar(m, j, pal)
	agir(m, j, pal, "pegarCaixa", 0.1)
	igual(carga(j), "caixa:arroz:6")
	encostar(m, j, prat)
	agir(m, j, prat, "segurar", 0.1)
	certo(prat:GetAttribute("Tremendo"), "segurou instantaneamente")
	m:avancar(1.6)
	agir(m, j, prat, "segurar", 0.1)
	igual(prat:GetAttribute("Tremendo"), nil)
	limpo(m)
end)
teste("dois jogadores no mesmo instante: só um leva", function()
	local m, S, js = emTurno(2)
	local a, b = js[1], js[2]
	local function disputa(nome: string, criar, acao: string)
		local x = m:noServidor(criar)
		certo(x, "não criou " .. nome)
		m:avancar(1.5)
		dar(m, a, nil)
		dar(m, b, nil)
		local m0 = moedas(S, a) + moedas(S, b)
		a:irPara(x:GetPivot().Position + V3.new(2, 0, 0))
		b:irPara(x:GetPivot().Position + V3.new(-2, 0, 0))
		a:enviar("Interagir", x, acao)
		b:enviar("Interagir", x, acao)
		m:avancar(0.3)
		local levou = (if carga(a) ~= "" then 1 else 0) + (if carga(b) ~= "" then 1 else 0)
		return levou, moedas(S, a) + moedas(S, b) - m0, x
	end
	local n, _, cx = disputa("caixa", function(S2)
		return S2.Estoque.soltarCaixa("feijao", 6, roblox.CFrame.new(8, 3, 0))
	end, "pegar")
	igual(n, 1, "caixa duplicada ou sumida")
	igual(cx.Parent, nil)
	local _, pago = disputa("item solto", function(S2)
		return S2.Estoque.soltarItem("feijao", roblox.CFrame.new(8, 3, 0))
	end, "recolher")
	certo(pago > 0 and pago <= 3, `item recolhido pagou {pago}`)
	if S.Caos and S.Estado.emTurno() and m:noServidor(function(S2)
		return S2.Caos.soltarGalinha(V3.new(8, 3, 4))
	end) then
		igual((disputa("galinha", function(S2)
			return S2.Caos.soltarGalinha(V3.new(8, 1, 0))
		end, "pegar")), 1, "galinha duplicada")
	end
	-- último item da prateleira
	local prat = alvo(m, "Prateleira", function(p)
		return p:GetAttribute("Produto") == "arroz"
	end)
	dar(m, a, nil)
	dar(m, b, nil)
	encostar(m, a, prat)
	encostar(m, b, prat)
	prat:SetAttribute("Estoque", 1)
	a:enviar("Interagir", prat, "pegarItem")
	b:enviar("Interagir", prat, "pegarItem")
	m:avancar(0.3)
	igual((if carga(a) ~= "" then 1 else 0) + (if carga(b) ~= "" then 1 else 0), 1, "último item duplicado")
	igual(prat:GetAttribute("Estoque"), 0)
	limpo(m)
end)
teste("loja: sem saldo, inexistente, de outra categoria, repetida e simultânea", function()
	local m, S, js = emTurno(2)
	local a, b = js[1], js[2]
	local p = S.Perfil.get(a.px)
	igual(p.moedas, 100)
	local function loja(...)
		a:enviar("Loja", ...)
		m:avancar(0.4)
	end
	loja("comprar", "h_coroa")
	igual(p.moedas, 100, "comprou sem saldo")
	certo(not p.possui.h_coroa)
	igual(a:ultimo("Aviso").texto, "Moedas insuficientes")
	loja("comprar", "item_que_nao_existe")
	loja("equipar", "h_caixa")
	igual(p.equipado.chapeu, "h_nenhum", "equipou sem possuir")
	loja("titulo", "veterano")
	igual(p.titulo, "Estagiário")
	loja("titulo", "Lenda do Mercado")
	igual(p.titulo, "Estagiário")
	p.moedas = 1000
	a:enviar("Loja", "comprar", "h_bone")
	a:enviar("Loja", "comprar", "h_bone")
	a:enviar("Loja", "comprar", "h_bone")
	m:avancar(0.4)
	igual(p.moedas, 920, "cobrou mais de uma vez")
	igual(p.equipado.chapeu, "h_bone")
	-- melhorias coletivas: cofre só paga uma
	loja("melhoria", "piso")
	igual(S.Estado.melhoria("piso"), 0, "melhoria sem cofre")
	S.Estado.set("Cofre", 250)
	a:enviar("Loja", "melhoria", "piso")
	b:enviar("Loja", "melhoria", "piso")
	m:avancar(0.4)
	igual(S.Estado.melhoria("piso"), 1)
	igual(S.Estado.get("Cofre"), 50)
	S.Estado.set("Cofre", 1e6)
	loja("melhoria", "marketing")
	igual(S.Estado.melhoria("marketing"), 0, "melhoria acima do nível do mercado")
	for _ = 1, 5 do
		loja("melhoria", "piso")
	end
	igual(S.Estado.melhoria("piso"), 3, "teto da melhoria")
	igual(S.Estado.get("Cofre"), 1e6 - 600 - 1400)
	loja("melhoria", "inventada")
	limpo(m)
end)
teste("voto: só no intervalo, só modo liberado, um por pessoa", function()
	local m, S, js = emTurno(2)
	local a, b = js[1], js[2]
	a:enviar("Votar", "lotado")
	m:avancar(0.3)
	igual(S.Estado.get("Votos_lotado"), 0, "voto no meio do turno")
	m:avancar(400, function()
		return S.Estado.get("Fase") == "Intervalo"
	end)
	for _, v in { "apocalipse", "relogio", "inexistente", "lotado", "normal", "lotado" } do
		a:enviar("Votar", v)
		m:avancar(0.6)
	end
	igual(S.Estado.get("Votos_apocalipse"), 0, "modo de nível 3 no nível 1")
	igual(S.Estado.get("Votos_lotado"), 1)
	igual(S.Estado.get("Votos_normal"), 0)
	b:enviar("Votar", "lotado")
	m:avancar(0.2)
	igual(S.Estado.get("Votos_lotado"), 2)
	m:sair(b)
	m:avancar(0.2)
	igual(S.Estado.get("Votos_lotado"), 1, "voto de quem saiu")
	m:avancar(40, function()
		return S.Estado.emTurno()
	end)
	igual(S.Estado.get("Modo"), "lotado")
	limpo(m)
end)
-- Repete um ciclo que devolve tudo ao lugar: não pode render moeda.
local CICLOS = {
	["palete: pegar e guardar"] = function(m, j)
		local pal = alvo(m, "Palete", function(a) return a:GetAttribute("Produto") == "arroz" end)
		encostar(m, j, pal)
		agir(m, j, pal, "pegarCaixa")
		agir(m, j, pal, "guardar")
	end,
	["palete: pegar, largar, recolher e guardar"] = function(m, j)
		local pal = alvo(m, "Palete", function(a) return a:GetAttribute("Produto") == "arroz" end)
		encostar(m, j, pal)
		agir(m, j, pal, "pegarCaixa")
		j:enviar("Soltar", V3.new(0, 0, -1), 0)
		m:avancar(0.8)
		local cx = alvo(m, "Caixa")
		if cx then
			agir(m, j, cx, "pegar")
			agir(m, j, pal, "guardar")
		end
	end,
	["prateleira: pegar e devolver"] = function(m, j)
		local p = alvo(m, "Prateleira", function(a) return a:GetAttribute("Produto") == "arroz" end)
		encostar(m, j, p)
		agir(m, j, p, "pegarItem")
		agir(m, j, p, "devolver")
	end,
	["prateleira: pegar, largar e recolher"] = function(m, j)
		local p = alvo(m, "Prateleira", function(a) return a:GetAttribute("Produto") == "arroz" end)
		encostar(m, j, p)
		agir(m, j, p, "pegarItem")
		j:enviar("Soltar", V3.new(0, 0, -1), 0)
		m:avancar(0.8)
		for _ = 1, 3 do
			local x = alvo(m, "ItemSolto", function(a) return a:GetAttribute("Produto") == "arroz" end)
			if x then
				encostar(m, j, x)
				agir(m, j, x, "recolher")
			end
		end
	end,
	["prateleira: pegar, arremessar e recolher"] = function(m, j)
		local p = alvo(m, "Prateleira", function(a) return a:GetAttribute("Produto") == "arroz" end)
		encostar(m, j, p)
		agir(m, j, p, "pegarItem")
		j:enviar("Soltar", V3.new(0, 0.2, 1).Unit, 0.6)
		m:avancar(1.2)
		local x = alvo(m, "ItemSolto", function(a) return a:GetAttribute("Produto") == "arroz" end)
		if x then
			encostar(m, j, x)
			agir(m, j, x, "recolher")
		end
	end,
	["prateleira: pegar, tropeçar e recolher"] = function(m, j)
		local p = alvo(m, "Prateleira", function(a) return a:GetAttribute("Produto") == "arroz" end)
		encostar(m, j, p)
		agir(m, j, p, "pegarItem")
		j:enviar("Tombo", "poca")
		m:avancar(1)
		local x = alvo(m, "ItemSolto", function(a) return a:GetAttribute("Produto") == "arroz" end)
		if x then
			encostar(m, j, x)
			agir(m, j, x, "recolher")
		end
	end,
	["esfregão: pegar e guardar"] = function(m, j)
		local e = alvo(m, "Esfregoes")
		encostar(m, j, e)
		agir(m, j, e, "pegar")
		agir(m, j, e, "guardar")
	end,
	["caixa registradora: entrar e sair"] = function(m, j)
		local r = alvo(m, "Registradora", function(a) return not a:GetAttribute("Automatico") end)
		encostar(m, j, r)
		agir(m, j, r, "operar")
		j:enviar("Caixa", "sair")
		m:avancar(0.3)
	end,
	["carrinho: carregar, descarregar e guardar"] = function(m, j)
		local pal, c = alvo(m, "Palete", function(a) return a:GetAttribute("Produto") == "arroz" end), alvo(m, "Carrinho")
		if not c then
			return
		end
		encostar(m, j, pal)
		agir(m, j, pal, "pegarCaixa")
		encostar(m, j, c)
		agir(m, j, c, "carregar")
		agir(m, j, c, "descarregar")
		encostar(m, j, pal)
		agir(m, j, pal, "guardar")
	end,
}
for nome, ciclo in CICLOS do
	teste("não imprime dinheiro: " .. nome, function()
		local m, S, js = emTurno(1)
		local j = js[1]
		m:noServidor(function(S2) -- só o ciclo em teste: sem fregueses nem acontecimentos por perto
			for _, s in { "Clientes", "Caos", "Entregas" } do
				if S2[s] and S2[s].aoTerminarTurno then
					S2[s].aoTerminarTurno()
				end
			end
		end)
		local m0, passos = moedas(S, j), 0
		local function contar()
			passos += 1
		end
		j.px:GetAttributeChangedSignal("Carga"):Connect(contar)
		j.px:GetAttributeChangedSignal("Caixa"):Connect(contar)
		for _ = 1, 12 do
			ciclo(m, j)
		end
		if string.find(nome, "registradora") and not S.Caixas then
			return Prova.nota("pulado: ciclo do caixa (serviço Caixas ainda não existe)")
		end
		certo(passos >= 12, `o ciclo não rodou de verdade ({passos} mudanças)`)
		igual(moedas(S, j) - m0, 0, "moedas ganhas em 12 voltas do ciclo")
		limpo(m)
	end)
end
teste("tombo falso não rende nada além de estatística e respeita o limite", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	local m0 = moedas(S, j)
	for _ = 1, 200 do
		j:enviar("Tombo")
	end
	m:avancar(1)
	certo((S.Perfil.get(j.px).stats.tombos or 0) <= 5, "tombos demais")
	igual(moedas(S, j), m0)
	limpo(m)
end)
teste("caixa: resposta duplicada, adivinhação, intruso e fuga", function()
	local m, S, js = emTurno(2)
	if not S.Caixas then
		return Prova.nota("pulado: caixa (serviço Caixas ainda não existe)")
	end
	local a, b = js[1], js[2]
	local reg = alvo(m, "Registradora", function(r)
		return not r:GetAttribute("Automatico")
	end)
	local L = Lugar.dados("Layout")
	a:irPara(L.caixas[reg:GetAttribute("Id")].operador)
	b:irPara(L.caixas[reg:GetAttribute("Id")].operador)
	a:enviar("Interagir", reg, "operar")
	b:enviar("Interagir", reg, "operar")
	m:avancar(0.4)
	local donos = 0
	for _, j in js do
		donos += if j.px:GetAttribute("Caixa") then 1 else 0
	end
	igual(donos, 1, "dois operadores no mesmo caixa")
	local op, intruso = if a.px:GetAttribute("Caixa") then a else b, if a.px:GetAttribute("Caixa") then b else a
	-- espera um freguês chegar ao balcão
	certo(
		m:avancar(150, function()
			local e = op:ultimo("EstadoCaixa")
			return type(e) == "table" and e.fase ~= "espera"
		end),
		"nenhum cliente chegou ao caixa em 150 s"
	)
	local st, m0 = S.Perfil.get(op.px).stats, moedas(S, op)
	local e = op:ultimo("EstadoCaixa")
	local itens, cheio = #e.itens, 0
	for _, id in e.itens do
		cheio += Lugar.dados("Produtos").porId[id].preco
	end
	local vendas, vender = {}, S.Economia.vender
	S.Economia.vender = function(v)
		table.insert(vendas, v)
		return vender(v)
	end
	-- o intruso responde pelo caixa alheio
	for _ = 1, 5 do
		intruso:enviar("Caixa", "bipar")
		intruso:enviar("Caixa", "troco", 1)
	end
	m:avancar(0.5)
	igual(op:ultimo("EstadoCaixa").indice, e.indice, "intruso mexeu no caixa alheio")
	-- rajada de respostas, certas e erradas: cada item conta uma vez só e a venda entra uma vez só
	local fim = m.relogio.agora + 40
	while m.relogio.agora < fim and (st.clientesAtendidos or 0) == 0 do
		local x = op:ultimo("EstadoCaixa")
		certo(type(x) == "table", "o caixa fechou no meio do atendimento")
		if x.fase == "bipar" then
			for _ = 1, 6 do
				op:enviar("Caixa", "bipar")
			end
		elseif x.fase == "codigo" then
			for _, o in x.opcoes do
				op:enviar("Caixa", "produto", o)
				op:enviar("Caixa", "produto", o)
			end
		elseif x.fase == "troco" then
			for _, v in { 0, -1, 99, 1.5, NAN, "1", 1, 2, 3, 3, 2, 1 } do
				op:enviar("Caixa", "troco", v)
				m:avancar(0.2)
			end
		end
		m:avancar(0.4)
	end
	igual(st.clientesAtendidos, 1, "atendimentos contados para um freguês")
	igual(st.itensVendidos, itens, "itens vendidos")
	local boa = 0
	for _, v in vendas do
		certo(v > 0 and v == v and v < 2000, `venda absurda: {v}`)
		boa += if v >= cheio * 0.4 and v <= cheio * 3 then 1 else 0
	end
	certo(boa >= 1, `nenhuma venda compatível com a cesta de R$ {cheio}`)
	certo(moedas(S, op) - m0 < 60 + itens * 6, `ganhou {moedas(S, op) - m0} moedas numa venda de {itens} itens`)
	-- largar o posto andando para longe solta o caixa
	if op.px:GetAttribute("Caixa") then
		op:irPara(V3.new(30, 0, 60))
		m:avancar(4)
		igual(op.px:GetAttribute("Caixa"), nil, "opera o caixa do estacionamento")
	end
	limpo(m)
end)
teste("nada do servidor aceita posição absurda do personagem", function()
	local m, S, js = emTurno(1)
	local j = js[1]
	for _, p in { V3.new(1e6, 3, 0), V3.new(0, -400, 0), V3.new(0, 1e5, 0) } do
		local alvoNo = Dom.noDe(j.px.Character.HumanoidRootPart)
		m.servidor.fis:mover(alvoNo, roblox.CFrame.new(p))
		dar(m, j, CAIXA)
		j:enviar("Soltar", V3.new(0, 0, -1), 1)
		m:avancar(1)
		igual(carga(j), "")
	end
	limpo(m, { "posição absurda" })
end)
Prova.fim("segurança")
