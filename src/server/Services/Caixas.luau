-- Caixas: minijogo de quem opera (bipar, adivinhar item sem código, dar o troco) e o autoatendimento ranzinza.
-- Tudo é decidido aqui: o cliente só manda o que apertou. Uma venda acontece no máximo uma vez por freguês (c.vendido).
-- API: aberto(id) -> boolean, liberar(p)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local Personalidades = require(RS.Shared.Personalidades)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local R = Config.RECOMPENSA
local TIQUE = 0.2
local BIP_MIN = 0.16 -- ninguém bipa mais rápido que isso
local LONGE = 9
local PRAZO_TROCO = 9
local rng = Random.new()

type Venda = {
	c: any, itens: { string }, indice: number, fase: string, semCodigo: { [number]: boolean }, opcoes: { any }?, certa: any,
	total: number, pago: number?, prazo: number?, errou: boolean,
}
type Posto = { id: number, modelo: Model, auto: boolean, p: Player?, venda: Venda?, combo: number, bipEm: number, proximo: number, travou: number?, atendidos: number }
local postos: { Posto } = {}
local de: { [Player]: Posto } = {}
local turno = 0
local MANHAS = {
	"ITEM INESPERADO NA ÁREA DE ENSACAMENTO", "AGUARDE O ATENDENTE. ELE TAMBÉM ESTÁ AGUARDANDO", "PESO DIVERGENTE. NÃO É NADA PESSOAL",
	"RETIRE O ITEM. COLOQUE O ITEM. SINTA O ITEM", "VOCÊ TEM CERTEZA? EU NÃO TENHO", "ERRO 404: SACOLA NÃO ENCONTRADA",
	"PRECISO DE UM MOMENTO SÓ MEU", "INSIRA O CARTÃO. NÃO, O OUTRO LADO", "ESTOU PROCESSANDO MUITA COISA",
}
local NOTAS = { 5, 10, 20, 50, 100, 200 }

local function agora(): number
	return workspace:GetServerTimeNow()
end
local function efeito(nome: string, posto: Posto, dados: any?)
	Rede.remoto("Efeito"):FireAllClients(nome, Layout.caixas[posto.id].balcao + Vector3.new(0, 4.4, 0), dados or {})
end
local function tela(posto: Posto, s: string)
	local t = posto.modelo:FindFirstChild("Texto", true)
	if t and t:IsA("TextLabel") and t.Text ~= s then
		t.Text = s
	end
end
function M.aberto(id: number): boolean
	local x = postos[id]
	return x ~= nil and (x.auto or x.p ~= nil)
end
-- Freguês que explodiu, caiu fora ou sumiu não está mais "pagando".
local function valendo(v: Venda): boolean
	return v.c.estado == "pagando" and v.c.m.Parent ~= nil and not v.c.vendido
