-- Figuras das telas: produto e acessório em 3D (ViewportFrame com os modelos do jogo), rosto do jogador e o "visto".
local RS = game:GetService("ReplicatedStorage")
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Modelos = require(RS.Shared.Modelos)
local Kit = require(script.Parent.Kit)
local M = {}
local cor, quadro, texto, novo = Kit.cor, Kit.quadro, Kit.texto, Kit.novo

-- Modelo dentro de uma janela 3D, enquadrado pelo tamanho. `giro` em graus.
function M.janela(m: Model, tam: number, giro: number?, sobe: number?): ViewportFrame
	local v = novo("ViewportFrame", { Name = "Janela", Size = UDim2.fromOffset(tam, tam), Ambient = Color3.fromRGB(190, 186, 180), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.6, -1, 0.5) })
	local cf, t = m:GetBoundingBox()
	local raio = t.Magnitude / 2
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local dir = CFrame.Angles(0, math.rad(giro or 28), 0) * CFrame.Angles(math.rad(-(sobe or 16)), 0, 0)
	-- frente do modelo é -Z: a câmera fica desse lado
	cam.CFrame = CFrame.lookAt(cf.Position + (dir * CFrame.new(0, 0, -raio * 3.5)).Position, cf.Position)
	cam.Parent = v
	m.Parent = v
	v.CurrentCamera = cam
	return v
end
function M.produto(id: string, tam: number): GuiObject
	local ok, m = pcall(Modelos.produto, id)
	if ok then
		return M.janela(m, tam, 24)
	end
	return texto({ Text = "?", Estilo = "titulo", TextSize = tam * 0.7, Size = UDim2.fromOffset(tam, tam) })
end
function M.cosmetico(id: string, tam: number): GuiObject
	local item = Cosmeticos.porId[id]
	local m: Model? = nil
	if item.cat == "chapeu" then
		m = Modelos.chapeu(id)
	elseif item.cat == "carrinho" then
		m = Modelos.carrinho(id)
	elseif item.cat == "ferramenta" then
		m = Modelos.esfregao(item.cor)
	end
	if m then
		return M.janela(m, tam, if item.cat == "carrinho" then 38 else 24)
	end
	if item.cat == "uniforme" then -- avental recortado em papel
		local f = quadro({ Size = UDim2.fromOffset(tam, tam) })
		local function parte(x: number, y: number, w: number, h: number, c: Color3, r: number)
			quadro({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), BackgroundColor3 = c, Parent = f }, { Kit.canto(r), Kit.contorno(3) })
		end
		parte(0.37, 0.05, 0.08, 0.3, item.cor2, 2)
		parte(0.63, 0.05, 0.08, 0.3, item.cor2, 2)
		parte(0.5, 0.26, 0.42, 0.3, item.cor, 4)
		parte(0.5, 0.5, 0.7, 0.42, item.cor, 8)
		parte(0.5, 0.46, 0.76, 0.09, item.cor2, 2)
		parte(0.5, 0.62, 0.34, 0.16, item.cor2, 4)
		return f
	end
	return texto({ Text = "🚫", TextSize = tam * 0.5, Size = UDim2.fromOffset(tam, tam) })
end
function M.rosto(userId: number, tam: number): Frame
	local f = quadro({ Name = "Rosto", Size = UDim2.fromOffset(tam, tam), BackgroundColor3 = cor.amarelo }, { Kit.canto(6), Kit.contorno(3) })
	if userId > 0 then
		novo("ImageLabel", { Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`, Parent = f }, { Kit.canto(6) })
	else
		texto({ Text = "🙂", TextSize = tam * 0.6, Size = UDim2.fromScale(1, 1), Parent = f })
	end
	return f
end
-- Marca de "feito" por cima de uma célula.
function M.visto(cela: GuiObject)
	texto({ Name = "Visto", Text = "✔", Estilo = "forte", TextSize = 40, TextColor3 = cor.verde, Borda = cor.creme, Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = cela })
end
return M
