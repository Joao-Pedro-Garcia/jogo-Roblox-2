--!nocheck
-- Integração: o jogo inteiro rodando no simulador com bots que jogam só pelos remotes.
-- Uso: lune run tests/integracao [parte]   sem argumento: tudo, menos economia. Partes: mapa, turno, turnos (vazamento e
-- entrada tardia), caos (acontecimentos ignorados), reacao (acontecimentos com equipe), saidas, carrinho, interface (jogar por
-- teclado/toque), teclado e celular (cliente completo com macaco nos botões), vazamento (cliente), economia [sementes].
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Bot = require("./motor/bots")
local Lugar = require("./motor/lugar")
local Mundo = require("./motor/mundo")
local Prova = require("./motor/prova")
local V3, Enum = roblox.Vector3, roblox.Enum
local teste, igual, certo, limpo = Prova.teste, Prova.igual, Prova.certo, Prova.limpo
local Dom = Mundo.Dom
local parte = process.args[1]
local PAPEIS = { "caixa", "repositor", "apoio", "coringa" }

local function novo(opc)
	opc = opc or {}
	opc.molde, opc.dt = Lugar.molde(), opc.dt or 1 / 30
	return Mundo.novo(opc)
end
local function comBots(m, n: number, opc)
	local bots = {}
	for i = 1, n do
		local o = table.clone(opc or {})
		o.papel, o.semente = if n > 1 then PAPEIS[(i - 1) % 4 + 1] else nil, m.semente * 10 + i
		bots[i] = Bot.novo(m, m:entrar({ nome = "Bot" .. i, id = 200 + i }), o)
	end
	return bots
end
local function ate(m, fase: string, seg: number)
	local S = m:S()
	certo(
		m:avancar(seg, function()
			return S.Estado.get("Fase") == fase
		end),
		`fase {fase} não chegou em {seg} s (parado em {S.Estado.get("Fase")})`
	)
	return S
end
-- Encurta o turno: a fase acaba no próximo quarto de segundo.
local function acabarTurno(m)
	m:S().Estado.set("FimEm", m.servidor.vm.env.workspace:GetServerTimeNow())
	ate(m, "Resultado", 3)
	m:avancar(0.5)
end
local function pasta(m, nome: string)
	return Dom.filhoPorNome(m.servidor.ws, nome)
end
local function alvos(m, tipo: string)
	local r = {}
	for _, a in m.servidor.vm.env.game:GetService("CollectionService"):GetTagged("Interativo") do
		if a:GetAttribute("Tipo") == tipo then
			table.insert(r, a)
		end
	end
	return r