end
local function mostrar(posto: Posto)
	local p, v = posto.p, posto.venda
	if not p then
		return
	end
	if not v then
		Rede.remoto("EstadoCaixa"):FireClient(p, { caixa = posto.id, fase = "espera", itens = {}, indice = 0, total = 0, combo = posto.combo, fila = #S.Clientes.fila(posto.id) })
		return
	end
	Rede.remoto("EstadoCaixa"):FireClient(p, {
		caixa = posto.id, fase = v.fase, itens = v.itens, indice = v.indice, opcoes = v.opcoes, total = v.total, pago = v.pago, combo = posto.combo,
		prazo = v.prazo, cliente = Personalidades.tipos[v.c.tipo].nome, fila = #S.Clientes.fila(posto.id),
	})
end
local function novaVenda(posto: Posto, c: any): Venda
	local v: Venda = { c = c, itens = table.clone(c.cesta), indice = 1, fase = "bipar", semCodigo = {}, total = 0, errou = false, certa = nil }
	if not posto.auto then
		local q = 0
		for i in v.itens do
			if q < 2 and rng:NextNumber() < (if posto.atendidos == 0 then 0 else 0.2) then
				v.semCodigo[i] = true
				q += 1
			end
		end
	end
	return v
end
local function embaralhar(certa: any, erradas: { any }): { any }
	local r = { certa, erradas[1], erradas[2] }
	rng:Shuffle(r)
	return r
end
-- Prepara o passo atual: bipar, escolher o nome ou seguir para o pagamento.
local concluir
local function preparar(posto: Posto, v: Venda)
	v.opcoes, v.certa, v.prazo = nil, nil, nil
	if v.indice <= #v.itens then
		v.fase = "bipar"
		if v.semCodigo[v.indice] then
			local id, outras = v.itens[v.indice], {}
			for _, p in Produtos.lista do
				if p.id ~= id then
					table.insert(outras, p.id)
				end
			end
			rng:Shuffle(outras)
			v.fase, v.certa, v.opcoes = "codigo", id, embaralhar(id, outras)
		end
		return
	end
	local forma = Personalidades.tipos[v.c.tipo].pagamento
	if forma == "cartao" or forma == "nunca" then
		return concluir(posto, v)
	end
	-- Dinheiro: a menor nota que paga (às vezes a seguinte); nota graúda de turista; moedinhas da vovó.
	local pago
	if forma == "moedas" then
		pago = v.total + rng:NextInteger(1, 9)
	else
		local minimo = if forma == "nota" then math.max(v.total + 1, 100) else v.total + 1
		pago = math.ceil(v.total / 100 + 0.01) * 100
		for i, n in NOTAS do
			if n >= minimo then
				pago = if NOTAS[i + 1] and rng:NextNumber() < 0.25 then NOTAS[i + 1] else n
				break
			end
		end
	end
	local troco = pago - v.total
	local erradas, vistos = {}, { [troco] = true }
	for _, d in if forma == "moedas" then { 1, -1, 2, -2, 3 } else { 10, -10, 1, -1, 5, 2 } do
		local x = troco + d
		if x > 0 and not vistos[x] then
			vistos[x] = true
			table.insert(erradas, x)
		end
	end
	rng:Shuffle(erradas)
	v.fase, v.pago, v.certa, v.opcoes, v.prazo = "troco", pago, troco, embaralhar(troco, erradas), agora() + PRAZO_TROCO
end
function concluir(posto: Posto, v: Venda)
	if v.c.vendido then
		return
	end
	v.c.vendido = true
	posto.venda = nil
	posto.atendidos += 1
	S.Economia.vender(v.total)
	efeito("gaveta", posto)
	efeito("dinheiro", posto, { valor = v.total })
	local p = posto.p
	if p then
		S.Rodada.stat(p, "clientesAtendidos", 1)
		S.Rodada.stat(p, "itensVendidos", #v.itens)
		if not v.errou then
			posto.combo += 1
			S.Rodada.stat(p, "combosCaixa", 1)
		end
		S.Economia.ganhar(p, R.atender + R.itemBipado * #v.itens + (if v.pago and not v.errou then R.trocoCerto else 0) + math.min(posto.combo, 10) * R.combo, "atender", Layout.caixas[posto.id].balcao + Vector3.new(0, 5, 0))
	end
	S.Clientes.concluir(v.c.m, math.clamp((if posto.auto then 0.45 else 0.7) + v.c.pac * 0.35 - (if v.errou then 0.35 else 0), 0, 1))
	tela(posto, `TOTAL R$ {v.total}`)
end
local function cobrar(v: Venda, id: string)
	v.total += math.floor(Produtos.porId[id].preco * v.c.p.paga + 0.5)
end
local function errar(posto: Posto, v: Venda)
	v.errou = true
	posto.combo = 0
	S.Clientes.humor(v.c, -0.12)
	efeito("bipErro", posto)
end

-- ===== Operador =====
function M.liberar(p: Player)
	local posto = de[p]
	if not posto then
		return
	end
	de[p] = nil
	posto.p, posto.combo = nil, 0
	posto.modelo:SetAttribute("Operador", 0)
	p:SetAttribute("Caixa", nil)
	local v = posto.venda
	posto.venda = nil
	if v and valendo(v) then
		S.Clientes.atender(v.c, false)
	end
	tela(posto, "FECHADO")
	if p.Parent == Players then
		Rede.remoto("EstadoCaixa"):FireClient(p, nil)
	end
end
local function operar(p: Player, alvo: Instance, acao: string)
	local posto = postos[alvo:GetAttribute("Id")]
	if not posto then
		return
	end
	if acao == "destravar" then
		if posto.travou then
			posto.travou, posto.proximo = nil, agora() + 0.8
			posto.modelo:SetAttribute("Travado", false)
			tela(posto, "ESTÁ BEM. ESTÁ BEM")
			efeito("pancada", posto)
			S.Economia.ganhar(p, R.destravar, "destravar")
			S.Rodada.stat(p, "consertos", 1)
		end
		return
	end
	local raiz = S.Interacao.raiz(p)
	if posto.auto or posto.p or de[p] or not raiz then
		return
	end
	posto.p, posto.combo, de[p] = p, 0, posto
	posto.modelo:SetAttribute("Operador", p.UserId)
	p:SetAttribute("Caixa", posto.id)
	local l = Layout.caixas[posto.id]
	local pe = Vector3.new(l.operador.X, raiz.Position.Y, l.operador.Z)
	raiz.CFrame = CFrame.lookAt(pe, Vector3.new(l.balcao.X, pe.Y, l.balcao.Z)) -- atrás do balcão, de frente para a fila
	raiz.AssemblyLinearVelocity = Vector3.zero
	tela(posto, "LIVRE")
	mostrar(posto)
end
local function responder(p: Player, acao: any, valor: any)
	local posto = de[p]
	if not posto then
		return
	end
	if acao == "sair" then
		return M.liberar(p)
	end
	local v = posto.venda
	if not v or not valendo(v) then
		return
	end
	if acao == "bipar" and v.fase == "bipar" then
		local t = os.clock()
		if t - posto.bipEm < BIP_MIN then
			return
		end
		posto.bipEm = t
	elseif acao == "produto" and v.fase == "codigo" then
		if type(valor) ~= "string" or not table.find(v.opcoes :: { any }, valor) then
			return
		elseif valor ~= v.certa then
			errar(posto, v)
			return mostrar(posto)
		end
	elseif acao == "troco" and v.fase == "troco" then
		local x = type(valor) == "number" and (v.opcoes :: { any })[valor]
		if not x then
			return
		elseif x ~= v.certa then
			errar(posto, v)
		else
			concluir(posto, v)
		end
		return mostrar(posto)
	else
		return
	end
	efeito("bip", posto)
	cobrar(v, v.itens[v.indice])
	tela(posto, `R$ {v.total}`)
	v.indice += 1
	preparar(posto, v)
	mostrar(posto)
end

-- ===== Autoatendimento =====
local function maquina(posto: Posto, t: number)
	if S.Estado.get("Apagao") then
		posto.proximo = t + 1.5
		return tela(posto, "...")
	end
	if posto.travou then
		if t >= posto.travou then -- ninguém veio: a própria máquina se convence
			posto.travou, posto.proximo = nil, t + 1
			posto.modelo:SetAttribute("Travado", false)
			tela(posto, "RESOLVI SOZINHA. DE NADA")
		end
		return
	end
	local v = posto.venda
	if not v then
		if t >= posto.proximo + 1.5 then
			tela(posto, "BEM-VINDO. OU NÃO")
		end
		return
	end
	if t < posto.proximo then
		return
	end
	local esteira = S.Estado.melhoria("esteira")
	posto.proximo = t + 1.9 * (1 - 0.2 * esteira)
	if v.indice > #v.itens then
		concluir(posto, v)
	elseif rng:NextNumber() < 0.13 * (1 - 0.25 * esteira) then
		posto.travou = t + 18
		posto.modelo:SetAttribute("Travado", true)
		tela(posto, MANHAS[rng:NextInteger(1, #MANHAS)])
		efeito("bipErro", posto)
	else
		cobrar(v, v.itens[v.indice])
		v.indice += 1
		efeito("bip", posto)
		tela(posto, `R$ {v.total}`)
	end
end

-- ===== Laço =====
local function passo(posto: Posto, t: number)
	local p = posto.p
	if p then
		local raiz = S.Interacao.raiz(p)
		if not raiz or (raiz.Position - Layout.caixas[posto.id].operador).Magnitude > LONGE then
			return M.liberar(p)
		end
	end
	if not posto.auto and not p then
		return
	end
	local v = posto.venda
	if v and not valendo(v) then
		posto.venda, v = nil, nil
		if posto.travou then
			posto.travou = nil
			posto.modelo:SetAttribute("Travado", false)
		end
		mostrar(posto)
	end
	if not v then
		local c = S.Clientes.primeiro(posto.id)
		if c and #c.cesta == 0 then -- perdeu tudo num tombo: nada a cobrar
			S.Clientes.concluir(c.m, 0.5)
		elseif c and not c.vendido then
			S.Clientes.atender(c, true)
			posto.venda = novaVenda(posto, c)
			posto.proximo = t + 1
			if not posto.auto then
				preparar(posto, posto.venda :: Venda)
				mostrar(posto)
			end
		end
	elseif v.fase == "troco" and v.prazo and t > v.prazo and not posto.auto then
		v.prazo = nil -- passou da hora: ainda dá para acertar, mas sem bônus
		errar(posto, v)
		mostrar(posto)
	end
	if posto.auto then
		maquina(posto, t)
	end
end
function M.aoIniciarTurno()
	turno += 1
	local meu = turno
	for _, x in postos do
		x.proximo, x.travou, x.venda, x.combo, x.atendidos = agora() + 1, nil, nil, 0, 0
		tela(x, if x.auto then "BEM-VINDO. OU NÃO" else "FECHADO")
	end
	task.spawn(function()
		while task.wait(TIQUE) and turno == meu do
			local t = agora()
			for _, x in postos do
				local ok, e = pcall(passo, x, t)
				if not ok then
					warn(`[Caixas] caixa {x.id}: {e}`)
					x.venda = nil
				end
			end
		end
	end)
end
function M.aoTerminarTurno()
	turno += 1
	for _, x in postos do
		if x.p then
			M.liberar(x.p)
		end
		x.venda, x.travou = nil, nil
		x.modelo:SetAttribute("Travado", false)
		tela(x, "FECHADO")
	end
end
function M.iniciar()
	local pasta = workspace:WaitForChild("Mercado"):WaitForChild("Caixas")
	for i, l in Layout.caixas do
		postos[i] = { id = i, modelo = pasta["Caixa" .. l.id], auto = l.auto, combo = 0, bipEm = 0, proximo = 0, atendidos = 0 }
	end
	S.Interacao.registrar("Registradora", operar)
	S.Interacao.ouvir("Caixa", responder)
	Players.PlayerRemoving:Connect(M.liberar)
end
return M
