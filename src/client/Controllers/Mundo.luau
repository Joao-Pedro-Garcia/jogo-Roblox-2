-- O prédio reage: portas automáticas, doca, luzes e apagão, luz dos caixas, telefone, disjuntor e clima de luz da loja.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local C = require(script.Parent.Parent.Contexto)
local M = {}
local eu = Players.LocalPlayer
local rgb = Color3.fromRGB
local estado: Instance
local mapa: Instance

local function tween(i: Instance, seg: number, props: any, estilo: Enum.EasingStyle?)
	TweenService:Create(i, TweenInfo.new(seg, estilo or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
local function novo(classe: string, props: { [string]: any }, pai: Instance): any
	local i = Instance.new(classe) :: any
	for k, v in props do
		i[k] = v
	end
	i.Parent = pai
	return i
end

-- ===== Portas da frente =====
local function alguemPerto(pos: Vector3, raio: number): boolean
	for _, p in Players:GetPlayers() do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and ((r.Position - pos) * Vector3.new(1, 0, 1)).Magnitude < raio then
			return true
		end
	end
	return C.Clientes ~= nil and C.Clientes.perto(pos, raio)
end
local function portas()
	local lista = {}
	for _, m in mapa:WaitForChild("Portas"):GetChildren() do
		local e, d = m:WaitForChild("FolhaE") :: BasePart, m:WaitForChild("FolhaD") :: BasePart
		table.insert(lista, { e = e, d = d, ce = e.CFrame, cd = d.CFrame, pos = (e.Position + d.Position) / 2, aberta = false })
	end
	while true do
		task.wait(0.15)
		for _, p in lista do
			local abrir = alguemPerto(p.pos, 9)
			if abrir ~= p.aberta then
				p.aberta = abrir
				local s = Vector3.new(if abrir then 4.3 else 0, 0, 0)
				tween(p.e, 0.3, { CFrame = p.ce - s })
				tween(p.d, 0.3, { CFrame = p.cd + s })
				if abrir and C.Audio then
					C.Audio.tocar("porta", p.pos)
				end
			end
		end
	end
end
local function doca()
	local m = mapa:WaitForChild("PortaDoca")
	local fechado: { [BasePart]: CFrame } = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			fechado[p] = p.CFrame
		end
	end
	local function pintar()
		local sobe = Vector3.new(0, if m:GetAttribute("Aberta") then 11.6 else 0, 0)
		for p, cf in fechado do
			tween(p, 0.8, { CFrame = cf + sobe })
		end
	end
	m:GetAttributeChangedSignal("Aberta"):Connect(pintar)
	pintar()
end

-- ===== Luz =====
local cor: ColorCorrectionEffect
local function lanterna(ligada: boolean)
	local cabeca = eu.Character and eu.Character:FindFirstChild("Head")
	local l = cabeca and cabeca:FindFirstChild("Lanterna")
	if ligada and cabeca and not l then
		novo("SpotLight", { Name = "Lanterna", Range = 46, Angle = 75, Brightness = 5, Color = rgb(255, 244, 205), Face = Enum.NormalId.Front }, cabeca)
	elseif l and not ligada then
		l:Destroy()
	end
end
local function energia()
	local escuro = estado:GetAttribute("Apagao") == true
	for _, l in mapa.Luzes:GetChildren() do
		if l:IsA("BasePart") then
			l.Material = if escuro then Enum.Material.SmoothPlastic else Enum.Material.Neon
			l.Color = if escuro then rgb(70, 72, 84) else rgb(255, 248, 220)
			for _, x in l:GetChildren() do
				if x:IsA("Light") then
					x.Enabled = not escuro
				end
			end
		end
	end
	tween(Lighting, 0.4, {
		Brightness = if escuro then 0.15 else 2.4, ClockTime = if escuro then 19.4 else 10.5,
		Ambient = if escuro then rgb(28, 30, 52) else rgb(122, 112, 104), OutdoorAmbient = if escuro then rgb(34, 38, 66) else rgb(150, 144, 134),
	})
	tween(cor, 0.4, { Saturation = if escuro then -0.25 else 0.12, Contrast = if escuro then 0.12 else 0.06, TintColor = if escuro then rgb(170, 186, 255) else rgb(255, 252, 244) })
	lanterna(escuro)
end
local function clima()
	novo("Atmosphere", { Density = 0.26, Offset = 0.2, Color = rgb(214, 232, 255), Decay = rgb(255, 224, 180), Glare = 0, Haze = 1.1 }, Lighting)
	novo("BloomEffect", { Intensity = 0.35, Size = 18, Threshold = 1.4 }, Lighting)
	cor = novo("ColorCorrectionEffect", { Name = "CorDaLoja", Saturation = 0.12, Contrast = 0.06, TintColor = rgb(255, 252, 244) }, Lighting)
end

-- ===== Aparelhos =====
local function registradora(m: Instance)
	local luz = m:WaitForChild("Luz") :: BasePart
	local function pintar()
		luz.Color = if m:GetAttribute("Travado") then rgb(255, 60, 50) elseif m:GetAttribute("Automatico") or (m:GetAttribute("Operador") or 0) ~= 0 then rgb(90, 230, 110) else rgb(120, 126, 140)
		for _, x in m:GetChildren() do
			if x.Name == "OlhoRobo" and x:IsA("BasePart") then
				x.Color = if m:GetAttribute("Travado") then rgb(255, 80, 60) else rgb(130, 240, 255)
			end
		end
	end
	m:GetAttributeChangedSignal("Travado"):Connect(pintar)
	m:GetAttributeChangedSignal("Operador"):Connect(pintar)
	pintar()
end
local function telefone()
	local m = mapa:WaitForChild("Telefone")
	local fone = m:WaitForChild("Fone") :: BasePart
	local base = fone.CFrame
	m:GetAttributeChangedSignal("Tocando"):Connect(function()
		while m:GetAttribute("Tocando") do
			local t = os.clock()
			fone.CFrame = if t % 1.4 < 0.8 then base * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.sin(t * 60) * 0.2) else base
			task.wait()
		end
		fone.CFrame = base
	end)
end
local function disjuntor()
	local m = mapa:WaitForChild("Disjuntor")
	local alavanca, led = m:WaitForChild("Alavanca") :: BasePart, m:FindFirstChild("LedEnergia") :: BasePart?
	local base = alavanca.CFrame
	m:GetAttributeChangedSignal("Desligado"):Connect(function()
		local off = m:GetAttribute("Desligado")
		tween(alavanca, 0.15, { CFrame = if off then base - Vector3.new(0, 1.1, 0) else base }, Enum.EasingStyle.Back)
		if led then
			led.Color = if off then rgb(255, 60, 50) else rgb(90, 230, 110)
		end
	end)
end
function M.iniciar()
	estado = RS:WaitForChild("Estado")
	mapa = workspace:WaitForChild("Mercado")
	mapa:WaitForChild("Luzes")
	clima()
	task.spawn(portas)
	doca()
	for _, m in mapa:WaitForChild("Caixas"):GetChildren() do
		task.spawn(registradora, m)
	end
	telefone()
	disjuntor()
	estado:GetAttributeChangedSignal("Apagao"):Connect(energia)
	eu.CharacterAdded:Connect(function(char)
		char:WaitForChild("Head", 8)
		lanterna(estado:GetAttribute("Apagao") == true)
	end)
	energia()
end
return M
