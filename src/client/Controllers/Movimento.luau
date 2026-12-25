-- Corpo do jogador local: velocidade conforme o que faz, escorregões em poça e tombos cômicos que levantam sozinhos.
-- API: tombar(vel, dur, motivo) -> boolean, caido() -> boolean
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local CargaS = require(RS.Shared.Carga)
local Config = require(RS.Shared.Config)
local Rede = require(RS.Shared.Rede)
local C = require(script.Parent.Parent.Contexto)
local M = {}
local eu = Players.LocalPlayer
local IMUNE = 2.5 -- segundos sem cair de novo depois de levantar
local ESCORREGA = 8 -- abaixo desta velocidade dá para atravessar a poça na ponta dos pés
local PLANO = Vector3.new(1, 0, 1)
local estado: Instance
local caindo, imuneAte, vez = false, 0, 0

local function corpo(): (Humanoid?, BasePart?)
	local char = eu.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if h and r and h.Health > 0 then
		return h, r
	end
	return nil, nil
end
function M.caido(): boolean
	return caindo
end
function M.tombar(vel: Vector3, dur: number, motivo: string): boolean
	local h, r = corpo()
	if not h or not r or caindo or os.clock() < imuneAte or eu:GetAttribute("Caixa") then
		return false
	end
	caindo = true
	vez += 1
	local meu = vez
	dur *= 1 - 0.18 * (estado:GetAttribute("M_piso") or 0)
	h.PlatformStand = true
	r.AssemblyLinearVelocity = vel
	local eixo = if vel.Magnitude > 1 then Vector3.yAxis:Cross(vel.Unit) else r.CFrame.RightVector
	r.AssemblyAngularVelocity = eixo * 9 + Vector3.new(0, math.random(-4, 4), 0)
	if dur >= 1 or motivo == "poca" then
		Rede.remoto("Tombo"):FireServer(motivo)
	end
	if C.Audio then
		C.Audio.tocar("tombo", r.Position)
	end
	if C.Efeitos then
		C.Efeitos.tocar("poeira", r.Position, {})
		C.Efeitos.flutuar(if motivo == "poca" then "ESCORREGOU!" else "AI!", r.Position + Vector3.new(0, 3, 0), { cor = Color3.fromRGB(255, 246, 220) })
	end
	if C.Camera then
		C.Camera.tremer(0.4)
		C.Camera.vibrar(0.7, 0.25)
	end
	task.delay(dur, function()
		if meu ~= vez then
			return
		end
		caindo = false
		imuneAte = os.clock() + IMUNE
		local h2, r2 = corpo()
		if h2 and r2 then
			-- de pé, olhando para onde já olhava: sem isso o corpo pode levantar enfiado no chão
			local olha = r2.CFrame.LookVector * PLANO
			olha = if olha.Magnitude > 0.1 then olha.Unit else -Vector3.zAxis
			r2.AssemblyAngularVelocity = Vector3.zero
			r2.CFrame = CFrame.lookAt(r2.Position + Vector3.new(0, 1.2, 0), r2.Position + Vector3.new(0, 1.2, 0) + olha)
			h2.PlatformStand = false
			h2:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
	return true
end
local function velocidade(): number
	local agora = workspace:GetServerTimeNow()
	if eu:GetAttribute("Empurrando") then
		return if agora < (eu:GetAttribute("TurboAte") or 0) then Config.VELOCIDADE_TURBO else Config.VELOCIDADE + 1
	end
	local c = CargaS.ler(eu:GetAttribute("Carga"))
	if c and c.tipo == "caixa" then
		return Config.VELOCIDADE - 2.5
	elseif c and c.tipo == "galinha" then
		return Config.VELOCIDADE + 1.5 -- ninguém anda devagar com uma galinha
	end
	return Config.VELOCIDADE
end
local function tique()
	local h, r = corpo()
	if not h or not r or caindo then
		return
	end
	local v = velocidade()
	if math.abs(h.WalkSpeed - v) > 0.05 then
		h.WalkSpeed = v
	end
	local empurra = eu:GetAttribute("Empurrando") == true
	h.JumpPower = if empurra then 0 else 42
	local rapidez = (r.AssemblyLinearVelocity * PLANO).Magnitude
	if os.clock() < imuneAte or rapidez < ESCORREGA or h.FloorMaterial == Enum.Material.Air or eu:GetAttribute("Carga") == "esfregao" then
		return
	end
	for _, m in CollectionService:GetTagged("Interativo") do
		if m:GetAttribute("Tipo") == "Poca" and m:IsA("Model") then
			local d = (m:GetPivot().Position - r.Position) * PLANO
			if d.Magnitude < (m:GetAttribute("Raio") or 2) * 0.9 then
				M.tombar(r.AssemblyLinearVelocity * PLANO * 1.3 + Vector3.new(0, 22, 0), 1.4, "poca")
				return
			end
		end
	end
end
function M.iniciar()
	estado = RS:WaitForChild("Estado")
	Rede.remoto("Empurrao").OnClientEvent:Connect(function(vel, dur)
		if typeof(vel) == "Vector3" and vel == vel then
			M.tombar(if vel.Magnitude > 70 then vel.Unit * 70 else vel, math.clamp(tonumber(dur) or 1.4, 0.4, 2.5), "empurrao")
		end
	end)
	eu.CharacterAdded:Connect(function()
		caindo, imuneAte = false, os.clock() + 1
		vez += 1
	end)
	eu:GetAttributeChangedSignal("TurboAte"):Connect(function()
		if (eu:GetAttribute("TurboAte") or 0) > workspace:GetServerTimeNow() and C.Camera then
			C.Camera.zoom(14, Config.TURBO_DURACAO)
		end
	end)
	local soma = 0
	RunService.Heartbeat:Connect(function(dt)
		soma += dt
		if soma >= 0.08 then
			soma = 0
			tique()
		end
	end)
end
return M
