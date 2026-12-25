-- Desenha a mercadoria: o servidor só guarda números (Estoque) e aqui eles viram produto na prateleira e caixa no palete.
-- Também cuida dos tapumes, da prateleira bamba ou desabada, da geladeira pifada e da porta do forno.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Modelos = require(RS.Shared.Modelos)
local Produtos = require(RS.Shared.Produtos)
local C = require(script.Parent.Parent.Contexto)
local M = {}
local VAGAS = 24
type Movel = { m: Model, vagas: { BasePart }, itens: { Model }, n: number, base: CFrame, criar: () -> Model, caixa: boolean }
local pulando: { [Model]: number } = {} -- acabou de aparecer: cresce com um "pop"
local tremendo: { [Movel]: boolean } = {}
local POP = 0.22

local function quantos(x: Movel): number
	local q = x.m:GetAttribute("Estoque") or 0
	if x.m:GetAttribute("Bloqueada") then
		return 0
	end
	local cap = x.m:GetAttribute("Capacidade") or #x.vagas
	if cap > #x.vagas and q > 0 then
		q = math.max(1, math.floor(q / cap * #x.vagas + 0.5))
	end
	return math.clamp(q, 0, #x.vagas)
end
local function mostrar(x: Movel, animado: boolean)
	local n = quantos(x)
	for i = x.n + 1, n do
		local item = x.itens[i]
		if not item then
			item = Modelos.fixar(x.criar())
			x.itens[i] = item
		end
		item:ScaleTo(1)
		item:PivotTo(x.vagas[i].CFrame)
		item.Parent = x.m
		if animado then
			pulando[item] = os.clock() + (i - x.n - 1) * 0.05
		end
	end
	for i = n + 1, x.n do
		pulando[x.itens[i]] = nil
		x.itens[i].Parent = nil
	end
	x.n = n
end
local function vagasDe(m: Model, padrao: string, n: number): { BasePart }
	local pasta, r = m:WaitForChild("Vagas"), {}
	for i = 1, n do
		r[i] = pasta:WaitForChild(string.format(padrao, i)) :: BasePart
	end
	return r
end
local function tapume(m: Model)
	local t = m:FindFirstChild("Tapume")
	if not t then
		return
	end
	local fechada = m:GetAttribute("Bloqueada") == true
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if fechada then 0 else 1
			d.CanCollide = fechada
		elseif d:IsA("SurfaceGui") then
			d.Enabled = fechada
		end
	end
end
local function postura(x: Movel)
	local m = x.m
	if m:GetAttribute("Tremendo") or m:GetAttribute("Defeito") then
		tremendo[x] = true
	else
		tremendo[x] = nil
		m:PivotTo(if m:GetAttribute("Desabada") then x.base * CFrame.Angles(0, 0, math.rad(5)) * CFrame.new(0, -0.35, 0) else x.base)
	end
end
local function movel(m: Model, caixa: boolean): Movel
	local id = m:GetAttribute("Produto")
	local x: Movel = {
		m = m, vagas = vagasDe(m, if caixa then "V%d" else "V%02d", if caixa then 8 else VAGAS), itens = {}, n = 0, base = m:GetPivot(), caixa = caixa,
		criar = function()
			return if caixa then Modelos.caixa(id, Produtos.porId[id].porCaixa) else Modelos.produto(id)
		end,
	}
	local function mudou()
		mostrar(x, true)
	end
	m:GetAttributeChangedSignal("Estoque"):Connect(mudou)
	m:GetAttributeChangedSignal("Capacidade"):Connect(mudou)
	m:GetAttributeChangedSignal("Bloqueada"):Connect(function()
		mudou()
		tapume(m)
	end)
	mostrar(x, false)
	tapume(m)
	if not caixa then
		for _, a in { "Tremendo", "Desabada", "Defeito" } do
			m:GetAttributeChangedSignal(a):Connect(function()
				postura(x)
			end)
		end
		postura(x)
	end
	return x
end
local function forno(m: Model)
	local porta = m:WaitForChild("Porta") :: BasePart
	local brasa = m:FindFirstChild("Brasa") :: BasePart?
	local fumaca = m:FindFirstChild("Emissor", true) :: ParticleEmitter?
	local fechada = porta.CFrame
	local function pintar()
		local e = m:GetAttribute("Estado")
		TweenService:Create(porta, TweenInfo.new(0.35, Enum.EasingStyle.Back), { CFrame = if e == "assando" then fechada else fechada + Vector3.new(0, 3, 0) }):Play()
		if brasa then
			brasa.Color = if e == "queimado" then Color3.fromRGB(255, 60, 20) elseif e == "pronto" then Color3.fromRGB(255, 210, 60) else Color3.fromRGB(255, 110, 30)
		end
		if fumaca then
			fumaca.Enabled = e == "queimado"
		end
	end
	m:GetAttributeChangedSignal("Estado"):Connect(pintar)
	pintar()
end
function M.iniciar()
	local mapa = workspace:WaitForChild("Mercado")
	for _, m in mapa:WaitForChild("Prateleiras"):GetChildren() do
		task.spawn(movel, m, false)
	end
	for _, m in mapa:WaitForChild("Paletes"):GetChildren() do
		task.spawn(movel, m, true)
	end
	task.spawn(forno, mapa:WaitForChild("Forno"))
	local faisca = 0
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for item, desde in pulando do
			local k = (t - desde) / POP
			if k >= 1 then
				pulando[item] = nil
				item:ScaleTo(1)
			elseif k > 0 then
				item:ScaleTo(math.max(0.15, 1 + 2.7 * (k - 1) ^ 3 + 1.7 * (k - 1) ^ 2)) -- passa um pouco e volta
			else
				item:ScaleTo(0.15)
			end
		end
		for x in tremendo do
			local f = if x.m:GetAttribute("Tremendo") then 1 else 0.35
			x.m:PivotTo(x.base * CFrame.new(math.sin(t * 43) * 0.09 * f, 0, 0) * CFrame.Angles(0, 0, math.sin(t * 31) * 0.035 * f))
			if t > faisca and C.Efeitos then
				faisca = t + 0.7
				C.Efeitos.tocar("poeira", x.base.Position + Vector3.new(0, 2, 0), {})
			end
		end
	end)
end
return M