end
-- Nada do turno pode sobrar no mundo quando ele acaba.
local function lojaArrumada(m)
	local S = m:S()
	for _, nome in { "Soltos", "Clientes" } do
		local p = pasta(m, nome)
		certo(p, `pasta Workspace.{nome} não existe`)
		igual(#p.f, 0, `sobrou coisa em Workspace.{nome}: {p.f[1] and p.f[1].n}`)
	end
	local donos = {} -- carrinho pode seguir na mão entre turnos: só não pode ficar sem par
	for _, a in alvos(m, "Carrinho") do
		local d = a:GetAttribute("Dono") or 0
		certo(d == 0 or not donos[d], "dois carrinhos com o mesmo dono")
		donos[d] = true
		certo(not a:GetAttribute("Desgovernado"), "carrinho ainda desgovernado")
		igual(a:GetAttribute("Carregadas") or 0, 0, "carrinho ainda carregado")
	end
	donos[0] = nil
	for _, j in m.jogadores do
		igual(j.px:GetAttribute("Carga"), "", j.nome .. " saiu do turno com carga")
		igual(j.px:GetAttribute("Empurrando") == true, donos[j.id] == true, j.nome .. " e o carrinho discordam")
		donos[j.id] = nil
		igual(j.px:GetAttribute("Caixa"), nil, j.nome .. " saiu do turno operando caixa")
	end
	certo(next(donos) == nil, "carrinho preso a quem não está no jogo")
	for _, a in alvos(m, "Prateleira") do
		for _, k in { "Tremendo", "Desabada", "Defeito" } do
			certo(not a:GetAttribute(k), `prateleira {a.Name} continua {k}`)
		end
	end
	for _, a in alvos(m, "Registradora") do
		igual(a:GetAttribute("Operador") or 0, 0, a.Name .. " com operador fantasma")
		certo(not a:GetAttribute("Travado"), a.Name .. " continua travada")
	end
	for _, tipo in { "Caixa", "ItemSolto", "Poca", "Galinha", "Cliente" } do
		igual(#alvos(m, tipo), 0, `sobrou {tipo}`)
	end
	for _, a in alvos(m, "Telefone") do
		certo(not a:GetAttribute("Tocando"), "telefone ainda tocando")
	end
	certo(not S.Estado.get("Apagao"), "loja no escuro")
	igual(S.Estado.get("Evento"), "", "acontecimento não encerrado")
	igual(S.Estado.get("Caos"), 0)
	igual(S.Estado.get("Clientes"), 0)
end
local function servicosFaltando(m): string?
	local falta = {}
	for _, n in { "Entregas", "Pedidos", "Limpeza", "Caixas", "Tarefas" } do
		if not m:S()[n] then
			table.insert(falta, n)
		end
	end
	return if #falta > 0 then table.concat(falta, ", ") else nil
end
local function resumoBots(m, bots): string
	local r = {}
	for _, b in bots do
		table.insert(r, `{b.j.nome} {b.px:GetAttribute("MoedasTurno")}`)
	end
	local S = m:S()
	return `receita {S.Estado.get("Receita")} (metas {S.Estado.get("Meta1")}/{S.Estado.get("Meta2")}/{S.Estado.get("Meta3")}), reputação {S.Estado.get("Reputacao")}, moedas: {table.concat(r, ", ")}`
end

---------------------------------------------------------------- mapa e fábrica de modelos
local function mapa()
	local L, P, C = Lugar.dados("Layout"), Lugar.dados("Produtos"), Lugar.dados("Cosmeticos")
	local m = novo()
	local ws = m.servidor.vm.env.workspace
	-- atributos de fábrica: o place cru, antes de qualquer serviço mexer
	local M = Mundo.novo({ molde = Lugar.semServidor() }).servidor.vm.env.workspace:FindFirstChild("Mercado")
	local function achar(pai, caminho: string)
		local x = pai
		for parte_ in string.gmatch(caminho, "[^%.]+") do
			x = x and x:FindFirstChild(parte_)
		end
		return certo(x, `falta Mercado.{caminho}`)
	end
	local function attrs(x, esperado)
		for k, v in esperado do
			igual(x:GetAttribute(k), v, `{x:GetFullName()}, atributo {k}`)
		end
		if esperado.Tipo then
			certo(x:HasTag("Interativo"), `{x:GetFullName()} sem a tag Interativo`)
			certo(x:IsA("Model"), `{x:GetFullName()} precisa ser Model`)
		end
	end
	local function noLugar(x, p, folga: number)
		local c = x:GetBoundingBox().Position
		local d = ((c - p) * V3.new(1, 0, 1)).Magnitude
		certo(d <= folga, `{x:GetFullName()} está a {math.floor(d * 10) / 10} studs do Layout`)
	end
	teste("mapa: prateleiras e paletes com vagas, tapume e atributos do contrato", function()
		for id, d in L.prateleiras do
			local x = achar(M, "Prateleiras." .. id)
			attrs(x, { Tipo = "Prateleira", Produto = id, Estoque = 0, Capacidade = 24, Bloqueada = false, Nivel = P.porId[id].nivel })
			noLugar(x, d.pos, 3)
			for i = 1, 24 do
				local v = achar(x, string.format("Vagas.V%02d", i))
				if v:IsA("BasePart") then
					certo(v.Transparency == 1 and not v.CanCollide, v:GetFullName() .. " visível ou com colisão")
				end
			end
			certo(achar(x, "Tapume"):IsA("Model"))
			certo(x:FindFirstChildWhichIsA("SurfaceGui", true), id .. " sem etiqueta de preço")
		end
		for id, p in L.paletes do
			local x = achar(M, "Paletes." .. id)
			attrs(x, { Tipo = "Palete", Produto = id, Estoque = 0, Bloqueada = false })
			noLugar(x, p, 2)
			for i = 1, 8 do
				achar(x, "Vagas.V" .. i)
			end
		end
	end)
	teste("mapa: postos de trabalho e cenografia do contrato", function()
		for _, c in L.caixas do
			local x = achar(M, "Caixas.Caixa" .. c.id)
			attrs(x, { Tipo = "Registradora", Id = c.id, Operador = 0, Automatico = c.auto, Travado = false })
			certo(achar(x, "Tela"):FindFirstChild("Texto", true), "Tela sem TextLabel Texto")
			achar(x, "Luz")
		end
		attrs(achar(M, "Forno"), { Tipo = "Forno", Estado = "vazio" })
		achar(M, "Forno.Porta")
		certo(not certo(achar(M, "Forno.Fumaca"):FindFirstChildWhichIsA("ParticleEmitter", true), "Fumaca sem ParticleEmitter").Enabled, "fumaça ligada de fábrica")
		attrs(achar(M, "Pedidos"), { Tipo = "Pedidos", Falta = "" })
		attrs(achar(M, "Telefone"), { Tipo = "Telefone", Tocando = false })
		attrs(achar(M, "Disjuntor"), { Tipo = "Disjuntor", Desligado = false })
		achar(M, "Disjuntor.Alavanca")
		for _, n in { "Armario", "Esfregoes", "Galinheiro" } do
			attrs(achar(M, n), { Tipo = n })
		end
		certo(achar(M, "QuadroRecordes"):FindFirstChild("Lista", true), "QuadroRecordes sem Lista")
		achar(M, "Placa")
		achar(M, "PortaDoca")
		for _, porta in { "Entrada", "Saida" } do
			achar(M, `Portas.{porta}.FolhaE`)
			achar(M, `Portas.{porta}.FolhaD`)
		end
		local luzes = 0
		for _, l in achar(M, "Luzes"):GetDescendants() do
			luzes += if l.Name == "Luminaria" and l:FindFirstChildWhichIsA("Light", true) then 1 else 0
		end
		certo(luzes >= 4, `só {luzes} luminárias com luz`)
		for _, n in { "P1", "P2" } do
			local latas = achar(M, "Piramides." .. n):GetDescendants()
			certo(#latas >= 6, `pirâmide {n} com {#latas} peças`)
			for _, l in latas do
				certo(not l:IsA("BasePart") or l.Anchored, "lata solta de fábrica")
			end
		end
		local spawns, pecas, soltas = 0, 0, 0
		for _, d in M:GetDescendants() do
			spawns += if d:IsA("SpawnLocation") then 1 else 0
			if d:IsA("BasePart") then
				pecas += 1
				soltas += if d.Anchored then 0 else 1
			end
		end
		igual(spawns, #L.spawnJogadores, "SpawnLocations")
		igual(soltas, 0, "peças do mapa sem Anchored")
		certo(pecas <= 5500, `{pecas} peças (limite 5500)`)
		Prova.nota(`mapa com {pecas} peças`)
	end)
	teste("mapa: tudo é alcançável a pé e as rotas dos fregueses estão livres", function()
		local g = Bot.Grade.nova(m.servidor)
		local spawn = L.spawnJogadores[1]
		local campo = g:campo(nil, spawn.X, spawn.Z, spawn.X, spawn.Z, function()
			return true
		end)
		local function chega(nome: string, p)
			certo(g:caminho(campo, p.X, p.Z), `{nome} inalcançável a partir da entrada ({p})`)
		end
		for id, d in L.prateleiras do
			chega("frente de " .. id, d.abordagem)
		end
		for _, c in L.caixas do
			chega("operador do caixa " .. c.id, c.operador)
		end
		chega("frente do forno", L.forno.abordagem)
		chega("balcão de pedidos", L.pedidos.abordagem)
		for _, a in alvos(m, "Palete") do
			chega("palete " .. a.Name, a:GetBoundingBox().Position + V3.new(if a:GetBoundingBox().X < 0 then 4 else -4, 0, 0))
		end
		for _, tipo in { "Telefone", "Disjuntor", "Armario", "Esfregoes", "Galinheiro", "Carrinho" } do
			for _, a in alvos(m, tipo) do
				local cf, tam = a:GetBoundingBox()
				local perto = false
				for ang = 0, 330, 30 do -- algum lugar a até 6 studs de onde dê para agir
					local r = 5 + math.max(tam.X, tam.Z) / 2
					local p = cf.Position + V3.new(math.cos(math.rad(ang)) * r, 0, math.sin(math.rad(ang)) * r)
					local i = (math.floor(p.Z + 0.5) + 80) * 145 + math.floor(p.X + 0.5) + 72
					perto = perto or campo[i] ~= nil
				end
				certo(perto, a:GetFullName() .. " não tem lugar alcançável por perto")
			end
		end
		local ruins = {}
		for _, a in L.arestas do
			local p, q = L.nos[a[1]], L.nos[a[2]]
			if not g:reta(p.X, p.Z, q.X, q.Z) then
				table.insert(ruins, `{a[1]}–{a[2]}`)
			end
		end
		igual(table.concat(ruins, ", "), "", "arestas de navegação atravessam obstáculo")
		for _, c in L.caixas do
			for i in L.filaZ do
				local p = L.posFila(c.id, i)
				certo(g:reta(p.X, p.Z, p.X, p.Z), `lugar {i} da fila {c.id} dentro de um obstáculo`)
			end
		end
	end)
	teste("Modelos: cada fábrica entrega o que o contrato promete", function()
		local Mo = m.servidor.vm:requerer(m.servidor.vm.env.game:GetService("ReplicatedStorage").Shared.Modelos)
		local function conferir(nome: string, x, principal: string?)
			certo(x and x:IsA("Model"), nome .. " não devolveu Model")
			local r = certo(x.PrimaryPart, nome .. " sem PrimaryPart")
			certo(not principal or r.Name == principal, `{nome}: PrimaryPart é {r.Name}, esperava {principal}`)
			-- soldado de verdade: solto no mundo, tudo acompanha a PrimaryPart
			local ancorado = false
			for _, d in x:GetDescendants() do
				ancorado = ancorado or (d:IsA("BasePart") and d.Anchored)
			end
			if not ancorado then
				x.Parent = ws
				x:PivotTo(roblox.CFrame.new(0, 300, 0))
				local n = #r:GetConnectedParts(true)
				local total = 0
				for _, d in x:GetDescendants() do
					total += if d:IsA("BasePart") then 1 else 0
				end
				certo(n >= total, `{nome}: {total - n} de {total} peças não estão soldadas à PrimaryPart`)
			end
			x:Destroy()
			return r
		end
		for id in P.porId do
			local x = Mo.produto(id)
			for _, d in x:GetDescendants() do
				if d:IsA("BasePart") then
					certo(not d.Anchored and not d.CanCollide and d.Massless, `produto {id}: peça {d.Name} ancorada, com colisão ou com massa`)
				end
			end
			local s = x:GetExtentsSize()
			certo(s.Magnitude > 0.8 and s.Magnitude < 4, `produto {id} mede {s}`)
			conferir("produto " .. id, x)
			local cx = Mo.caixa(id, 6)
			for _, d in cx:GetDescendants() do
				if d:IsA("BasePart") then
					igual(d.CanCollide, d.Name == "Corpo", `caixa de {id}: colisão de {d.Name}`)
				end
			end
			conferir("caixa " .. id, cx, "Corpo")
		end
		for _, item in C.itens do
			if item.cat == "carrinho" then
				local x = Mo.carrinho(item.id)
				igual(x:GetAttribute("Tipo"), "Carrinho")
				for _, a in { "AlcaE", "AlcaD", "Rastro", "Vaga1", "Vaga2", "Vaga3", "Vaga4" } do
					certo(x.PrimaryPart:FindFirstChild(a) and x.PrimaryPart[a]:IsA("Attachment"), `carrinho {item.id} sem o Attachment {a}`)
				end
				conferir("carrinho " .. item.id, x, "Base")
			elseif item.cat == "chapeu" then
				local x = Mo.chapeu(item.id)
				igual(x == nil, item.id == "h_nenhum", "chapéu " .. item.id)
				if x then
					conferir("chapéu " .. item.id, x)
				end
			end
		end
		conferir("melancia", Mo.melancia(10), "Corpo")
		conferir("galinha", Mo.galinha())
		conferir("poça", Mo.poca(2, roblox.Color3.new(0, 0, 1)))
		conferir("esfregão", Mo.esfregao(roblox.Color3.new(1, 0, 0)))
		certo(Mo.caminhao():IsA("Model"))
		local silhuetas = {}
		for _, v in { "apressado", "indeciso", "impaciente", "comprador", "distraido", "exigente", "maluco", "vovo", "ninja", "turista" } do
			local x = Mo.cliente(v, 7)
			igual(x.PrimaryPart.Name, "Raiz")
			for _, n in { "Tronco", "Cabeca", "BracoE", "BracoD", "PernaE", "PernaD" } do
				certo(x:FindFirstChild(n, true) and x:FindFirstChild(n, true):IsA("BasePart"), `cliente {v} sem a peça {n}`)
				local motor = false
				for _, d in x:GetDescendants() do
					motor = motor or (d:IsA("Motor6D") and d.Name == n)
				end
				certo(motor, `cliente {v} sem Motor6D {n}`)
			end
			local s = x:GetExtentsSize()
			certo(s.Y > 3.5 and s.Y < 9, `cliente {v} mede {s.Y} studs de altura`)
			local chave = string.format("%.1f %.1f %.1f", s.X, s.Y, s.Z)
			certo(not silhuetas[chave], `clientes {v} e {silhuetas[chave]} têm a mesma silhueta`)
			silhuetas[chave] = v
			x:Destroy()
		end
	end)
end

---------------------------------------------------------------- turno completo
-- Freguês parado dentro de um móvel: devolve descrição do primeiro caso, ou nil.
local function freguesNoMovel(m, L): string?
	local S = m:S()
	for _, c in S.Clientes.lista() do
		local p = S.Clientes.posicaoDe(c)
		for id, d in L.prateleiras do
			if math.abs(p.X - d.pos.X) < d.tam.X / 2 - 0.4 and math.abs(p.Z - d.pos.Z) < d.tam.Z / 2 - 0.4 then
				return `{c:GetAttribute("Visual")} "{c:GetAttribute("Estado")}" (gesto {c:GetAttribute("Gesto")}) dentro da prateleira de {id}`
			end
		end
		for _, k in L.caixas do
			if math.abs(p.X - k.balcao.X) < L.balcaoTam.X / 2 - 0.4 and math.abs(p.Z - k.balcao.Z) < L.balcaoTam.Z / 2 - 0.4 then
				return `{c:GetAttribute("Visual")} "{c:GetAttribute("Estado")}" dentro do balcão do caixa {k.id}`
			end
		end
	end
	return nil
end
local function turno()
	for _, n in { 1, 4 } do
		teste(`turno completo com {n} jogador(es)`, function()
			local m = novo({ semente = 3, adiado = n == 4 })
			local bots = comBots(m, n)
			local S = ate(m, "Turno", 40)
			igual(S.Estado.get("Turno"), 1)
			certo(S.Estado.get("Meta1") > 0 and S.Estado.get("Meta1") < S.Estado.get("Meta2") and S.Estado.get("Meta2") < S.Estado.get("Meta3"), "metas")
			local maxClientes, eventos, L, noMovel = 0, {}, Lugar.dados("Layout"), {}
			m:avancar(330, function()
				maxClientes = math.max(maxClientes, S.Clientes.contar())
				local x = m.relogio.quadro % 10 == 0 and freguesNoMovel(m, L)
				if x then
					noMovel[x] = (noMovel[x] or 0) + 1
				end
				for _, ev in S.Caos.ativos() do
					eventos[ev.id] = true
				end
				return S.Estado.get("Fase") == "Resultado"
			end)
			igual(S.Estado.get("Fase"), "Resultado")
			m:avancar(1)
			lojaArrumada(m)
			certo(maxClientes >= 4, `só {maxClientes} fregueses ao mesmo tempo`)
			local invasores = {}
			for x, n in noMovel do
				table.insert(invasores, `{x} por {n / 3} s`)
			end
			igual(table.concat(invasores, "; "), "", "freguês atravessou móvel")
			local vistos = {}
			for id in eventos do
				table.insert(vistos, id)
			end
			for _, b in bots do
				for a in b.inalcancaveis do
					error("o bot não achou caminho até " .. a)
				end
				local r = b.j:ultimo("Resumo")
				certo(type(r) == "table" and #r.jogadores == n, "resumo do turno")
				igual(#r.metas, 3)
				certo(b.px:GetAttribute("MoedasTurno") > 30, `{b.j.nome} ganhou só {b.px:GetAttribute("MoedasTurno")}`)
			end
			Prova.nota(`{n} jogador(es): {resumoBots(m, bots)}; acontecimentos: {table.concat(vistos, ", ")}`)
			if not servicosFaltando(m) then
				certo(S.Estado.get("Receita") > 0, "ninguém passou no caixa")
			end
			-- o que se ganhou foi mesmo para o save
			local j = bots[1].j
			local moedas = S.Perfil.get(j.px).moedas
			m:sair(j)
			m:avancar(4)
			igual(m.nuvem:ler("MercadoMaluco_v1", "jogador_201").dados.moedas, moedas)
			limpo(m)
		end)
	end
	teste("fregueses assustados correm sem entrar em móvel", function()
		local m = novo({ semente = 6 })
		m:entrar({ nome = "Ana" })
		local S, L = ate(m, "Turno", 40), Lugar.dados("Layout")
		m:avancar(25)
		local rng, sustos = Mundo.VM.gerador(5), 0
		for _ = 1, 60 do
			local todos = S.Clientes.lista()
			local c = todos[1 + math.floor(rng() * #todos)]
			local p = c and S.Clientes.posicaoDe(c)
			if p and p.Z < 40 then
				local a = rng() * math.pi * 2
				m:noServidor(function(S2)
					S2.Clientes.assustar(p + V3.new(math.cos(a), 0, math.sin(a)) * 3, 8)
				end)
				sustos += 1
			end
			for _ = 1, 4 do
				m:avancar(0.3)
				local x = freguesNoMovel(m, L)
				certo(not x, `depois de {sustos} sustos: {x}`)
			end
		end
		limpo(m)
	end)
	teste("os outros três modos começam e terminam", function()
		for modo in Lugar.dados("Config").MODOS do
			if modo == "normal" then
				continue -- já é o do turno completo acima
			end
			local m = novo({ semente = 5 })
			m.nuvem:gravar("MercadoMaluco_v1", "jogador_201", { dados = { mercado = { nivel = 6, xp = 0, melhorias = {} } } })
			local bots = comBots(m, 2)
			local S = m:S()
			m:avancar(3)
			for _, b in bots do
				b.j:enviar("Votar", modo)
			end
			ate(m, "Turno", 40)
			igual(S.Estado.get("Modo"), modo)
			igual(S.Estado.get("Nivel"), 6)
			local t0 = m.relogio.agora
			ate(m, "Resultado", 420)
			Prova.nota(string.format("modo %s: durou %.0f s; %s", modo, m.relogio.agora - t0, resumoBots(m, bots)))
			m:avancar(1)
			lojaArrumada(m)
			limpo(m)
		end
	end)
end

---------------------------------------------------------------- vários turnos: vazamento e entrada tardia
local function crescimento(a, b, tolera: number): string?
	local r = {}
	for k, n in b do
		if n - (a[k] or 0) > tolera then
			table.insert(r, `{k}: {a[k] or 0} → {n}`)
		end
	end
	table.sort(r)
	return if #r > 0 then table.concat(r, "\n      ") else nil
end
local function turnos()
	teste("quatro turnos seguidos: recomeça limpo e não vaza instância, conexão nem thread", function()
		local m = novo({ semente = 11 })
		local bots = comBots(m, 3)
		local fotos = {}
		for t = 1, 4 do
			local S = ate(m, "Turno", 60)
			igual(S.Estado.get("Turno"), t)
			igual(S.Estado.get("Receita"), 0)
			for _, b in bots do
				igual(b.px:GetAttribute("MoedasTurno"), 0)
			end
			if t == 1 then
				ate(m, "Resultado", 330)
				m:avancar(1)
			else
				m:avancar(130)
				acabarTurno(m)
			end
			lojaArrumada(m)
			ate(m, "Intervalo", 30)
			for _, b in bots do
				b.parado = true
			end
			m:avancar(9)
			fotos[t] = m:retrato()
			for _, b in bots do
				b.parado = false
			end
		end
		-- turno 1 cria estruturas preguiçosas; do 2 ao 4 tem de ficar parado
		for _, k in { "instancias", "conexoes", "threads", "soltas" } do
			local e = crescimento(fotos[2][k], fotos[4][k], if k == "soltas" then 12 else 2)
			certo(not e, `{k} cresceram do turno 2 ao 4:\n      {e}`)
		end
		limpo(m)
	end)
	teste("entrar no meio do turno: joga, recebe e aparece no resumo", function()
		local m = novo({ semente = 12 })
		comBots(m, 1)
		local S = ate(m, "Turno", 40)
		m:avancar(100)
		local tarde = Bot.novo(m, m:entrar({ nome = "Atrasada", id = 300 }), { semente = 9 })
		m:avancar(60)
		certo(tarde.px:GetAttribute("MoedasTurno") > 0, "quem chegou no meio não ganhou nada")
		ate(m, "Resultado", 300)
		m:avancar(1)
		local r = tarde.j:ultimo("Resumo")
		igual(#r.jogadores, 2)
		lojaArrumada(m)
		limpo(m)
	end)
	teste("todo mundo sai no meio do turno e alguém volta depois", function()
		local m = novo({ semente = 13 })
		local bots = comBots(m, 2)
		local S = ate(m, "Turno", 40)
		m:avancar(50)
		for _, b in bots do
			m:sair(b.j)
		end
		m:avancar(3)
		certo(S.Estado.get("Fase") ~= "Turno", "turno continua sem ninguém")
		lojaArrumada(m)
		m:avancar(120)
		igual(S.Estado.get("Turno"), 1, "turno começou sem jogadores")
		local volta = Bot.novo(m, m:entrar({ nome = "Volta", id = 201 }), {})
		ate(m, "Turno", 60)
		m:avancar(30)
		certo(volta.j.raiz)
		limpo(m)
	end)
end

---------------------------------------------------------------- acontecimentos
local function caos(reage: boolean)
	local ids = novo():S().Caos.lista()
	certo(#ids >= 8, `só {#ids} acontecimentos carregados`)
	-- Loja de nível alto: todos os setores abertos, nenhum acontecimento barrado por nível.
	local function mundo(n: number, ativo: boolean, semente: number)
		local m = novo({ semente = semente })
		m.nuvem:gravar("MercadoMaluco_v1", "jogador_201", { dados = { mercado = { nivel = 6, xp = 0, melhorias = {} } } })
		local bots = comBots(m, n)
		for _, b in bots do
			b.parado = not ativo
		end
		ate(m, "Turno", 40)
		m:avancar(20)
		return m, bots
	end
	local function disparar(m, id: string): boolean
		local S = m:S()
		for _ = 1, 40 do -- `pode()` depende do momento: insiste
			if S.Caos.ativo(id) or m:noServidor(function(S2)
				return S2.Caos.disparar(id)
			end) then
				return true
			end
			m:avancar(1)
		end
		return false
	end
	for i, id in if reage then {} else ids do
		teste(`acontecimento {id}: ninguém liga (expira) e turno acabando no meio`, function()
			local m = mundo(2, false, 20 + i)
			local S = m:S()
			certo(disparar(m, id), "não disparou em 40 s")
			certo(
				m:avancar(150, function()
					return not S.Caos.ativo(id)
				end),
				"não expirou em 150 s"
			)
			m:avancar(3)
			if S.Estado.emTurno() and disparar(m, id) then
				m:avancar(6)
			end
			acabarTurno(m)
			lojaArrumada(m)
			limpo(m)
		end)
	end
	for i, id in if reage then ids else {} do
		teste(`acontecimento {id}: equipe reage`, function()
			local m, bots = mundo(3, true, 40 + i)
			local S = m:S()
			certo(disparar(m, id), "não disparou em 40 s")
			local como
			local def = S.Caos.ativo(id).def
			local terminar = def.terminar
			def.terminar = function(ev, c)
				como = como or c
				return terminar(ev, c)
			end
			m:avancar(150, function()
				return not S.Caos.ativo(id) or not S.Estado.emTurno()
			end)
			Prova.nota(`{id}: {como or "sem desfecho"} com 3 bots`)
			for _, b in bots do
				for a in b.inalcancaveis do
					error("sem caminho até " .. a)
				end
			end
			acabarTurno(m)
			lojaArrumada(m)
			limpo(m)
		end)
	end
end

---------------------------------------------------------------- sair no meio de cada ação
local function encostar(j, a)
	local cf, tam = a:GetBoundingBox()
	j:irPara(cf.Position + V3.new(0, 0, tam.Z / 2 + 3), cf.Position)
end
local ACOES = {
	["carregando caixa"] = function(m, j)
		for _, p in alvos(m, "Palete") do
			if not p:GetAttribute("Bloqueada") and p:GetAttribute("Estoque") > 0 then
				encostar(j, p)
				j:enviar("Interagir", p, "pegarCaixa")
				m:avancar(0.3)
				certo(j.px:GetAttribute("Carga") ~= "", "não pegou a caixa")
				return
			end
		end
	end,
	["com o esfregão"] = function(m, j)
		local e = alvos(m, "Esfregoes")[1]
		encostar(j, e)
		j:enviar("Interagir", e, "pegar")
		m:avancar(0.3)
		igual(j.px:GetAttribute("Carga"), "esfregao")
	end,
	["com uma galinha"] = function(m, j)
		local g = m:noServidor(function(S)
			return S.Caos.soltarGalinha(V3.new(8, 1, 0))
		end)
		if g then
			m:avancar(0.3)
			j:irPara(g:GetPivot().Position + V3.new(2, 0, 0))
			j:enviar("Interagir", g, "pegar")
			m:avancar(0.3)
			igual(j.px:GetAttribute("Carga"), "galinha")
		end
	end,
	["operando o caixa"] = function(m, j)
		for _, r in alvos(m, "Registradora") do
			if not r:GetAttribute("Automatico") and m:S().Caixas then
				encostar(j, r)
				j:enviar("Interagir", r, "operar")
				m:avancar(0.4)
				certo(j.px:GetAttribute("Caixa"), "não assumiu o caixa")
				m:avancar(20)
				return
			end
		end
	end,
	["empurrando carrinho"] = function(m, j)
		local c = alvos(m, "Carrinho")[1]
		if c then
			encostar(j, c)
			j:enviar("Interagir", c, "empurrar")
			m:avancar(0.5)
			certo(j.px:GetAttribute("Empurrando"), "não pegou o carrinho")
			for i = 1, 30 do -- anda com ele
				j:irPara(j:pos() + V3.new(0, 0, -0.6))
				m:avancar(1 / 30)
			end
			j:enviar("Carrinho", "turbo")
			m:avancar(0.3)
		end
	end,
	["com caixa no ar"] = function(m, j)
		m:S().Carga.set(j.px, { tipo = "caixa", produto = "arroz", qtd = 6 })
		j:irPara(V3.new(-10, 0, 8), V3.new(-19, 0, 0))
		j:enviar("Soltar", V3.new(-1, 0.3, 0).Unit, 0.7)
		m:avancar(0.15)
	end,
}
local function saidas()
	for nome, preparar in ACOES do
		for _, modo in { { false, "jogador" }, { false, "personagem" }, { true, "jogador" }, { true, "personagem" } } do
			teste(`sair {nome} [{if modo[1] then "adiado" else "imediato"}, {modo[2]} antes]`, function()
				local m = novo({ semente = 7, adiado = modo[1], ordemSaida = modo[2] })
				local a, b = m:entrar({ nome = "Ana" }), m:entrar({ nome = "Bia" })
				local S = ate(m, "Turno", 40)
				m:avancar(1)
				preparar(m, a)
				m:sair(a)
				m:avancar(3)
				for _, r in alvos(m, "Registradora") do
					igual(r:GetAttribute("Operador") or 0, 0, "caixa preso a quem saiu")
				end
				for _, c in alvos(m, "Carrinho") do
					igual(c:GetAttribute("Dono") or 0, 0, "carrinho preso a quem saiu")
				end
				-- a outra faz a mesma coisa em seguida, morre fazendo e renasce
				preparar(m, b)
				b.px.Character.Humanoid.Health = 0
				m:avancar(8)
				certo(b.raiz, "não renasceu")
				igual(b.px:GetAttribute("Empurrando"), nil, "morta e empurrando")
				igual(b.px:GetAttribute("Caixa"), nil, "morta e operando o caixa")
				certo(S.Estado.emTurno())
				-- e o turno acaba no meio da ação
				preparar(m, b)
				acabarTurno(m)
				lojaArrumada(m)
				limpo(m)
			end)
		end
	end
end

---------------------------------------------------------------- carrinho: física, turbo, carga e pirâmide
-- Leva o personagem em linha reta a `vel` studs/s, como faria o teclado.
local function correr(m, j, destino, vel: number)
	local fim = m.relogio.agora + 12
	while m.relogio.agora < fim and j.raiz do
		local p = j:pos()
		local d = (destino - p) * V3.new(1, 0, 1)
		local passo = vel * m.relogio.dt
		if d.Magnitude <= passo then
			return
		end
		j:irPara(p + d.Unit * passo, destino)
		m:avancar(m.relogio.dt)
	end
end
local function carrinho()
	for _, comCliente in { false, true } do
		teste(`carrinho com {if comCliente then "cliente dono da física" else "servidor simulando"}: segue, carrega, turbina, derruba latas`, function()
			local m = novo({ semente = 21 })
			local j = m:entrar({ nome = "Ana", id = 201, cliente = comCliente })
			local S = ate(m, "Turno", 40)
			m:avancar(1)
			local c = alvos(m, "Carrinho")[1]
			certo(c, "nenhum carrinho na baia")
			local latas, casa = {}, {}
			for _, d in m.servidor.vm.env.workspace.Mercado.Piramides.P1:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(latas, d)
					casa[d] = d.CFrame
				end
			end
			encostar(j, c)
			m:avancar(0.3)
			S.Carga.set(j.px, { tipo = "caixa", produto = "arroz", qtd = 6 })
			j:enviar("Interagir", c, "carregar")
			m:avancar(0.3)
			igual(c:GetAttribute("Carregadas"), 1)
			igual(j.px:GetAttribute("Carga"), "")
			j:enviar("Interagir", c, "empurrar")
			m:avancar(0.5)
			c = alvos(m, "Carrinho")
			for _, x in c do
				if x:GetAttribute("Dono") == 201 then
					c = x
				end
			end
			certo(type(c) == "userdata", "não pegou o carrinho")
			igual(j.px:GetAttribute("Empurrando"), true)
			local function longe(): number
				return ((c:GetPivot().Position - j:pos()) * V3.new(1, 0, 1)).Magnitude
			end
			correr(m, j, V3.new(20, 0, 30), 18)
			m:avancar(0.5)
			certo(longe() < 7, `o carrinho ficou {math.floor(longe())} studs para trás`)
			certo(math.abs(c:GetPivot().Position.Y) < 0.8, `rodinhas a {c:GetPivot().Position.Y} studs do piso`)
			-- pirâmide P1 em (12, 17): acelera de longe e atravessa
			correr(m, j, V3.new(12, 0, 36), 14)
			m:avancar(0.4)
			j:enviar("Carrinho", "turbo")
			m:avancar(0.15)
			certo((j.px:GetAttribute("TurboAte") or 0) > 0, "turbo não pegou")
			correr(m, j, V3.new(12, 0, 12), 30)
			m:avancar(0.5)
			local soltas = 0
			for _, l in latas do
				soltas += if (l.Position - casa[l].Position).Magnitude > 0.5 then 1 else 0
			end
			certo(soltas >= #latas / 2, `só {soltas} de {#latas} latas caíram com o carrinho a 30 studs/s`)
			certo((S.Perfil.get(j.px).stats.trombadas or 0) >= 1, "trombada não contou")
			j:enviar("Carrinho", "soltar")
			m:avancar(0.5)
			igual(j.px:GetAttribute("Empurrando"), nil)
			m:avancar(8)
			acabarTurno(m)
			lojaArrumada(m)
			ate(m, "Turno", 60)
			m:avancar(1)
			for _, l in latas do
				certo((l.Position - casa[l].Position).Magnitude < 0.05 and l.Anchored, "pirâmide não foi refeita no turno seguinte")
			end
			limpo(m)
		end)
	end
end

---------------------------------------------------------------- clientes de verdade
local function telas(caso)
	local function botoes(j)
		local r = {}
		local gui = Dom.filhoPorNome(j.cliente.jogador, "PlayerGui")
		Dom.cadaDescendente(gui, function(no)
			if no.c.eh.GuiButton and j:visivel(no) then
				table.insert(r, no)
			end
		end)
		return r
	end
	teste(`cliente completo por mais de um turno ({caso[1]}): sem erro nem aviso`, function()
		-- celular: 20 quadros por segundo, como um aparelho modesto
		local m = novo({ semente = if caso[2] then 29 else 17, adiado = caso[2], dt = if caso[2] then 1 / 20 else nil })
		local j = m:entrar({ nome = "Ana", id = 201, cliente = true, toque = caso[2], tela = caso[3] })
		local bot = Bot.novo(m, j, { semente = 4 })
		local outro = Bot.novo(m, m:entrar({ nome = "Beto", id = 202 }), { semente = 5 })
		local rng = Mundo.VM.gerador(if caso[2] then 7 else 99)
		local TECLAS = { "E", "F", "Q", "R", "G", "Space", "LeftShift", "One", "Two", "Tab", "B" }
		local S = m:S()
		local cliques, inicio, encurtou = 0, m.relogio.agora, false
		while m.relogio.agora < inicio + 255 do
			m:avancar(1 + rng() * 2)
			if not encurtou and m.relogio.agora > inicio + 180 then -- o fim do turno pega as telas no meio de algo
				encurtou = true
				S.Estado.set("FimEm", 0)
			end
			if rng() < 0.5 then
				local k = Enum.KeyCode[TECLAS[1 + math.floor(rng() * #TECLAS)]]
				j:tecla(k, 0.05 + rng() * 0.4)
			end
			local bs = botoes(j)
			if #bs > 0 and rng() < 0.4 then
				cliques += if j:clicar(bs[1 + math.floor(rng() * #bs)]) then 1 else 0
			end
			if rng() < 0.05 and j.raiz then -- empurrão do servidor no meio de qualquer coisa
				m.servidor.vm:requerer(m.servidor.vm.env.game:GetService("ReplicatedStorage").Shared.Rede).remoto("Empurrao"):FireClient(j.px, V3.new(20, 20, 0), 1)
			end
		end
		certo(S.Estado.get("Turno") >= 2, "não chegou ao segundo turno")
		for _, no in m.comFila or {} do
			certo(not no.guardados, `ninguém no cliente ouve o remote {no.n}`)
		end
		certo(bot.andou > 100 and outro.andou > 100)
		Prova.nota(`{caso[1]}: {cliques} cliques em botões, {#botoes(j)} botões visíveis no fim`)
		limpo(m)
	end)
end
local function interface()
	for _, toque in { false, true } do
		teste(`jogar pela interface de verdade ({if toque then "toque" else "teclado e mouse"}): pegar, repor, arremessar, largar, carrinho`, function()
			local m = novo({ semente = 23, adiado = toque })
			local j = m:entrar({ nome = "Ana", id = 201, cliente = true, toque = toque, tela = if toque then roblox.Vector2.new(844, 390) else nil })
			local S = ate(m, "Turno", 40)
			m:avancar(1)
			local C = j:C()
			certo(C.Interagir, "controlador Interagir não carregou")
			local L = Lugar.dados("Layout")
			local gui = Dom.filhoPorNome(j.cliente.jogador, "PlayerGui")
			local KC = Enum.KeyCode
			-- aperta a ação pelo caminho que o jogador usaria: tecla ou botão redondo na tela
			local function apertar(id: string, tecla, seg: number)
				if not toque then
					j:tecla(tecla, seg)
				else
					local b = Dom.filhoPorNome(Dom.filhoPorNome(gui, "BotoesToque"), id)
					certo(b and j:clicar(b, seg), `botão de toque "{id}" não está visível`)
				end
				m:avancar(0.35)
			end
			local function carga_(): string
				return j.px:GetAttribute("Carga")
			end
			local function olhando(p, para)
				j:irPara(p, para)
				m:avancar(0.4)
			end
			local pal, prat
			for _, a in alvos(m, "Palete") do
				pal = if a:GetAttribute("Produto") == "arroz" then a else pal
			end
			for _, a in alvos(m, "Prateleira") do
				prat = if a:GetAttribute("Produto") == "arroz" then a else prat
			end
			local P, R = L.paletes.arroz, L.prateleiras.arroz
			prat:SetAttribute("Estoque", 4)
			olhando(P + V3.new(6, 0, 0), P)
			local mirado = C.Interagir.alvoAtual()
			certo(mirado and mirado:GetAttribute("Tipo") == "Palete" and mirado:GetAttribute("Produto") == "arroz", `mirou {mirado and mirado:GetFullName()}`)
			apertar("usar", KC.E, 0.1)
			igual(carga_(), "caixa:arroz:6")
			olhando(R.abordagem, R.pos)
			apertar("usar", KC.E, 0.7)
			igual(carga_(), "", "segurar E 0,7 s não repôs")
			igual(prat:GetAttribute("Estoque"), 10)
			-- arremesso: da ponta do corredor, mirando a gôndola
			prat:SetAttribute("Estoque", 4)
			S.Carga.set(j.px, { tipo = "caixa", produto = "arroz", qtd = 6 })
			olhando(R.abordagem + V3.new(-6, 0, 0), R.pos)
			j.cliente.mouse = nil
			apertar("jogar", KC.G, 0.45)
			igual(carga_(), "", "arremesso não saiu")
			m:avancar(3)
			certo(prat:GetAttribute("Estoque") > 4 or #alvos(m, "Caixa") > 0, "a caixa arremessada sumiu")
			-- largar
			S.Carga.set(j.px, { tipo = "caixa", produto = "feijao", qtd = 6 })
			olhando(V3.new(8, 0, 26), V3.new(8, 0, 20))
			apertar("largar", KC.Q, 0.1)
			igual(carga_(), "")
			certo(#alvos(m, "Caixa") > 0, "largou e a caixa não apareceu")
			-- carrinho
			local c = alvos(m, "Carrinho")[1]
			local cp = c:GetPivot().Position
			olhando(cp + V3.new(0, 0, -5), cp)
			apertar("usar", KC.E, 0.1)
			igual(j.px:GetAttribute("Empurrando"), true)
			m:avancar(0.5)
			apertar("turbo", KC.LeftShift, 0.1)
			certo((j.px:GetAttribute("TurboAte") or 0) > 0, "turbo não chegou ao servidor")
			apertar("usar", KC.E, 0.1)
			igual(j.px:GetAttribute("Empurrando"), nil)
			limpo(m)
		end)
	end
	-- Procura na tela um botão visível pelo nome ou por um texto dentro dele, como o olho do jogador faria.
	local function botao(j, nome: string?, dizendo: string?)
		local achado
		Dom.cadaDescendente(Dom.filhoPorNome(j.cliente.jogador, "PlayerGui"), function(no)
			if achado or not no.c.eh.GuiButton or (nome and no.n ~= nome) or not j:visivel(no) then
				return
			end
			local texto = no.v.Text or ""
			Dom.cadaDescendente(no, function(f)
				texto ..= " " .. (f.v.Text or "")
			end)
			if not dizendo or string.find(texto, dizendo, 1, true) then
				achado = no
			end
		end)
		return achado
	end
	for _, toque in { false, true } do
		teste(`telas de verdade ({if toque then "toque" else "mouse e teclado"}): votar, comprar, equipar, fechar a loja`, function()
			local m = novo({ semente = 24, adiado = toque })
			m.nuvem:gravar("MercadoMaluco_v1", "jogador_201", { dados = { moedas = 1000, ultimoDia = 99999 } })
			local j = m:entrar({ nome = "Ana", id = 201, cliente = true, toque = toque, tela = if toque then roblox.Vector2.new(844, 390) else nil })
			local S = m:S()
			m:avancar(4)
			j:clicar(certo(botao(j, "Modo_lotado"), "cartão do modo Dia de Pagamento não está na tela"))
			m:avancar(0.5)
			igual(S.Estado.get("Votos_lotado"), 1, "o voto clicado não chegou")
			j:clicar(certo(botao(j, "Modo_apocalipse"), "cartão da Sexta Maluca sumiu"))
			m:avancar(0.5)
			igual(S.Estado.get("Votos_apocalipse"), 0, "modo trancado aceitou voto")
			local p = S.Perfil.get(j.px)
			local C = j:C()
			if toque then
				j:clicar(certo(botao(j, "Loja"), "botão da loja não está na tela"))
			else
				j:tecla(Enum.KeyCode.M)
			end
			m:avancar(0.5)
			certo(C.Interface.menuAberto(), "a loja não abriu")
			j:clicar(certo(botao(j, "Aba_chapeu"), "aba de chapéus"))
			m:avancar(0.4)
			local function acao(item: string)
				local cartao2
				Dom.cadaDescendente(Dom.filhoPorNome(j.cliente.jogador, "PlayerGui"), function(no)
					cartao2 = if no.n == item and no.c.eh.GuiObject then no else cartao2
				end)
				certo(cartao2, "cartão " .. item)
				local r
				Dom.cadaDescendente(cartao2, function(no)
					r = if no.c.eh.GuiButton and no.n == "Acao" then no else r
				end)
				return certo(r, "botão do cartão " .. item)
			end
			j:clicar(acao("h_bone"))
			m:avancar(0.6)
			igual(p.moedas, 920, "clique em comprar")
			igual(p.equipado.chapeu, "h_bone")
			j:clicar(acao("h_nenhum"))
			m:avancar(0.6)
			igual(p.equipado.chapeu, "h_nenhum", "clique em usar")
			j:clicar(acao("h_coroa"))
			m:avancar(0.6)
			igual(p.moedas, 920, "comprou a coroa sem saldo")
			j:clicar(certo(botao(j, "Fechar"), "botão fechar"))
			m:avancar(0.4)
			certo(not C.Interface.menuAberto(), "a loja não fechou")
			limpo(m)
		end)
		teste(`caixa pela tela ({if toque then "toque" else "teclado"}): assumir, bipar, dar o troco e sair`, function()
			local m = novo({ semente = 25, adiado = toque })
			local j = m:entrar({ nome = "Ana", id = 201, cliente = true, toque = toque, tela = if toque then roblox.Vector2.new(844, 390) else nil })
			local S, L, P = ate(m, "Turno", 40), Lugar.dados("Layout"), Lugar.dados("Produtos")
			local KC = Enum.KeyCode
			local function apertar(b: string, tecla)
				if toque then
					certo(j:clicar(certo(botao(j, b), `botão {b} não está visível`)), b)
				else
					j:tecla(tecla, 0.05)
				end
				m:avancar(0.25)
			end
			-- a fila precisa existir antes: gente demais no autoatendimento migra para o caixa aberto
			j:irPara(L.caixas[1].operador + V3.new(0, 0, 3), L.caixas[1].balcao)
			m:avancar(0.5)
			if toque then
				j:clicar(certo(botao(j, "usar"), "botão de usar"))
			else
				j:tecla(KC.E, 0.1)
			end
			m:avancar(0.6)
			igual(j.px:GetAttribute("Caixa"), 1, "não assumiu o caixa")
			local st = S.Perfil.get(j.px).stats
			local fim = m.relogio.agora + 200
			while m.relogio.agora < fim and (st.clientesAtendidos or 0) < 3 and S.Estado.emTurno() do
				local e = j:ultimo("EstadoCaixa")
				certo(type(e) == "table", "o caixa fechou sozinho")
				if e.fase == "bipar" then
					apertar("Bipar", KC.E)
				elseif e.fase == "codigo" or e.fase == "troco" then
					local certa = if e.fase == "codigo" then e.itens[e.indice] else e.pago - e.total
					local i = certo(table.find(e.opcoes, certa), "resposta certa não está entre as opções")
					local b = certo(botao(j, "Opcao" .. i), "opção não está visível")
					certo(botao(j, "Opcao" .. i, if e.fase == "codigo" then P.porId[certa].nome else "R$ " .. certa), "texto da opção não bate com a resposta")
					if toque then
						j:clicar(b)
					else
						j:tecla(({ KC.One, KC.Two, KC.Three })[i], 0.05)
					end
					m:avancar(0.25)
				else
					m:avancar(0.5)
				end
			end
			certo((st.clientesAtendidos or 0) >= 3, `atendeu só {st.clientesAtendidos or 0} em 200 s pela tela`)
			certo(S.Estado.get("Receita") > 0)
			if toque then
				j:clicar(certo(botao(j, "Sair"), "sem botão para sair do caixa"))
			else
				j:tecla(KC.Q, 0.05)
			end
			m:avancar(0.6)
			igual(j.px:GetAttribute("Caixa"), nil, "não saiu do caixa")
			igual(botao(j, "Bipar"), nil, "tela do caixa continua aberta")
			limpo(m)
		end)
	end
end
local function clienteVaza()
	teste("cliente não vaza entre turnos e aguenta gente entrando, saindo e morrendo", function()
		local m = novo({ semente = 18, dt = 1 / 20 })
		local j = m:entrar({ nome = "Ana", id = 201, cliente = true })
		Bot.novo(m, j, { semente = 4 })
		local fotos = {}
		-- O cliente guarda e reaproveita os modelos de mercadoria: mede sempre com tudo guardado e, na 1ª vez, já criado.
		local function estoque(q: number?)
			for _, tipo in { "Prateleira", "Palete" } do
				for _, a in alvos(m, tipo) do
					a:SetAttribute("Estoque", q or a:GetAttribute("Capacidade") or 8)
				end
			end
			m:avancar(3)
		end
		for t = 1, 4 do
			ate(m, "Turno", 60)
			if t == 1 then
				estoque(nil)
			end
			local k = Bot.novo(m, m:entrar({ nome = "Vai" .. t }), { semente = t })
			m:avancar(25)
			k.j.px.Character.Humanoid.Health = 0
			m:avancar(10)
			m:sair(k.j)
			j.px.Character.Humanoid.Health = 0
			m:avancar(20)
			acabarTurno(m)
			ate(m, "Intervalo", 30)
			estoque(0)
			m:avancar(5)
			fotos[t] = m:retrato(j.cliente)
		end
		-- folgas: o HUD varia ~30 instâncias e o áudio tem fontes reaproveitáveis que crescem até um teto
		for k, folga in { instancias = 40, conexoes = 8, threads = 2, soltas = 12 } do
			local e = crescimento(fotos[2][k], fotos[4][k], folga)
			certo(not e, `{k} do cliente cresceram do turno 2 ao 4:\n      {e}`)
		end
		limpo(m)
	end)
end

---------------------------------------------------------------- números da economia (calibragem; não roda por padrão)
local function economia()
	print(string.format("%-11s %3s %4s | %7s %5s %5s %5s %2s | %5s %5s | %6s %5s %4s", "modo", "jog", "niv", "receita", "meta1", "meta2", "meta3", "★", "rep", "caos", "moe/min", "aten.", "seg"))
	local casos = { { "normal", 1, 1 }, { "normal", 2, 1 }, { "normal", 4, 1 }, { "normal", 8, 1 }, { "normal", 1, 4 }, { "normal", 4, 4 }, { "normal", 4, 8 }, { "lotado", 2, 2 }, { "relogio", 2, 3 }, { "apocalipse", 3, 4 } }
	local sementes = tonumber(process.args[2]) or 3
	for _, caso in casos do
		local soma = {}
		for s = 1, sementes do
			local m = novo({ semente = s * 31 })
			m.nuvem:gravar("MercadoMaluco_v1", "jogador_201", { dados = { ultimoDia = 99999, mercado = { nivel = caso[3], xp = 0, melhorias = {} } } })
			local bots = comBots(m, caso[2])
			local S = m:S()
			m:avancar(3)
			bots[1].j:enviar("Votar", caso[1])
			ate(m, "Turno", 40)
			local t0, picoCaos, nCaos = m.relogio.agora, 0, 0
			m:avancar(400, function()
				nCaos += 1
				picoCaos += S.Estado.get("Caos")
				return S.Estado.get("Fase") == "Resultado"
			end)
			local dur = m.relogio.agora - t0
			m:avancar(1)
			local r = bots[1].j:ultimo("Resumo")
			local moedas, atendidos = 0, 0
			for _, j in r.jogadores do
				moedas += j.moedas
				atendidos += j.stats.clientesAtendidos or 0
			end
			local linha = { r.receita, r.metas[1], r.metas[2], r.metas[3], r.estrelas, r.reputacao, picoCaos / nCaos, moedas / caso[2] / (dur / 60), atendidos, dur }
			for i, v in linha do
				soma[i] = (soma[i] or 0) + v / sementes
			end
			for _, e in m.erros do
				print("ERRO", e.texto)
			end
		end
		print(string.format("%-11s %3d %4d | %7.0f %5.0f %5.0f %5.0f %.1f | %5.0f %5.0f | %6.0f %5.1f %4.0f", caso[1], caso[2], caso[3], table.unpack(soma)))
	end
end

local PARTES = {
	mapa = mapa, turno = turno, turnos = turnos, saidas = saidas, carrinho = carrinho, interface = interface, economia = economia, vazamento = clienteVaza,
	caos = function()
		caos(false)
	end,
	reacao = function()
		caos(true)
	end,
	teclado = function()
		telas({ "teclado", false, roblox.Vector2.new(1280, 720) })
	end,
	celular = function()
		telas({ "celular", true, roblox.Vector2.new(844, 390) })
	end,
}
if parte then
	certo(PARTES[parte], "parte desconhecida: " .. parte)()
else
	for nome, f in PARTES do
		if nome ~= "economia" then
			f()
		end
	end
end
Prova.fim("integração " .. (parte or "completa"))
