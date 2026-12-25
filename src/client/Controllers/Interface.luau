-- Orquestra as telas: mede a janela, liga os remotes às telas certas e decide o que some quando algo abre por cima.
-- API: menuAberto() -> boolean
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Rede = require(RS.Shared.Rede)
local UI = script.Parent.Parent.UI
local Kit = require(UI.Kit)
local Hud = require(UI.Hud)
local Prancheta = require(UI.Prancheta)
local Turno = require(UI.Turno)
local Caixa = require(UI.Caixa)
local Loja = require(UI.Loja)
local M = {}
local eu = Players.LocalPlayer

function M.menuAberto(): boolean
	return Loja.aberta()
end
local function cobertura()
	local loja = Loja.aberta()
	Hud.discreto(loja)
	Prancheta.discreto(loja or Caixa.aberto())
	Turno.discreto(loja)
end
function M.iniciar()
	-- A tela já é cheia: some com o que não usamos (mochila, vida e lista; o ranking aparece no fim do turno).
	task.spawn(function()
		for _, t in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.PlayerList } do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
		end
	end)
	Kit.reduzido = GuiService.ReducedMotionEnabled
	-- Uma tela vazia na área segura diz quanto espaço existe de verdade.
	local regua = Kit.novo("ScreenGui", { Name = "Regua", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = eu:WaitForChild("PlayerGui") })
	Kit.medir(regua.AbsoluteSize)
	Hud.montar(Loja.abrir)
	Prancheta.montar()
	Turno.montar()
	Caixa.montar()
	Loja.montar()
	Loja.aoAlternar = cobertura
	local function medir()
		Kit.medir(regua.AbsoluteSize)
		cobertura()
	end
	regua:GetPropertyChangedSignal("AbsoluteSize"):Connect(medir)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(medir)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(medir)
	medir()

	Rede.remoto("Tarefas").OnClientEvent:Connect(function(d)
		if type(d) == "table" then
			Prancheta.dados(d)
			Hud.pedido(d.pedido)
			if Loja.aberta() then
				Hud.discreto(true)
			end
		end
	end)
	Rede.remoto("Aviso").OnClientEvent:Connect(Prancheta.aviso)
	Rede.remoto("Resumo").OnClientEvent:Connect(function(r)
		Loja.fechar()
		Turno.resumo(r)
	end)
	Rede.remoto("Perfil").OnClientEvent:Connect(function(p)
		if type(p) == "table" then
			Hud.perfil(p)
			Loja.perfil(p)
		end
	end)
	Rede.remoto("EstadoCaixa").OnClientEvent:Connect(cobertura)
	Rede.remoto("Efeito").OnClientEvent:Connect(function(nome)
		if nome == "abrirLoja" and not Loja.aberta() then
			Loja.abrir()
		end
	end)
	UserInputService.InputBegan:Connect(function(i, processado)
		if UserInputService:GetFocusedTextBox() or eu:GetAttribute("Caixa") then
			return
		end
		if i.KeyCode == Enum.KeyCode.M and not processado or i.KeyCode == Enum.KeyCode.DPadUp and not Loja.aberta() then
			Kit.som("abrir")
			Loja.abrir()
		elseif i.KeyCode == Enum.KeyCode.ButtonB and Loja.aberta() then
			Loja.fechar()
		end
	end)
	local soma = 0
	RunService.RenderStepped:Connect(function(dt)
		Prancheta.quadro()
		soma += dt
		if soma >= 0.1 then
			soma = 0
			local agora = workspace:GetServerTimeNow()
			Hud.tique(agora)
			Prancheta.tique()
			Caixa.tique(agora)
		end
	end)
end
return M
