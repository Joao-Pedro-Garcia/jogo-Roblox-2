-- Caminhão de entregas: chega de tempos em tempos e arremessa caixas do que mais falta para dentro do depósito.
-- API: chegar(mult, atrasada?) -> boolean, chegando() -> boolean, naZona() -> número de caixas largadas na zona.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Modelos = require(RS.Shared.Modelos)
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local turno = 0
local caminhao: Model? = nil
local rng = Random.new()
local PRIMEIRA = 22
local LOTADO = 16 -- caixas largadas na zona: o motorista espera alguém trabalhar

local function efeito(nome: string, pos: Vector3?, dados: any?)
	Rede.remoto("Efeito"):FireAllClients(nome, pos, dados or {})
end
local function zona(p: Vector3): boolean
	local z = Layout.zonaEntrega
	return math.abs(p.X - z.centro.X) < z.tam.X / 2 + 3 and math.abs(p.Z - z.centro.Z) < z.tam.Z / 2 + 4
end
function M.naZona(): number
	local n, soltos = 0, workspace:FindFirstChild("Soltos")
	for _, m in if soltos then soltos:GetChildren() else {} do
		if m:GetAttribute("Tipo") == "Caixa" and zona((m :: Model):GetPivot().Position) then
			n += 1
		end
	end
	return n
end
function M.chegando(): boolean
	return caminhao ~= nil
end
-- Do mais em falta para o mais abastecido, contando prateleira, palete e caixas pelo chão.
local function maisEmFalta(): { string }
	local tem: { [string]: number } = {}
	for _, p in Produtos.lista do
		if S.Estoque.liberado(p.id) then
			local palete = S.Estoque.palete(p.id)
			local q = S.Estoque.prateleira(p.id):GetAttribute("Estoque")
			tem[Produtos.insumo(p.id)] = q / p.porCaixa + (if palete then palete:GetAttribute("Estoque") * 0.8 else 0) + rng:NextNumber(0, 0.6)
		end
	end
	for _, m in workspace.Soltos:GetChildren() do
		local id = m:GetAttribute("Tipo") == "Caixa" and m:GetAttribute("Produto")
		if id and tem[id] then
			tem[id] += 0.8
		end
	end
	local r = {}
	for id in tem do
		table.insert(r, id)
	end
	table.sort(r, function(a, b)
		return tem[a] < tem[b]
	end)
	return r
end
local function porta(aberta: boolean)
	local mapa = workspace:FindFirstChild("Mercado")
	local d = mapa and mapa:FindFirstChild("PortaDoca")
	if d then
		d:SetAttribute("Aberta", aberta)
		for _, x in d:GetDescendants() do
			if x:IsA("BasePart") and x:GetAttribute("Colide") ~= false then
				x.CanCollide = not aberta
			end
		end
	end
end
local function dirigir(m: Model, destino: Vector3, seg: number, estilo: Enum.EasingDirection)
	local corpo = m.PrimaryPart :: BasePart
	local alvo = CFrame.new(destino) * (m:GetPivot():ToObjectSpace(corpo.CFrame))
	TweenService:Create(corpo, TweenInfo.new(seg, Enum.EasingStyle.Quad, estilo), { CFrame = alvo }):Play()
	task.wait(seg)
end
function M.chegar(mult: number?, atrasada: boolean?): boolean
	if not S.Estado.emTurno() or caminhao then
		return false
	end
	local meu = turno
	local m = Modelos.caminhao()
	local corpo = m.PrimaryPart :: BasePart
	corpo.Anchored = true
	m:PivotTo(CFrame.new(Layout.caminhao.longe))
	m.Name = "Caminhao"
	m.Parent = workspace
	caminhao = m
	task.spawn(function()
		dirigir(m, Layout.caminhao.parado, 3.2, Enum.EasingDirection.Out)
		if turno ~= meu then
			return
		end
		porta(true)
		efeito("buzina", Layout.caminhao.parado + Vector3.new(0, 6, 10))
		Rede.remoto("Aviso"):FireAllClients(if atrasada
			then { texto = "ENTREGA DOBRADA!", sub = "O motorista se perdeu ontem e trouxe tudo hoje", cor = "caos", dur = 3.5 }
			else { texto = "Chegou entrega!", sub = "Caixas voando na doca do depósito", cor = "info", dur = 3 })
		task.wait(0.7)
		local falta = maisEmFalta()
		local n = math.floor((Config.CAIXAS_POR_ENTREGA + #Players:GetPlayers() - 1) * (mult or 1) + 0.5)
		for i = 1, n do
			if turno ~= meu or #falta == 0 then
				return
			end
			-- metade mais vazia da lista, com repetição do campeão da falta
			local id = falta[(i - 1) % math.max(1, math.ceil(#falta * 0.6)) + 1]
			local x = rng:NextNumber(-3, 3)
			S.Estoque.soltarCaixa(id, Produtos.porId[id].porCaixa, CFrame.new(x, 5.2, -67.5) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Vector3.new(x * 0.8 + rng:NextNumber(-3, 3), rng:NextNumber(9, 17), rng:NextNumber(13, 24)), nil, true)
			efeito("ploc", Vector3.new(x, 5, -67))
			task.wait(if atrasada then 0.22 else 0.4)
		end
		task.wait(1)
		if turno ~= meu then
			return
		end
		porta(false)
		dirigir(m, Layout.caminhao.longe, 3.5, Enum.EasingDirection.In)
		if turno == meu then
			m:Destroy()
			caminhao = nil
		end
	end)
	return true
end
function M.aoIniciarTurno()
	turno += 1
	local meu = turno
	task.spawn(function()
		task.wait(PRIMEIRA)
		while turno == meu do
			if M.naZona() < LOTADO then
				M.chegar(1)
			end
			task.wait(Config.INTERVALO_ENTREGA)
		end
	end)
end
function M.aoTerminarTurno()
	turno += 1
	if caminhao then
		caminhao:Destroy()
		caminhao = nil
	end
	porta(false)
end
return M
