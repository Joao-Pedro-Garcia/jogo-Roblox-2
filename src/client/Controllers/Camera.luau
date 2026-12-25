-- Tremida e "soco" de zoom da câmera, vibração do controle. Moderados, e a câmera fica parada com Movimento Reduzido.
-- API: tremer(forca 0..1, pos?), zoom(graus, tempo), vibrar(forca, tempo?), perto(pos, raio?) -> 0..1
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local M = {}
local FOV = 70
local trauma = 0
local base: CFrame?, aplicado: CFrame? = nil, nil
local vezZoom, vezVibra = 0, 0

-- 1 em cima do jogador, caindo até 0 em `raio` studs. Sem posição = acontece com ele mesmo.
function M.perto(pos: Vector3?, raio: number?): number
	local char = Players.LocalPlayer.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not pos or not raiz then
		return if pos then 0 else 1
	end
	return math.clamp(1 - math.max(0, (pos - raiz.Position).Magnitude - 6) / (raio or 55), 0, 1)
end
function M.tremer(forca: number, pos: Vector3?)
	if not GuiService.ReducedMotionEnabled then
		trauma = math.min(1, trauma + forca * M.perto(pos))
	end
end
function M.zoom(graus: number, tempo: number)
	local cam = workspace.CurrentCamera
	if not cam or GuiService.ReducedMotionEnabled then
		return
	end
	vezZoom += 1
	local vez = vezZoom
	TweenService:Create(cam, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = FOV + graus }):Play()
	task.delay(tempo, function()
		if vez == vezZoom then
			TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { FieldOfView = FOV }):Play()
		end
	end)
end
function M.vibrar(forca: number, tempo: number?)
	local controle = UserInputService:GetLastInputType()
	if not string.find(controle.Name, "^Gamepad") or not HapticService:IsVibrationSupported(controle) then
		return
	end
	vezVibra += 1
	local vez = vezVibra
	HapticService:SetMotor(controle, Enum.VibrationMotor.Large, math.clamp(forca, 0, 1))
	task.delay(tempo or 0.16, function()
		if vez == vezVibra then
			HapticService:SetMotor(controle, Enum.VibrationMotor.Large, 0)
		end
	end)
end
function M.iniciar()
	-- A câmera padrão parte do CFrame do quadro anterior: a tremida precisa sair antes dela rodar, senão a mira deriva.
	RunService:BindToRenderStep("MercadoTremidaTira", Enum.RenderPriority.Camera.Value - 1, function()
		local cam = workspace.CurrentCamera
		if base and aplicado and cam and (cam.CFrame.Position - aplicado.Position).Magnitude < 0.01 then
			cam.CFrame = base
		end
		base, aplicado = nil, nil
	end)
	RunService:BindToRenderStep("MercadoTremidaPoe", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local cam = workspace.CurrentCamera
		if trauma <= 0 or not cam then
			return
		end
		local k, t = trauma * trauma, os.clock() * 13
		local function ruido(semente: number): number
			return math.noise(t, semente * 7.31, 0.5) * 2
		end
		base = cam.CFrame
		aplicado = cam.CFrame
			* CFrame.new(ruido(1) * 0.45 * k, ruido(2) * 0.45 * k, 0)
			* CFrame.Angles(math.rad(ruido(3) * 1.6 * k), math.rad(ruido(4) * 1.6 * k), math.rad(ruido(5) * 2.2 * k))
		cam.CFrame = aplicado :: CFrame
		trauma = math.max(0, trauma - dt * 1.5)
	end)
end
return M
