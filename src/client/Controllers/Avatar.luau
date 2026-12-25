-- Uniforme (avental por cima da roupa), chapéu e título de todos os jogadores. Tudo local, preso ao corpo por solda.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Modelos = require(RS.Shared.Modelos)
local M = {}
local V, CF = Vector3.new, CFrame.new
local rgb = Color3.fromRGB
local AZUL, AMARELO = rgb(34, 38, 75), rgb(255, 210, 31)
local vestidos: { [Player]: { Instance } } = {}
local vez: { [Player]: number } = {}

local function despir(p: Player)
	for _, i in vestidos[p] or {} do
		i:Destroy()
	end
	vestidos[p] = {}
end
local function prender(p: Player, m: Model, membro: BasePart, cf: CFrame)
	m:PivotTo(membro.CFrame * cf)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
		end
	end
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = membro, m.PrimaryPart
	w.Parent = m.PrimaryPart
	m.Parent = membro.Parent
	table.insert(vestidos[p], m)
end
local function avental(item: any, tronco: BasePart): Model
	local m = Instance.new("Model")
	m.Name = "Avental"
	local t = tronco.Size
	local corpo = Modelos.bloco(m, "Peito", V(t.X * 0.62, t.Y * 0.62, 0.1), CF(0, t.Y * 0.1, -t.Z / 2 - 0.07), item.cor)
	m.PrimaryPart = corpo
	Modelos.bloco(m, "Saia", V(t.X * 0.96, t.Y * 0.56, 0.12), CF(0, -t.Y * 0.44, -t.Z / 2 - 0.08), item.cor)
	Modelos.bloco(m, "Barra", V(t.X * 0.98, t.Y * 0.08, 0.14), CF(0, -t.Y * 0.71, -t.Z / 2 - 0.08), item.cor2)
	Modelos.bloco(m, "Bolso", V(t.X * 0.42, t.Y * 0.22, 0.1), CF(0, -t.Y * 0.4, -t.Z / 2 - 0.16), item.cor2)
	Modelos.bloco(m, "Cinto", V(t.X * 1.04, t.Y * 0.1, t.Z * 1.08), CF(0, -t.Y * 0.18, 0), item.cor2)
	for _, s in { -1, 1 } do
		Modelos.bloco(m, "Alca", V(0.2, 0.1, t.Z * 1.1), CF(s * t.X * 0.24, t.Y * 0.5, 0), item.cor2)
		Modelos.bloco(m, "AlcaTras", V(0.2, t.Y * 0.66, 0.1), CF(s * t.X * 0.24, t.Y * 0.18, t.Z / 2 + 0.05), item.cor2)
	end
	local cracha = Modelos.bloco(m, "Cracha", V(t.X * 0.24, t.Y * 0.16, 0.06), CF(t.X * 0.16, t.Y * 0.28, -t.Z / 2 - 0.15), rgb(255, 246, 220))
	Modelos.bloco(m, "CrachaLinha", V(cracha.Size.X * 0.7, cracha.Size.Y * 0.2, 0.08), cracha.CFrame, rgb(228, 38, 44))
	for _, d in m:GetChildren() do
		if d ~= corpo and d:IsA("BasePart") then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = corpo, d
			w.Parent = corpo
		end
	end
	corpo.PivotOffset = corpo.CFrame:Inverse() -- pivô no centro do tronco
	return m
end
local function vestir(p: Player)
	vez[p] = (vez[p] or 0) + 1
	local minha = vez[p]
	local char = p.Character
	if not char then
		return despir(p)
	end
	local cabeca = char:WaitForChild("Head", 8) :: BasePart?
	local tronco = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if vez[p] ~= minha or p.Character ~= char or not cabeca or not tronco then
		return
	end
	despir(p)
	local uniforme = Cosmeticos.porId[p:GetAttribute("Uniforme") or ""] or Cosmeticos.porId.u_padrao
	prender(p, avental(uniforme, tronco), tronco, CF())
	local chapeu = Modelos.chapeu(p:GetAttribute("Chapeu") or "h_nenhum")
	if chapeu then
		chapeu:ScaleTo(math.clamp(cabeca.Size.Y / 1.2, 0.7, 1.6))
		prender(p, chapeu, cabeca, CF(0, cabeca.Size.Y / 2, 0))
	end
	local titulo = p:GetAttribute("Titulo") or ""
	if titulo ~= "" then
		local g = Instance.new("BillboardGui")
		g.Name = "Titulo"
		g.Adornee = cabeca
		g.Size = UDim2.fromOffset(200, 22)
		g.StudsOffsetWorldSpace = V(0, 3.1, 0)
		g.MaxDistance = 55
		g.LightInfluence = 0
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.LuckiestGuy
		t.TextSize = 16
		t.TextColor3 = AMARELO
		t.Text = titulo
		local s = Instance.new("UIStroke")
		s.Color = AZUL
		s.Thickness = 2
		s.Parent = t
		t.Parent = g
		g.Parent = cabeca
		table.insert(vestidos[p], g)
	end
end
function M.iniciar()
	local function entrou(p: Player)
		vestidos[p] = {}
		local function agendar()
			task.spawn(vestir, p)
		end
		p.CharacterAdded:Connect(agendar)
		p.CharacterAppearanceLoaded:Connect(agendar) -- as peças do corpo podem ter sido trocadas
		for _, a in { "Uniforme", "Chapeu", "Titulo" } do
			p:GetAttributeChangedSignal(a):Connect(agendar)
		end
		agendar()
	end
	Players.PlayerAdded:Connect(entrou)
	Players.PlayerRemoving:Connect(function(p)
		despir(p)
		vestidos[p], vez[p] = nil, nil
	end)
	for _, p in Players:GetPlayers() do
		entrou(p)
	end
end
return M
