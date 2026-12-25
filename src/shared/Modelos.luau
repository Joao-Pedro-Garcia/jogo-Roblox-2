-- Fábrica de modelos feitos de peças. Usada pelo mapa (assado no Lune), pelo servidor e pelo cliente.
-- Frente de todo modelo = -Z local (LookVector do pivô). O pivô de cada um está no comentário da função.
-- Se existir ReplicatedStorage.Assets.Meshes[nome], um clone da malha (mesmo pivô e mesma frente) entra no lugar do
-- visual. Peças da malha chamadas "Cor1"/"Cor2" recebem as cores do produto ou da skin.
local RS = game:GetService("ReplicatedStorage")
local Produtos = require(script.Parent.Produtos)
local Cosmeticos = require(script.Parent.Cosmeticos)

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb, rad = Color3.fromRGB, math.rad
local Mat = Enum.Material

export type Op = {
	mat: Enum.Material?,
	transp: number?,
	refl: number?,
	colide: boolean?, -- também liga CanQuery e CanTouch
	sombra: boolean?,
}

local M = {}

-- Paleta "Encarte de Ofertas"
local COR = {
	amarelo = rgb(255, 210, 31),
	vermelho = rgb(228, 38, 44),
	creme = rgb(255, 246, 220),
	noite = rgb(34, 38, 75),
	verde = rgb(47, 163, 90),
	branco = rgb(252, 252, 252),
	preto = rgb(24, 24, 32),
	laranja = rgb(255, 140, 40),
	rosa = rgb(255, 130, 170),
	madeira = rgb(178, 122, 70),
	papelao = rgb(204, 158, 104),
	metal = rgb(176, 184, 196),
}
M.cores = COR

-- Nome curto de cada produto para etiquetas e caixas
M.rotulo = {
	arroz = "ARROZ",
	feijao = "FEIJÃO",
	biscoito = "BISCOITO",
	papel = "PAPEL",
	banana = "BANANA",
	leite = "LEITE",
	refri = "REFRI",
	pao = "PÃO",
	massa = "MASSA",
	cafe = "CAFÉ",
	sabao = "SABÃO",
	carne = "CARNE",
	sorvete = "SORVETE",
}

-- PRIMITIVAS --------------------------------------------------------------------------------------------------------

local function nova(pai: Instance?, classe: string, nome: string, tam: Vector3, cf: CFrame, cor: Color3, op: Op?): Part
	local o: Op = op or {}
	local colide = o.colide == true
	local p = Instance.new(classe) :: Part
	p.Name = nome
	p.Size = tam
	p.CFrame = cf
	p.Color = cor
	p.Material = o.mat or Mat.SmoothPlastic
	p.Transparency = o.transp or 0
	p.Reflectance = o.refl or 0
	p.CanCollide = colide
	p.CanQuery = colide
	p.CanTouch = colide
	p.CastShadow = o.sombra == true
	p.Massless = not colide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = pai
	return p
end
function M.bloco(pai: Instance?, nome: string, tam: Vector3, cf: CFrame, cor: Color3, op: Op?): Part
	return nova(pai, "Part", nome, tam, cf, cor, op)
end
-- Cilindro com o eixo no Y do cf
function M.cil(pai: Instance?, nome: string, diam: number, alt: number, cf: CFrame, cor: Color3, op: Op?): Part
	local p = nova(pai, "Part", nome, V(alt, diam, diam), cf * ANG(0, 0, rad(90)), cor, op)
	p.Shape = Enum.PartType.Cylinder
	return p
end
-- Esfera (tam número) ou elipsoide (tam Vector3)
function M.bola(pai: Instance?, nome: string, tam: number | Vector3, cf: CFrame, cor: Color3, op: Op?): Part
	if type(tam) == "number" then
		local p = nova(pai, "Part", nome, V(tam, tam, tam), cf, cor, op)
		p.Shape = Enum.PartType.Ball
		return p
	end
	local p = nova(pai, "Part", nome, tam :: Vector3, cf, cor, op)
	local malha = Instance.new("SpecialMesh")
	malha.MeshType = Enum.MeshType.Sphere
	malha.Parent = p
	return p
end
-- Cunha: parede vertical em +Z, rampa descendo para -Z
function M.cunha(pai: Instance?, nome: string, tam: Vector3, cf: CFrame, cor: Color3, op: Op?): Part
	return nova(pai, "WedgePart", nome, tam, cf, cor, op)
end
local bloco, cil, bola, cunha = M.bloco, M.cil, M.bola, M.cunha

-- SurfaceGui. Texto escalado para em 100 px no Roblox: em placa grande, use `pps` (pixels por stud) baixo.
function M.gui(peca: BasePart, face: Enum.NormalId, pps: number, alcance: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "Gui"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = 0.9
	g.MaxDistance = alcance or 0
	g.ClipsDescendants = true
	g.Parent = peca
	return g
end
type OpUi = { fonte: Enum.Font?, contorno: Color3?, espessura: number?, rot: number?, raio: number?, lado: string?, transp: number? }
-- x, y = centro; w, h = tamanho; tudo em fração do pai
local function ui(classe: string, pai: Instance, x: number, y: number, w: number, h: number, o: OpUi): any
	local f = Instance.new(classe) :: Frame
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.Rotation = o.rot or 0
	f.BorderSizePixel = 0
	if o.raio then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(o.raio, 0)
		c.Parent = f
	end
	if o.contorno then
		local s = Instance.new("UIStroke")
		s.Color = o.contorno
		s.Thickness = o.espessura or 3
		s.Parent = f
	end
	f.Parent = pai
	return f
end
function M.quadro(pai: Instance, x: number, y: number, w: number, h: number, cor: Color3, op: OpUi?): Frame
	local o: OpUi = op or {}
	local f = ui("Frame", pai, x, y, w, h, o)
	f.BackgroundColor3 = cor
	f.BackgroundTransparency = o.transp or 0
	return f
end
function M.texto(pai: Instance, s: string, x: number, y: number, w: number, h: number, cor: Color3, op: OpUi?): TextLabel
	local o: OpUi = op or {}
	local t = ui("TextLabel", pai, x, y, w, h, o)
	t.BackgroundTransparency = 1
	t.FontFace = Font.fromEnum(o.fonte or Enum.Font.LuckiestGuy)
	t.Text = s
	t.TextColor3 = cor
	t.TextScaled = true
	t.TextWrapped = true
	t.TextXAlignment = if o.lado == "esq" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	return t
end

-- MONTAGEM ----------------------------------------------------------------------------------------------------------

local function solda(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end
local function modelo(nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	return m
end
-- Solda tudo na principal; o pivô fica na origem em que o modelo foi desenhado.
local function fechar(m: Model, principal: BasePart): Model
	m.PrimaryPart = principal
	principal.PivotOffset = principal.CFrame:Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= principal then
			solda(principal, d)
		end
	end
	return m
end
-- Coloca a malha importada no modelo. Devolve a peça que pode servir de PrimaryPart, ou nil se não houver malha.
local function malha(m: Model, nome: string, cor1: Color3?, cor2: Color3?): BasePart?
	local assets = RS:FindFirstChild("Assets")
	local pasta = assets and assets:FindFirstChild("Meshes")
	local original = pasta and pasta:FindFirstChild(nome)
	if not original then
		return nil
	end
	local g = original:Clone() :: any
	g:PivotTo(CFrame.identity)
	g.Parent = m
	local primeira: BasePart? = if g:IsA("BasePart") then g else nil
	local function preparar(d: Instance)
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			local cor = if d.Name == "Cor1" then cor1 elseif d.Name == "Cor2" then cor2 else nil
			if cor then
				d.Color = cor
			end
			primeira = primeira or d
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	preparar(g)
	for _, d in g:GetDescendants() do
		preparar(d)
	end
	return primeira
end
-- Vira enfeite: ancora tudo e joga fora as juntas (exposição na prateleira, decoração do mapa).
function M.fixar(m: Model): Model
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			d:Destroy()
		end
	end
	return m
end
-- Par de olhos de desenho animado olhando para -Z. `d` = diâmetro, `sep` = distância entre eles.
local function olhos(m: Instance, cf: CFrame, d: number, sep: number, pupila: number?): { Part }
	local r = {}
	for _, s in { -1, 1 } do
		table.insert(r, bola(m, "Olho", d, cf * CF(s * sep / 2, 0, 0), COR.branco))
		local p = d * (pupila or 0.55)
		table.insert(r, bola(m, "Pupila", p, cf * CF(s * sep * 0.42, 0, -d / 2 + p * 0.28), COR.preto))
	end
	return r
end

-- PRODUTOS ----------------------------------------------------------------------------------------------------------

local function saco(m: Model, cor: Color3, cor2: Color3): Part
	local corpo = bola(m, "Corpo", V(1.42, 1.5, 1.02), CF(0, 0.72, 0), cor)
	bloco(m, "Pano", V(1.12, 1.26, 0.56), CF(0, 0.66, 0), cor)
	bloco(m, "Costura", V(1.18, 0.2, 0.34), CF(0, 1.36, 0), cor2)
	return corpo
end
local PRODUTO: { [string]: (Model, Color3, Color3) -> Part } = {}
function PRODUTO.arroz(m, cor, cor2)
	local corpo = saco(m, cor, cor2)
	-- Tio Doido: um olho maior que o outro e bigodão
	bola(m, "Olho", 0.46, CF(-0.24, 0.92, -0.4), COR.branco)
	bola(m, "Pupila", 0.2, CF(-0.2, 0.92, -0.6), COR.preto)
	bola(m, "Pupila", 0.24, CF(0.26, 0.92, -0.44), COR.preto)
	bola(m, "Bigode", V(1, 0.26, 0.24), CF(0, 0.6, -0.5), cor2)
	return corpo
end
function PRODUTO.feijao(m, cor, cor2)
	local corpo = saco(m, cor, cor2)
	cil(m, "Selo", 0.86, 0.12, CF(0, 0.74, -0.48) * ANG(rad(90), 0, 0), cor2)
	bola(m, "Grao", V(0.36, 0.56, 0.22), CF(0, 0.76, -0.54) * ANG(0, 0, rad(28)), rgb(72, 34, 24))
	return corpo
end
function PRODUTO.biscoito(m, cor, cor2)
	local corpo = bloco(m, "Corpo", V(1.16, 1.2, 0.56), CF(0, 0.68, 0), cor)
	bloco(m, "Dobra", V(1.24, 0.16, 0.3), CF(0, 0.08, 0), cor2)
	-- cabeça de crocodilo no topo do pacote
	bloco(m, "Focinho", V(1, 0.3, 0.5), CF(0, 0.74, -0.42), cor)
	bloco(m, "Dentes", V(0.92, 0.14, 0.46), CF(0, 0.54, -0.4), COR.branco)
	for _, s in { -1, 1 } do
		bola(m, "Olho", 0.42, CF(s * 0.28, 1.36, -0.1), COR.branco)
		bola(m, "Pupila", 0.22, CF(s * 0.26, 1.38, -0.24), COR.preto)
	end
	return corpo
end
function PRODUTO.papel(m, cor, cor2)
	local corpo = bloco(m, "Corpo", V(1.58, 0.62, 1.12), CF(0, 0.62, 0), cor)
	for _, s in { -1, 1 } do
		for _, k in { -1, 1 } do
			cil(m, "Rolo", 0.76, 1.24, CF(s * 0.39, 0.62, k * 0.27), cor2)
		end
	end
	bola(m, "Nuvem", V(0.8, 0.36, 0.2), CF(0.06, 0.6, -0.56), COR.branco)
	bola(m, "Nuvem", V(0.42, 0.4, 0.22), CF(-0.1, 0.72, -0.56), COR.branco)
	return corpo
end
function PRODUTO.banana(m, cor, cor2)
	local corpo
	for i, a in { 0, -24, 24 } do
		local b = bola(m, "Banana", V(0.46, 1.4, 0.5), CF(0, 1.3, 0.12) * ANG(rad(-14), 0, rad(a)) * CF(0, -0.66, -0.1), cor)
		corpo = corpo or b
		if i > 1 then
			b.Size = V(0.42, 1.3, 0.46)
		end
	end
	bloco(m, "Cabo", V(0.3, 0.34, 0.3), CF(0, 1.36, 0.16) * ANG(rad(-14), 0, 0), cor2)
	-- nervosa
	for _, s in { -1, 1 } do
		bola(m, "Olho", 0.16, CF(s * 0.1, 0.78, -0.2), COR.preto)
		bloco(m, "Cenho", V(0.24, 0.07, 0.08), CF(s * 0.12, 0.92, -0.17) * ANG(0, 0, rad(s * 28)), COR.preto)
	end
	return corpo
end
function PRODUTO.leite(m, cor, cor2)
	local corpo = bloco(m, "Corpo", V(0.94, 1, 0.94), CF(0, 0.5, 0), cor)
	cunha(m, "Telhado", V(0.94, 0.42, 0.47), CF(0, 1.21, -0.235), cor2)
	cunha(m, "Telhado", V(0.94, 0.42, 0.47), CF(0, 1.21, 0.235) * ANG(0, rad(180), 0), cor2)
	bloco(m, "Aba", V(0.94, 0.2, 0.12), CF(0, 1.48, 0), cor2)
	bola(m, "Focinho", V(0.62, 0.4, 0.24), CF(0, 0.32, -0.46), rgb(255, 170, 180))
	bola(m, "Mancha", V(0.42, 0.44, 0.12), CF(0.2, 0.74, -0.46), COR.preto)
	bloco(m, "Mancha", V(0.97, 0.36, 0.4), CF(0, 0.66, 0.14), COR.preto)
	return corpo
end
function PRODUTO.refri(m, cor, cor2)
	local corpo = cil(m, "Corpo", 0.88, 0.96, CF(0, 0.48, 0), cor)
	bola(m, "Ombro", 0.88, CF(0, 0.96, 0), cor)
	cil(m, "Gargalo", 0.36, 0.4, CF(0, 1.42, 0), cor)
	cil(m, "Tampa", 0.42, 0.18, CF(0, 1.64, 0), cor2)
	cil(m, "Rotulo", 0.93, 0.44, CF(0, 0.56, 0), cor2)
	bloco(m, "Raio", V(0.14, 0.42, 0.1), CF(0.06, 0.68, -0.47) * ANG(0, 0, rad(-24)), COR.amarelo)
	bloco(m, "Raio", V(0.14, 0.42, 0.1), CF(-0.06, 0.42, -0.47) * ANG(0, 0, rad(-24)), COR.amarelo)
	return corpo
end
function PRODUTO.pao(m, cor, cor2)
	local corpo = bola(m, "Corpo", V(1.5, 0.8, 0.86), CF(0, 0.38, 0), cor)
	bola(m, "Casca", V(1.3, 0.3, 0.8), CF(0, 0.14, 0), cor2)
	for _, s in { -1, 0, 1 } do
		bola(m, "Corte", V(0.14, 0.2, 0.6), CF(s * 0.36, 0.7 - math.abs(s) * 0.05, 0) * ANG(0, rad(24), rad(-s * 14)), rgb(255, 226, 168))
	end
	return corpo
end
PRODUTO.massa = PRODUTO.pao
function PRODUTO.cafe(m, cor, cor2)
	local corpo = cil(m, "Corpo", 1.04, 1.24, CF(0, 0.62, 0), cor)
	cil(m, "Tampa", 1.1, 0.16, CF(0, 1.3, 0), cor2)
	cil(m, "Faixa", 1.08, 0.3, CF(0, 0.28, 0), cor2)
	-- Zé acordou: olhos arregalados
	olhos(m, CF(0, 0.84, -0.42), 0.5, 0.48, 0.36)
	return corpo
end
function PRODUTO.sabao(m, cor, cor2)
	local corpo = bloco(m, "Corpo", V(1.1, 1.4, 0.56), CF(0, 0.7, 0), cor)
	bloco(m, "Faixa", V(1.13, 0.34, 0.59), CF(0, 0.3, 0), cor2)
	cil(m, "Selo", 0.76, 0.1, CF(0, 0.9, -0.28) * ANG(rad(90), 0, 0), COR.branco)
	bola(m, "Bolha", 0.46, CF(0.06, 0.94, -0.34), rgb(170, 235, 255), { transp = 0.15 })
	bola(m, "Bolha", 0.34, CF(-0.34, 1.5, -0.04), rgb(200, 245, 255), { transp = 0.25 })
	bola(m, "Bolha", 0.24, CF(0.06, 1.56, 0.06), rgb(200, 245, 255), { transp = 0.25 })
	return corpo
end
function PRODUTO.carne(m, cor, cor2)
	local corpo = bloco(m, "Corpo", V(1.56, 0.18, 1.14), CF(0, 0.09, 0), COR.branco)
	bola(m, "Gordura", V(1.4, 0.36, 1), CF(0, 0.24, 0), cor2)
	bola(m, "Bife", V(1.18, 0.4, 0.8), CF(0.04, 0.28, 0), cor)
	cil(m, "Osso", 0.2, 0.62, CF(0, 0.47, 0) * ANG(0, 0, rad(90)), COR.branco)
	cil(m, "Osso", 0.18, 0.42, CF(-0.24, 0.47, 0) * ANG(rad(90), 0, 0), COR.branco)
	return corpo
end
function PRODUTO.sorvete(m, cor, cor2)
	local corpo = cil(m, "Corpo", 1.14, 0.74, CF(0, 0.37, 0), COR.branco)
	cil(m, "Faixa", 1.18, 0.34, CF(0, 0.34, 0), cor)
	bola(m, "Bola", V(1.16, 0.96, 1.16), CF(0, 0.86, 0), cor)
	bola(m, "Calda", V(0.94, 0.5, 0.94), CF(0, 1.14, 0), cor2)
	bola(m, "Cereja", 0.3, CF(0, 1.46, 0), COR.vermelho)
	return corpo
end
-- Unidade do produto. Pivô no centro da base.
function M.produto(id: string): Model
	local p = Produtos.porId[id]
	if not p then
		error(`Modelos.produto: não existe "{id}"`)
	end
	local m = modelo("Produto_" .. id)
	local corpo = malha(m, "produto_" .. id, p.cor, p.cor2) or PRODUTO[id](m, p.cor, p.cor2)
	return fechar(m, corpo)
end

-- Caixa de papelão com faixa e selo nas cores do produto. Pivô no centro do volume.
M.CAIXA = V(2.4, 2.1, 2.2)
function M.caixa(id: string, qtd: number): Model
	local p = Produtos.porId[id]
	if not p then
		error(`Modelos.caixa: não existe "{id}"`)
	end
	local t = M.CAIXA
	local m = modelo("Caixa")
	local corpo = bloco(m, "Corpo", t, CF(), COR.papelao, { mat = Mat.Cardboard, colide = true, sombra = true })
	if not malha(m, "caixa", p.cor, p.cor2) then
		bloco(m, "Faixa", V(t.X + 0.06, 0.86, t.Z + 0.06), CF(0, -0.12, 0), p.cor)
		cil(m, "Selo", 1.3, t.Z + 0.14, CF(0, -0.12, 0) * ANG(rad(90), 0, 0), p.cor2)
		bloco(m, "Fita", V(0.42, 0.05, t.Z + 0.02), CF(0, t.Y / 2, 0), COR.creme)
	end
	-- Etiqueta deitada no topo: a face da frente (-Z) da peça olha para cima.
	local etq = bloco(m, "Etiqueta", V(1.9, 1, 0.05), CF(0, t.Y / 2 + 0.03, 0.3) * ANG(rad(90), 0, 0), COR.creme)
	local g = M.gui(etq, Enum.NormalId.Front, 40, 55)
	M.texto(g, M.rotulo[id], 0.5, 0.32, 0.94, 0.5, COR.noite)
	M.texto(g, `{qtd} un.`, 0.5, 0.76, 0.9, 0.36, COR.vermelho, { fonte = Enum.Font.FredokaOne }).Name = "Qtd"
	return fechar(m, corpo)
end

-- CARRINHO ----------------------------------------------------------------------------------------------------------

-- Pivô no chão, no centro; frente = -Z. A Base é a única peça que colide. Vaga1..4 = centro de cada caixa carregada.
function M.carrinho(skinId: string): Model
	local skin = Cosmeticos.porId[skinId]
	if not skin or skin.cat ~= "carrinho" then
		skin = Cosmeticos.porId[Cosmeticos.padrao.carrinho]
	end
	local m = modelo("Carrinho")
	m:SetAttribute("Tipo", "Carrinho")
	local base = bloco(m, "Base", V(3, 3.2, 4.6), CF(0, 1.6, 0), skin.cor, { colide = true, transp = 1 })
	base.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.02, 0.1, 100, 1)
	local function ponto(nome: string, pos: Vector3)
		local a = Instance.new("Attachment")
		a.Name = nome
		a.CFrame = CF(pos - V(0, 1.6, 0))
		a.Parent = base
	end
	ponto("AlcaE", V(-1.1, 3.35, 2.55))
	ponto("AlcaD", V(1.1, 3.35, 2.55))
	ponto("Rastro", V(0, 0.4, 2.2))
	for i, p in { V(0, 2.25, -1.12), V(0, 2.25, 1.12), V(0, 4.36, -1.12), V(0, 4.36, 1.12) } do
		ponto("Vaga" .. i, p)
	end
	if malha(m, "carrinho", skin.cor, skin.cor2) then
		return fechar(m, base)
	end
	local ouro, bolha = skinId == "c_ouro", skinId == "c_bolha"
	local op: Op = { mat = if ouro then Mat.Metal else nil, refl = if ouro then 0.25 else 0 }
	local cor, cor2 = skin.cor, skin.cor2
	-- cesto: fundo, aros, varetas inclinadas
	bloco(m, "Fundo", V(2.5, 0.14, 3.9), CF(0, 1.1, 0), cor, op)
	for _, y in { 2.05, 3.1 } do
		local l = 1.28 + (y - 1.1) * 0.09
		for _, s in { -1, 1 } do
			bloco(m, "Aro", V(0.16, 0.2, 4.3), CF(s * l, y, 0), if y > 3 then cor2 else cor, op)
			bloco(m, "Aro", V(l * 2, 0.2, 0.16), CF(0, y, s * 2.1), if y > 3 then cor2 else cor, op)
		end
	end
	for _, s in { -1, 1 } do
		for z = -1.5, 1.5, 0.75 do
			bloco(m, "Vareta", V(0.09, 2, 0.09), CF(s * 1.36, 2.1, z) * ANG(0, 0, rad(-s * 5)), cor, op)
		end
		bloco(m, "Perna", V(0.16, 0.2, 3.9), CF(s * 1.05, 0.72, 0), cor, op)
		bloco(m, "Haste", V(0.16, 1, 0.16), CF(s * 1.22, 3.3, 2.32) * ANG(rad(28), 0, 0), cor, op)
		for _, z in { -1.6, 1.6 } do
			cil(m, "Roda", 0.7, 0.3, CF(s * 1.05, 0.35, z) * ANG(0, 0, rad(90)), COR.preto)
		end
	end
	for _, x in { -0.8, 0, 0.8 } do
		bloco(m, "Vareta", V(0.09, 2, 0.09), CF(x, 2.1, 2.05), cor, op)
	end
	cil(m, "Alca", 0.3, 2.9, CF(0, 3.62, 2.5) * ANG(0, 0, rad(90)), cor2)
	-- a cara dele: placa da frente com olhos
	bloco(m, "Placa", V(2.3, 1.3, 0.14), CF(0, 2.3, -2.22), cor2, op)
	olhos(m, CF(0, 2.5, -2.32), 0.66, 0.86, 0.5)
	bloco(m, "Boca", V(1, 0.14, 0.1), CF(0.1, 1.92, -2.3) * ANG(0, 0, rad(6)), COR.preto)
	if skinId == "c_taxi" then
		for i = 0, 7 do
			for _, s in { -1, 1 } do
				bloco(m, "Xadrez", V(0.08, 0.26, 0.5), CF(s * 1.46, 2.42 + (i % 2) * 0.26, -1.75 + i * 0.5), COR.preto)
			end
		end
		local luz = bloco(m, "Letreiro", V(1.5, 0.6, 0.5), CF(0, 3.52, -2.05), COR.branco, { mat = Mat.Neon })
		local g = M.gui(luz, Enum.NormalId.Front, 60, 60)
		M.texto(g, "TÁXI", 0.5, 0.5, 0.9, 0.85, COR.noite)
	elseif bolha then
		for _, s in { -1, 1 } do
			for _, k in { -1, 1 } do
				bola(m, "Bolha", 0.8, CF(s * 1.46, 3.1, k * 2.1), cor2)
			end
			bola(m, "Bolha", 0.5, CF(s * 1.5, 1.2, -2), cor2)
		end
	elseif skinId == "c_foguete" then
		for _, s in { -1, 1 } do
			cil(m, "Tubo", 0.8, 2.6, CF(s * 1.85, 1.7, 0.7) * ANG(rad(90), 0, 0), cor)
			bola(m, "Bico", V(0.8, 0.8, 1.3), CF(s * 1.85, 1.7, -0.6), cor2)
			cil(m, "Bocal", 0.62, 0.3, CF(s * 1.85, 1.7, 2.1) * ANG(rad(90), 0, 0), COR.preto)
			bola(m, "Chama", V(0.5, 0.5, 1.1), CF(s * 1.85, 1.7, 2.5), COR.laranja, { mat = Mat.Neon })
			cunha(m, "Asa", V(0.12, 0.8, 1), CF(s * 1.85, 2.4, 1.4), cor2)
		end
	elseif ouro then
		for i = -2, 2 do
			bloco(m, "Coroa", V(0.36, 0.36, 0.14), CF(i * 0.46, 3.3, -2.14) * ANG(0, 0, rad(45)), cor, op)
			bola(m, "Joia", 0.18, CF(i * 0.46, 3.6, -2.14), if i % 2 == 0 then COR.vermelho else rgb(60, 180, 255))
		end
	end
	return fechar(m, base)
end

-- BICHOS, FRUTAS E SUJEIRA --------------------------------------------------------------------------------------------

-- Pivô no chão, entre os pés. PrimaryPart "Corpo". Asas chamam-se "AsaE"/"AsaD".
function M.galinha(): Model
	local m = modelo("Galinha")
	local g = malha(m, "galinha")
	if g then
		return fechar(m, g)
	end
	local pena, pe = rgb(255, 250, 240), rgb(255, 160, 40)
	local corpo = bola(m, "Corpo", V(1.24, 1.16, 1.6), CF(0, 0.98, 0.06), pena)
	bola(m, "Peito", V(0.92, 1, 0.8), CF(0, 1.1, -0.46), pena)
	bola(m, "Cabeca", 0.78, CF(0, 1.78, -0.52), pena)
	for i, d in { 0.24, 0.32, 0.26 } do
		bola(m, "Crista", d, CF(0, 2.2 - math.abs(i - 2) * 0.05, -0.78 + i * 0.2), COR.vermelho)
	end
	cunha(m, "Bico", V(0.3, 0.26, 0.42), CF(0, 1.74, -1.04), pe)
	bola(m, "Barbela", V(0.18, 0.34, 0.18), CF(0, 1.5, -0.9), COR.vermelho)
	for _, s in { -1, 1 } do
		bola(m, "Olho", 0.26, CF(s * 0.26, 1.88, -0.76), COR.branco)
		bola(m, "Pupila", 0.14, CF(s * 0.3, 1.88, -0.87), COR.preto)
		bola(m, if s < 0 then "AsaE" else "AsaD", V(0.24, 0.66, 1), CF(s * 0.62, 1.06, 0.14) * ANG(rad(12), 0, 0), rgb(240, 226, 205))
		cil(m, "Canela", 0.13, 0.5, CF(s * 0.26, 0.25, 0), pe)
		bola(m, "Pe", V(0.36, 0.12, 0.46), CF(s * 0.26, 0.06, -0.1), pe)
	end
	for _, a in { -26, 0, 26 } do
		bola(m, "Rabo", V(0.24, 0.8, 0.34), CF(0, 1.36, 0.84) * ANG(rad(38), 0, rad(a)), if a == 0 then COR.vermelho else pena)
	end
	return fechar(m, corpo)
end

-- Melancia raivosa. Pivô no centro; PrimaryPart "Corpo" é a esfera que colide.
function M.melancia(diametro: number): Model
	local d = diametro
	local m = modelo("Melancia")
	local corpo = bola(m, "Corpo", d, CF(), rgb(66, 168, 78), { colide = true, sombra = true })
	corpo.Massless = false
	if malha(m, "melancia") then
		corpo.Transparency = 1
		return fechar(m, corpo)
	end
	for i = 0, 3 do
		cil(m, "Listra", d * 1.012, d * 0.075, ANG(0, rad(22 + i * 45), 0) * ANG(rad(90), 0, 0), rgb(24, 92, 48))
	end
	cil(m, "Cabinho", d * 0.09, d * 0.16, CF(d * 0.03, d * 0.54, 0) * ANG(0, 0, rad(-16)), COR.madeira)
	for _, s in { -1, 1 } do
		bola(m, "Olho", d * 0.24, ANG(rad(-14), rad(-s * 20), 0) * CF(0, 0, -d * 0.45), COR.branco)
		bola(m, "Pupila", d * 0.12, ANG(rad(-13), rad(-s * 17), 0) * CF(0, 0, -d * 0.545), COR.preto)
		bloco(m, "Cenho", V(d * 0.28, d * 0.07, d * 0.08), ANG(rad(-29), rad(-s * 19), 0) * CF(0, 0, -d * 0.5) * ANG(0, 0, rad(-s * 22)), COR.preto)
	end
	bola(m, "Boca", V(d * 0.34, d * 0.16, d * 0.1), ANG(rad(16), 0, 0) * CF(0, 0, -d * 0.485), rgb(228, 60, 70))
	return fechar(m, corpo)
end

-- Poça já ancorada. Pivô no chão, no centro. PrimaryPart "Corpo".
function M.poca(raio: number, cor: Color3): Model
	local m = modelo("Poca")
	local op: Op = { transp = 0.3, refl = 0.15 }
	local corpo = cil(m, "Corpo", raio * 2, 0.1, CF(0, 0.05, 0), cor, op)
	for i, k in { 0.62, 0.5, 0.42, 0.55 } do
		local a = i * 1.7
		cil(m, "Borda", raio * 2 * k, 0.09 - i * 0.008, CF(math.cos(a) * raio * 0.72, 0.045, math.sin(a) * raio * 0.72), cor, op)
	end
	bola(m, "Brilho", V(raio * 0.7, 0.03, raio * 0.26), CF(-raio * 0.3, 0.11, -raio * 0.3) * ANG(0, rad(30), 0), COR.branco, { transp = 0.35 })
	fechar(m, corpo)
	return M.fixar(m)
end

-- Pivô na pegada do cabo (a mão); as franjas ficam para baixo.
function M.esfregao(cor: Color3): Model
	local m = modelo("Esfregao")
	local cabo = cil(m, "Cabo", 0.2, 4.4, CF(0, -0.7, 0), cor)
	if malha(m, "esfregao", cor) then
		cabo.Transparency = 1
		return fechar(m, cabo)
	end
	bola(m, "Ponta", 0.3, CF(0, 1.5, 0), cor)
	bloco(m, "Garra", V(0.9, 0.24, 0.34), CF(0, -2.9, 0), COR.vermelho)
	for i = -2, 2 do
		bola(m, "Franja", V(0.36, 1, 0.42), CF(i * 0.22, -3.36, (i % 2) * 0.12) * ANG(0, 0, rad(i * 9)), if i % 2 == 0 then COR.creme else rgb(225, 214, 190))
	end
	return fechar(m, cabo)
end

-- CHAPÉUS -----------------------------------------------------------------------------------------------------------

-- Pivô no topo da cabeça (cabeça de ~1.2 stud). Devolve nil para "sem chapéu" ou id desconhecido.
local CHAPEU: { [string]: (Model, Color3) -> Part } = {}
function CHAPEU.h_bone(m, cor)
	local copa = bola(m, "Copa", V(1.42, 1.06, 1.46), CF(0, -0.12, 0.04), cor)
	bola(m, "Aba", V(1.24, 0.14, 1.2), CF(0, -0.18, -0.78) * ANG(rad(-8), 0, 0), cor)
	bola(m, "Botao", 0.2, CF(0, 0.4, 0.04), COR.amarelo)
	cil(m, "Selo", 0.52, 0.1, CF(0, 0.12, -0.64) * ANG(rad(66), 0, 0), COR.amarelo)
	return copa
end
function CHAPEU.h_caixa(m, cor)
	local op: Op = { mat = Mat.Cardboard }
	local corpo = bloco(m, "Corpo", V(1.76, 1.5, 1.76), CF(0, -0.46, 0), cor, op)
	bloco(m, "Fita", V(0.36, 0.04, 1.78), CF(0, 0.3, 0), COR.creme)
	for _, s in { -1, 1 } do
		bloco(m, "Aba", V(0.8, 0.08, 1.74), CF(s * 1.2, -1.02, 0) * ANG(0, 0, rad(-s * 34)), cor, op)
		cil(m, "Olho", 0.34, 0.06, CF(s * 0.36, -0.38, -0.88) * ANG(rad(90), 0, 0), COR.preto)
	end
	bola(m, "Boca", V(0.5, 0.2, 0.08), CF(0, -0.8, -0.88), COR.vermelho)
	return corpo
end
function CHAPEU.h_banana(m, cor)
	local corpo
	for _, a in { -58, -20, 20, 58 } do
		local b = bola(m, "Banana", V(0.42, 1.5, 0.46), CF(0, 0.74, 0) * ANG(0, rad(a), 0) * ANG(rad(-52), 0, 0) * CF(0, -0.62, 0), cor)
		corpo = corpo or b
	end
	bloco(m, "Cabo", V(0.32, 0.44, 0.32), CF(0, 0.86, 0.06), rgb(110, 80, 30))
	return corpo
end
function CHAPEU.h_padeiro(m, cor)
	local faixa = cil(m, "Faixa", 1.4, 0.6, CF(0, 0.02, 0), cor)
	for i = 0, 4 do
		local a = rad(i * 72)
		bola(m, "Gomo", 0.94, CF(math.cos(a) * 0.44, 0.66, math.sin(a) * 0.44), cor)
	end
	bola(m, "Gomo", 1, CF(0, 0.94, 0), cor)
	return faixa
end
function CHAPEU.h_galinha(m)
	local ninho = cil(m, "Ninho", 1.5, 0.34, CF(0, 0.02, 0), rgb(214, 170, 84), { mat = Mat.Fabric })
	local g = M.galinha()
	M.fixar(g)
	for _, p in g:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Canela" and p.Name ~= "Pe" then
			p.Anchored = false
			p.CFrame = CF(0, -0.28, 0) * p.CFrame
			p.Parent = m
		end
	end
	return ninho
end
function CHAPEU.h_melancia(m, cor)
	local casca = bola(m, "Casca", V(1.66, 1.5, 1.7), CF(0, -0.16, 0), cor)
	for i = 0, 2 do
		cil(m, "Listra", 1.6, 0.2, CF(0, -0.17, 0) * ANG(0, rad(i * 60), 0) * ANG(rad(90), 0, 0), rgb(22, 84, 42))
	end
	cil(m, "Miolo", 1.72, 0.12, CF(0, -0.22, 0), rgb(240, 74, 84))
	cil(m, "Cabinho", 0.16, 0.36, CF(0.04, 0.72, 0) * ANG(0, 0, rad(-14)), COR.madeira)
	return casca
end
function CHAPEU.h_coroa(m, cor)
	local op: Op = { mat = Mat.Metal, refl = 0.2 }
	local aro = cil(m, "Aro", 1.36, 0.42, CF(0, 0.02, 0), cor, op)
	cil(m, "Forro", 1.2, 0.44, CF(0, 0.03, 0), rgb(150, 30, 60), { mat = Mat.Fabric })
	for i = 0, 5 do
		local cf = ANG(0, rad(i * 60), 0) * CF(0, 0.26, -0.6)
		bloco(m, "Ponta", V(0.36, 0.36, 0.1), cf * ANG(0, 0, rad(45)), cor, op)
		bola(m, "Joia", 0.18, cf * CF(0, 0.3, 0), if i % 2 == 0 then COR.vermelho else rgb(60, 180, 255))
	end
	return aro
end
function M.chapeu(id: string): Model?
	local f, item = CHAPEU[id], Cosmeticos.porId[id]
	if not f or not item then
		return nil
	end
	local m = modelo("Chapeu_" .. id)
	return fechar(m, malha(m, "chapeu_" .. id, item.cor) or f(m, item.cor))
end

-- CAMINHÃO ----------------------------------------------------------------------------------------------------------

-- Pivô no chão, no centro. Frente (cabine) = -Z; a caçamba abre para +Z, em z = +12. Só visual: nada colide.
function M.caminhao(): Model
	local m = modelo("Caminhao")
	local s1: Op = { sombra = true }
	local piso = bloco(m, "Piso", V(8.4, 0.5, 17), CF(0, 2.5, 3.5), rgb(120, 84, 52), { mat = Mat.WoodPlanks, sombra = true })
	if malha(m, "caminhao") then
		piso.Transparency = 1
		return fechar(m, piso)
	end
	bloco(m, "Bau", V(0.3, 7.6, 17), CF(-4.2, 6.5, 3.5), COR.creme, s1)
	bloco(m, "Bau", V(0.3, 7.6, 17), CF(4.2, 6.5, 3.5), COR.creme, s1)
	bloco(m, "Teto", V(8.7, 0.3, 17), CF(0, 10.4, 3.5), COR.creme, s1)
	bloco(m, "Fundo", V(8.4, 7.6, 0.3), CF(0, 6.5, -4.9), COR.creme, s1)
	for _, s in { -1, 1 } do
		bloco(m, "Listra", V(0.1, 1.5, 17), CF(s * 4.38, 3.7, 3.5), COR.vermelho)
		bloco(m, "PortaBau", V(0.25, 7.4, 4), CF(s * 5.7, 6.5, 13) * ANG(0, rad(-s * 50), 0), COR.amarelo, s1)
		local lado = bloco(m, "Cartaz", V(13, 4.6, 0.1), CF(s * 4.4, 7.2, 3.5) * ANG(0, rad(-s * 90), 0), COR.creme)
		local g = M.gui(lado, Enum.NormalId.Front, 20)
		M.texto(g, "JÁ VAI!", 0.5, 0.36, 0.9, 0.56, COR.vermelho, { rot = -3 })
		M.texto(g, "Transportes. Chega quando chega.", 0.5, 0.8, 0.9, 0.24, COR.noite, { fonte = Enum.Font.FredokaOne })
		for _, z in { -8.6, 5, 8.6 } do
			cil(m, "Pneu", 2.9, 1.2, CF(s * 3.9, 1.45, z) * ANG(0, 0, rad(90)), COR.preto, s1)
			cil(m, "Calota", 1.3, 1.3, CF(s * 3.92, 1.45, z) * ANG(0, 0, rad(90)), COR.amarelo)
		end
		bola(m, "Farol", 1, CF(s * 2.9, 2.9, -12), rgb(255, 246, 200), { mat = Mat.Neon })
		bloco(m, "Retrovisor", V(0.5, 1.3, 0.3), CF(s * 4.8, 6.6, -10.6), COR.preto)
		bloco(m, "Lanterna", V(0.8, 0.5, 0.2), CF(s * 3.6, 2.4, 12.05), rgb(255, 60, 50), { mat = Mat.Neon })
	end
	bloco(m, "Chassi", V(5.4, 0.8, 23), CF(0, 1.9, 0), COR.noite)
	bloco(m, "Cabine", V(8, 4, 6.4), CF(0, 3.9, -8.7), COR.vermelho, s1)
	bloco(m, "Cabine", V(7.6, 3.4, 4.6), CF(0, 7.2, -7.8), COR.vermelho, s1)
	bloco(m, "Vidro", V(6.6, 2.5, 0.2), CF(0, 7.2, -10.15), rgb(150, 215, 240), { refl = 0.2 })
	bloco(m, "Vidro", V(7.7, 2.1, 2.8), CF(0, 7.3, -8.2), rgb(150, 215, 240), { refl = 0.2 })
	bloco(m, "Teto", V(7.9, 0.4, 5), CF(0, 9, -7.8), COR.amarelo, s1)
	bloco(m, "Grade", V(4, 1.5, 0.2), CF(0, 3.6, -11.95), COR.noite)
	bloco(m, "Parachoque", V(8.4, 0.9, 0.8), CF(0, 1.8, -12), COR.amarelo, s1)
	return fechar(m, piso)
end

-- CLIENTES ----------------------------------------------------------------------------------------------------------

local PELES = { rgb(255, 220, 190), rgb(240, 190, 150), rgb(208, 148, 106), rgb(152, 100, 68), rgb(108, 70, 50) }
local CABELOS = { rgb(42, 32, 30), rgb(92, 58, 36), rgb(152, 94, 48), rgb(218, 174, 88), rgb(196, 78, 46) }
local OCULOS = rgb(40, 40, 52)

-- Contexto de desenho de um cliente: peças principais prontas, `em` prende acessório num membro.
type Boneco = {
	m: Model,
	sorte: (lista: { any }) -> any,
	em: (membro: BasePart, p: Part) -> Part,
	pele: Color3,
	cabelo: Color3,
	Tronco: Part,
	Cabeca: Part,
	BracoE: Part,
	BracoD: Part,
	PernaE: Part,
	PernaD: Part,
	h: CFrame, -- centro da cabeça
	r: number, -- raio da cabeça
	yT: number, -- centro do tronco
}
type Corpo = { roupa: { Color3 }, calca: Color3, sapato: Color3, tronco: Vector3, perna: number, cabeca: number, manga: Color3?, pele: Color3?, cabelo: Color3?, olho: number?, semOlhos: boolean? }

local CORPO: { [string]: Corpo } = {
	apressado = { roupa = { rgb(52, 66, 120), rgb(70, 74, 86), rgb(96, 58, 50) }, calca = rgb(40, 46, 84), sapato = rgb(50, 32, 26), tronco = V(1.6, 2.3, 1.1), perna = 1.7, cabeca = 1.9 },
	indeciso = { roupa = { rgb(108, 170, 118), rgb(226, 160, 70), rgb(120, 150, 210) }, calca = rgb(150, 116, 84), sapato = rgb(120, 60, 44), tronco = V(1.7, 2.1, 1.2), perna = 1.5, cabeca = 2.1 },
	impaciente = { roupa = { rgb(236, 110, 40), rgb(210, 60, 60), rgb(70, 140, 90) }, calca = rgb(60, 62, 76), sapato = COR.branco, tronco = V(2.8, 2.5, 2.1), perna = 0.95, cabeca = 2 },
	comprador = { roupa = { rgb(255, 120, 170), rgb(150, 110, 230), rgb(70, 190, 190) }, calca = rgb(245, 235, 220), sapato = COR.vermelho, tronco = V(1.8, 2, 1.3), perna = 1.5, cabeca = 2, semOlhos = true },
	distraido = { roupa = { rgb(120, 200, 90), rgb(130, 120, 210), rgb(80, 90, 104) }, calca = rgb(70, 96, 150), sapato = rgb(255, 210, 31), tronco = V(2, 2.1, 1.5), perna = 1.3, cabeca = 2 },
	exigente = { roupa = { rgb(128, 60, 150), rgb(30, 110, 110), rgb(170, 40, 80) }, calca = rgb(240, 200, 170), sapato = COR.preto, tronco = V(1.5, 2, 1.1), perna = 1.5, cabeca = 1.8 },
	maluco = { roupa = { rgb(240, 240, 235), rgb(150, 210, 230) }, calca = rgb(240, 190, 60), sapato = rgb(70, 190, 110), tronco = V(1.8, 2, 1.3), perna = 1.4, cabeca = 2.1, semOlhos = true },
	vovo = { roupa = { rgb(196, 120, 190), rgb(120, 160, 200), rgb(210, 130, 110) }, calca = rgb(120, 90, 80), sapato = rgb(90, 60, 50), tronco = V(1.7, 1.6, 1.4), perna = 0.8, cabeca = 1.9, cabelo = rgb(214, 214, 222) },
	ninja = { roupa = { rgb(40, 40, 54) }, calca = rgb(40, 40, 54), sapato = rgb(28, 28, 38), tronco = V(1.6, 2, 1.1), perna = 1.5, cabeca = 2, semOlhos = true, manga = rgb(40, 40, 54) },
	turista = { roupa = { rgb(30, 178, 178), rgb(255, 130, 90), rgb(80, 130, 230) }, calca = rgb(222, 200, 150), sapato = rgb(130, 80, 50), tronco = V(2.1, 2.1, 1.6), perna = 1.3, cabeca = 2, semOlhos = true, pele = rgb(255, 176, 150) },
}

local ACESSORIO: { [string]: (Boneco) -> () } = {}
function ACESSORIO.apressado(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.06, r * 1.2, r * 2.3), h * CF(0, r * 0.52, r * 0.22) * ANG(rad(-10), 0, 0), b.cabelo))
	em(b.Cabeca, bola(m, "Topete", V(0.6, 0.4, 1.2), h * CF(0.1, r * 1.02, -0.1) * ANG(rad(-24), 0, 0), b.cabelo))
	em(b.Tronco, cunha(m, "Camisa", V(0.7, 1, 0.2), CF(0, y + 0.55, -0.5) * ANG(rad(180), 0, 0), COR.branco))
	-- a gravata não acompanha a pressa
	em(b.Tronco, bloco(m, "Gravata", V(0.3, 1.2, 0.1), CF(0.34, y + 0.42, -0.66) * ANG(0, 0, rad(38)), COR.vermelho))
	em(b.BracoD, bloco(m, "Maleta", V(0.4, 1.1, 1.6), b.BracoD.CFrame * CF(0, -1.5, 0), rgb(120, 74, 42), { sombra = true }))
	em(b.BracoD, bloco(m, "Fecho", V(0.44, 0.24, 0.5), b.BracoD.CFrame * CF(0, -1.2, 0), COR.amarelo))
	for _, s in { -1, 1 } do
		em(b.Cabeca, bola(m, "Suor", V(0.16, 0.3, 0.16), h * CF(s * r * 1.12, 0.36, -0.2) * ANG(0, 0, rad(s * 30)), rgb(130, 210, 255)))
	end
end
function ACESSORIO.indeciso(b)
	local m, em, h, r = b.m, b.em, b.h, b.r
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.1, r * 1.3, r * 2.1), h * CF(0, r * 0.5, 0.16), b.cabelo))
	-- a franja em ponto de interrogação
	em(b.Cabeca, bola(m, "Cacho", V(0.9, 0.3, 0.3), h * CF(0.1, r + 0.92, 0), b.cabelo))
	em(b.Cabeca, bola(m, "Cacho", V(0.3, 0.7, 0.3), h * CF(0.46, r + 0.64, 0) * ANG(0, 0, rad(-24)), b.cabelo))
	em(b.Cabeca, bola(m, "Cacho", V(0.3, 0.62, 0.3), h * CF(0.12, r + 0.24, 0), b.cabelo))
	em(b.Tronco, cil(m, "Gola", 1.1, 0.5, CF(0, h.Position.Y - r - 0.02, 0), b.Tronco.Color))
	for _, s in { -1, 1 } do
		em(b.Cabeca, cil(m, "Aro", 0.82, 0.08, h * CF(s * 0.42, 0.12, -r * 0.92) * ANG(rad(90), 0, 0), OCULOS))
	end
	-- a lista de compras arrasta no chão
	local mao = b.BracoE.CFrame * CF(0, -1, -0.3)
	local alt = mao.Position.Y
	em(b.BracoE, bloco(m, "Lista", V(0.9, alt, 0.06), CF(mao.Position.X, alt / 2 + 0.05, mao.Position.Z), COR.branco))
	em(b.BracoE, bloco(m, "Lista", V(0.9, 0.06, 1.3), CF(mao.Position.X, 0.06, mao.Position.Z - 0.62), COR.branco))
	for i = 0, 3 do
		em(b.BracoE, bloco(m, "Risco", V(0.6, 0.08, 0.02), CF(mao.Position.X, alt - 0.3 - i * 0.34, mao.Position.Z - 0.04), rgb(120, 130, 170)))
	end
end
function ACESSORIO.impaciente(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	for _, s in { -1, 1 } do
		em(b.Cabeca, bola(m, "Cabelo", V(0.5, 0.9, 1.2), h * CF(s * r * 0.92, 0.1, 0.24), b.cabelo))
		em(b.Cabeca, bola(m, "Bochecha", 0.42, h * CF(s * 0.62, -0.26, -r * 0.72), rgb(240, 96, 80)))
		em(b.Cabeca, bloco(m, "Cenho", V(0.74, 0.24, 0.24), h * CF(s * 0.34, 0.5, -r * 0.9) * ANG(0, 0, rad(s * 24)), b.cabelo))
	end
	em(b.Cabeca, bola(m, "Bigode", V(1.1, 0.34, 0.36), h * CF(0, -0.3, -r * 0.94), b.cabelo))
	em(b.Tronco, bloco(m, "Cinto", V(2.5, 0.34, 1.9), CF(0, y - 0.86, 0), COR.preto))
	em(b.Tronco, bloco(m, "Fivela", V(0.5, 0.4, 0.1), CF(0, y - 0.86, -0.98), COR.amarelo))
	-- relógio do tamanho da pressa
	local pulso = b.BracoE.CFrame * CF(0, -0.62, 0)
	em(b.BracoE, cil(m, "Relogio", 1.1, 0.24, pulso * CF(-0.34, 0, 0) * ANG(0, 0, rad(90)), COR.amarelo))
	em(b.BracoE, cil(m, "Mostrador", 0.86, 0.26, pulso * CF(-0.36, 0, 0) * ANG(0, 0, rad(90)), COR.branco))
	em(b.BracoE, bloco(m, "Ponteiro", V(0.08, 0.4, 0.08), pulso * CF(-0.5, 0.14, 0), COR.vermelho))
end
function ACESSORIO.comprador(b)
	local m, em, h, r = b.m, b.em, b.h, b.r
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.3, r * 1.9, r * 2.1), h * CF(0, 0, 0.3), b.cabelo))
	em(b.Cabeca, cil(m, "AbaChapeu", r * 3.7, 0.16, h * CF(0, r * 0.62, 0.05) * ANG(rad(6), 0, 0), COR.creme))
	em(b.Cabeca, bola(m, "Chapeu", V(r * 1.9, r * 1.5, r * 1.9), h * CF(0, r * 0.82, 0.05), COR.creme))
	em(b.Cabeca, cil(m, "Fita", r * 1.96, 0.3, h * CF(0, r * 0.8, 0.05) * ANG(rad(6), 0, 0), COR.vermelho))
	for _, s in { -1, 1 } do
		em(b.Cabeca, bola(m, "Lente", V(0.82, 0.76, 0.22), h * CF(s * 0.44, 0.06, -r * 0.94), OCULOS))
	end
	local cores = { COR.amarelo, COR.vermelho, rgb(70, 190, 230), COR.verde }
	for i, braco in { b.BracoE, b.BracoE, b.BracoD, b.BracoD } do
		local s = if i <= 2 then -1 else 1
		local k = if i % 2 == 0 then 1 else -1
		local mao = braco.CFrame * CF(s * 0.36, -1.02, 0)
		em(braco, bloco(m, "Sacola", V(0.6, 1.3, 1.1), mao * CF(s * 0.12, -0.75, k * 0.6) * ANG(rad(k * 8), 0, 0), cores[i], { sombra = true }))
		em(braco, bloco(m, "Alca", V(0.1, 0.5, 0.5), mao * CF(s * 0.12, 0, k * 0.5), COR.branco))
	end
end
function ACESSORIO.distraido(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	em(b.Cabeca, bola(m, "Gorro", V(r * 2.12, r * 1.5, r * 2.12), h * CF(0, r * 0.52, 0.12) * ANG(rad(-8), 0, 0), COR.vermelho))
	em(b.Cabeca, bola(m, "Pompom", 0.5, h * CF(0, r * 1.26, 0.2), COR.branco))
	em(b.Tronco, bola(m, "Capuz", V(1.9, 0.9, 1.3), CF(0, y + 1.02, 0.46), b.Tronco.Color))
	-- fones enormes
	for _, s in { -1, 1 } do
		em(b.Cabeca, cil(m, "Fone", 1, 0.44, h * CF(s * (r + 0.12), 0, 0) * ANG(0, 0, rad(90)), COR.amarelo))
		em(b.Cabeca, cil(m, "Almofada", 0.6, 0.5, h * CF(s * (r + 0.14), 0, 0) * ANG(0, 0, rad(90)), COR.noite))
		em(b.Cabeca, bloco(m, "Arco", V(0.2, r * 1.3, 0.34), h * CF(s * r * 0.74, r * 0.78, 0) * ANG(0, 0, rad(s * 44)), COR.noite))
		em(b.Cabeca, bola(m, "Palpebra", V(0.56, 0.34, 0.5), h * CF(s * 0.38, 0.34, -r * 0.82), b.pele))
	end
	local mao = b.BracoD.CFrame * CF(-0.1, -1, -0.34)
	em(b.BracoD, bloco(m, "Celular", V(0.6, 0.12, 1), mao, COR.noite))
	em(b.BracoD, bloco(m, "Tela", V(0.5, 0.14, 0.84), mao, rgb(150, 230, 255), { mat = Mat.Neon }))
end
function ACESSORIO.exigente(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	local cinza = rgb(236, 226, 240)
	-- coque de três andares
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.2, r * 1.7, r * 2.1), h * CF(0, r * 0.4, 0.22), cinza))
	em(b.Cabeca, bola(m, "Coque", V(r * 1.9, 1, r * 1.9), h * CF(0, r * 1.3, 0.16), cinza))
	em(b.Cabeca, bola(m, "Coque", V(r * 1.4, 0.8, r * 1.4), h * CF(0, r * 1.9, 0.14), cinza))
	em(b.Cabeca, bola(m, "Laco", 0.4, h * CF(0, r * 2.4, 0.14), b.Tronco.Color))
	for _, s in { -1, 1 } do
		em(b.Cabeca, bola(m, "Aro", V(0.76, 0.42, 0.14), h * CF(s * 0.38, 0.1, -r * 0.9) * ANG(0, 0, rad(s * 20)), b.Tronco.Color))
		em(b.Cabeca, bola(m, "Brinco", 0.24, h * CF(s * r * 1, -0.42, 0), COR.amarelo))
	end
	em(b.Cabeca, bola(m, "Batom", V(0.42, 0.2, 0.2), h * CF(0, -0.46, -r * 0.88), COR.vermelho))
	-- vestido em sino
	em(b.Tronco, cil(m, "Saia", 1.9, 0.9, CF(0, y - 0.85, 0), b.Tronco.Color))
	em(b.Tronco, cil(m, "Saia", 2.5, 0.8, CF(0, y - 1.55, 0), b.Tronco.Color))
	em(b.Tronco, cil(m, "Barra", 2.56, 0.2, CF(0, y - 1.9, 0), COR.amarelo))
	for i = -2, 2 do
		em(b.Tronco, bola(m, "Perola", 0.26, CF(i * 0.26, y + 0.78 + math.abs(i) * 0.1, -0.52 + math.abs(i) * 0.06), COR.branco))
	end
	-- bolsa com cachorrinho dentro
	local mao = b.BracoE.CFrame * CF(-0.1, -1.36, 0)
	em(b.BracoE, bloco(m, "Bolsa", V(0.5, 0.8, 1.1), mao, COR.rosa, { sombra = true }))
	em(b.BracoE, bola(m, "Cachorro", 0.62, mao * CF(0, 0.6, -0.2), rgb(214, 164, 104)))
	em(b.BracoE, bola(m, "Orelha", V(0.14, 0.44, 0.2), mao * CF(-0.26, 0.86, -0.1), rgb(150, 100, 60)))
	em(b.BracoE, bola(m, "Orelha", V(0.14, 0.44, 0.2), mao * CF(0.26, 0.86, -0.1), rgb(150, 100, 60)))
	em(b.BracoE, bola(m, "FocinhoCao", 0.2, mao * CF(0, 0.58, -0.54), COR.preto))
end
function ACESSORIO.maluco(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	local op: Op = { mat = Mat.Metal, refl = 0.15 }
	-- panela na cabeça, por segurança
	em(b.Cabeca, cil(m, "Panela", r * 2.05, 0.95, h * CF(0, r * 0.86, 0) * ANG(0, 0, rad(-8)), COR.metal, op))
	em(b.Cabeca, cil(m, "Borda", r * 2.25, 0.16, h * CF(0.06, r * 0.42, 0) * ANG(0, 0, rad(-8)), COR.metal, op))
	em(b.Cabeca, cil(m, "Cabo", 0.26, 1.5, h * CF(r * 1.6, r * 0.6, 0) * ANG(0, 0, rad(82)), COR.preto))
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.2, 0.9, r * 1.6), h * CF(0, 0.1, 0.5), rgb(255, 120, 60)))
	-- um olho em cada fuso horário
	em(b.Cabeca, bola(m, "Olho", 0.86, h * CF(-0.4, 0.16, -r * 0.8), COR.branco))
	em(b.Cabeca, bola(m, "Pupila", 0.26, h * CF(-0.54, 0.34, -r * 1.13), COR.preto))
	em(b.Cabeca, bola(m, "Olho", 0.52, h * CF(0.42, 0.1, -r * 0.86), COR.branco))
	em(b.Cabeca, bola(m, "Pupila", 0.2, h * CF(0.5, 0, -r * 1.08), COR.preto))
	em(b.Cabeca, bola(m, "Sorriso", V(1.1, 0.44, 0.3), h * CF(0, -0.46, -r * 0.8), COR.vermelho))
	em(b.Cabeca, bloco(m, "Dentes", V(0.74, 0.16, 0.2), h * CF(0, -0.38, -r * 0.9), COR.branco))
	-- boia de pato
	for i = 0, 7 do
		local a = rad(i * 45 + 22.5)
		em(b.Tronco, bola(m, "Boia", 1.02, CF(math.sin(a) * 1.22, y - 0.56, math.cos(a) * 1.12), COR.amarelo))
	end
	em(b.Tronco, bola(m, "Pato", 0.86, CF(0, y + 0.18, -1.56), COR.amarelo))
	em(b.Tronco, bola(m, "BicoPato", V(0.5, 0.18, 0.5), CF(0, y + 0.06, -2), COR.laranja))
	for _, s in { -1, 1 } do
		em(b.Tronco, bola(m, "OlhoPato", 0.16, CF(s * 0.24, y + 0.34, -1.9), COR.preto))
	end
end
function ACESSORIO.vovo(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.16, r * 1.5, r * 2.1), h * CF(0, r * 0.42, 0.18), b.cabelo))
	em(b.Cabeca, bola(m, "Coque", 0.9, h * CF(0, r * 1.02, 0.56), b.cabelo))
	em(b.Cabeca, cil(m, "Palito", 0.1, 1.5, h * CF(0, r * 1.04, 0.56) * ANG(0, 0, rad(68)), COR.vermelho))
	for _, s in { -1, 1 } do
		em(b.Cabeca, cil(m, "Aro", 0.8, 0.1, h * CF(s * 0.41, 0.06, -r * 0.94) * ANG(rad(90), 0, 0), COR.amarelo))
		em(b.Cabeca, bola(m, "Bochecha", 0.36, h * CF(s * 0.6, -0.3, -r * 0.72), rgb(255, 150, 150)))
	end
	em(b.Tronco, bola(m, "Xale", V(2.3, 0.9, 1.8), CF(0, y + 0.5, 0.05), rgb(250, 236, 246)))
	em(b.Tronco, cil(m, "Saia", 1.8, 1, CF(0, y - 0.9, 0), b.Tronco.Color))
	for i = 0, 5 do
		local a = rad(i * 60)
		em(b.Tronco, bola(m, "Flor", 0.24, CF(math.sin(a) * 0.9, y - 0.85 + (i % 2) * 0.3, math.cos(a) * 0.9), COR.amarelo))
	end
	local mao = b.BracoD.CFrame * CF(0, -0.82, -0.3)
	local alt = mao.Position.Y
	em(b.BracoD, cil(m, "Bengala", 0.18, alt, CF(mao.Position.X, alt / 2, mao.Position.Z), COR.madeira))
	em(b.BracoD, bola(m, "Castao", V(0.24, 0.24, 0.7), CF(mao.Position.X, alt, mao.Position.Z + 0.1), COR.madeira))
end
function ACESSORIO.ninja(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	local pano = b.Tronco.Color
	em(b.Cabeca, bola(m, "Capuz", r * 2.1, h * CF(0, 0, 0.06), pano))
	em(b.Cabeca, bola(m, "Fresta", V(r * 1.62, 0.52, 0.8), h * CF(0, 0.1, -r * 0.7), b.pele))
	for _, s in { -1, 1 } do
		em(b.Cabeca, bola(m, "Olho", V(0.4, 0.3, 0.2), h * CF(s * 0.34, 0.1, -r * 1.06), COR.branco))
		em(b.Cabeca, bola(m, "Pupila", 0.18, h * CF(s * 0.28, 0.1, -r * 1.12), COR.preto))
		em(b.Cabeca, bloco(m, "Cenho", V(0.5, 0.12, 0.16), h * CF(s * 0.32, 0.32, -r * 1.04) * ANG(0, 0, rad(s * 18)), COR.preto))
		em(b.Cabeca, bloco(m, "Ponta", V(0.36, 0.1, 1.2), h * CF(s * 0.2, 0.42, r + 0.6) * ANG(rad(10 + s * 14), rad(s * 14), 0), COR.vermelho))
	end
	em(b.Cabeca, cil(m, "Faixa", r * 2.14, 0.3, h * CF(0, 0.5, 0.06), COR.vermelho))
	em(b.Tronco, bloco(m, "Cinto", V(1.5, 0.26, 1.06), CF(0, y - 0.66, 0), COR.vermelho))
	-- a katana é um alho-poró
	local costas = CF(0, y + 0.2, 0.74) * ANG(0, 0, rad(38))
	em(b.Tronco, cil(m, "AlhoPoro", 0.36, 1.9, costas * CF(0, -0.6, 0), COR.branco))
	em(b.Tronco, cil(m, "Folha", 0.4, 1.2, costas * CF(0, 0.9, 0), rgb(120, 200, 90)))
	em(b.Tronco, bola(m, "Folha", V(0.3, 1.2, 0.14), costas * CF(-0.26, 1.8, 0) * ANG(0, 0, rad(22)), rgb(70, 160, 70)))
	em(b.Tronco, bola(m, "Folha", V(0.3, 1.2, 0.14), costas * CF(0.26, 1.8, 0) * ANG(0, 0, rad(-22)), rgb(70, 160, 70)))
end
function ACESSORIO.turista(b)
	local m, em, h, r, y = b.m, b.em, b.h, b.r, b.yT
	local palha = rgb(236, 200, 120)
	em(b.Cabeca, bola(m, "Cabelo", V(r * 2.06, r * 1.2, r * 2.06), h * CF(0, r * 0.3, 0.16), b.cabelo))
	em(b.Cabeca, cil(m, "AbaChapeu", r * 3.3, 0.18, h * CF(0, r * 0.72, 0) * ANG(rad(-4), 0, 0), palha, { mat = Mat.Fabric }))
	em(b.Cabeca, cil(m, "Chapeu", r * 1.7, 0.8, h * CF(0, r * 0.72 + 0.4, 0) * ANG(rad(-4), 0, 0), palha, { mat = Mat.Fabric }))
	em(b.Cabeca, cil(m, "Fita", r * 1.76, 0.24, h * CF(0, r * 0.72 + 0.2, 0) * ANG(rad(-4), 0, 0), COR.vermelho))
	em(b.Cabeca, bloco(m, "Oculos", V(1.5, 0.5, 0.24), h * CF(0, 0.1, -r * 0.92), OCULOS))
	em(b.Cabeca, bola(m, "Nariz", 0.36, h * CF(0, -0.14, -r), COR.branco)) -- protetor solar
	for i, p in { V(-0.6, 0.4, -0.62), V(0.62, 0.2, -0.62), V(-0.34, -0.5, -0.78), V(0.5, -0.6, -0.7) } do
		em(b.Tronco, bola(m, "Flor", V(0.44, 0.44, 0.16), CF(0, y, 0) * CF(p), if i % 2 == 0 then COR.amarelo else COR.branco))
	end
	em(b.Tronco, bloco(m, "Camera", V(0.9, 0.6, 0.4), CF(0, y - 0.05, -0.98), OCULOS))
	em(b.Tronco, cil(m, "Lente", 0.46, 0.3, CF(0, y - 0.05, -1.3) * ANG(rad(90), 0, 0), COR.metal))
	em(b.Tronco, bola(m, "Flash", 0.18, CF(0.3, y + 0.28, -1), COR.amarelo))
	em(b.Tronco, bloco(m, "Mochila", V(1.7, 1.9, 0.9), CF(0, y + 0.1, 1.06), COR.verde, { sombra = true }))
	em(b.Tronco, cil(m, "Colchonete", 0.6, 2.1, CF(0, y + 1.2, 1.06) * ANG(0, 0, rad(90)), COR.laranja))
	local mao = b.BracoE.CFrame * CF(0, -1, -0.5) * ANG(rad(-40), 0, 0)
	em(b.BracoE, bloco(m, "Mapa", V(1.4, 0.05, 1), mao, rgb(250, 244, 214)))
	em(b.BracoE, bloco(m, "Rota", V(0.8, 0.07, 0.1), mao * ANG(0, rad(30), 0), COR.vermelho))
end

-- Boneco ~5.5 studs, frente -Z, pivô (= centro da Raiz) nos pés. Raiz ancorada; o resto segue por Motor6D.
-- Motores: Raiz.{Tronco,PernaE,PernaD} e Tronco.{Cabeca,BracoE,BracoD}. Os eixos das juntas são os do boneco:
-- Transform = CFrame.Angles(a, 0, 0) com a > 0 leva braço ou perna para a FRENTE.
function M.cliente(tipoVisual: string, semente: number): Model
	local tipo = if CORPO[tipoVisual] then tipoVisual else "apressado"
	local c = CORPO[tipo]
	local estado = math.floor(math.abs(semente)) % 233280
	local function sorte(lista: { any }): any
		estado = (estado * 9301 + 49297) % 233280
		return lista[1 + math.floor(estado / 233280 * #lista)]
	end
	sorte({ 0 })
	local m = modelo("Boneco_" .. tipo)
	local raiz = bloco(m, "Raiz", V(1, 1, 1), CF(), COR.branco, { transp = 1 })
	raiz.Anchored = true
	m.PrimaryPart = raiz
	local pele, cabelo, roupa = c.pele or sorte(PELES), c.cabelo or sorte(CABELOS), sorte(c.roupa)
	local yT = c.perna + c.tronco.Y * 0.44
	local r = c.cabeca / 2
	local yC = yT + c.tronco.Y * 0.42 + r * 0.9
	local h = CF(0, yC, -0.06)
	local function junta(p0: BasePart, p1: BasePart, onde: Vector3)
		local j = Instance.new("Motor6D")
		j.Name = p1.Name
		j.Part0 = p0
		j.Part1 = p1
		j.C0 = p0.CFrame:Inverse() * CF(onde)
		j.C1 = p1.CFrame:Inverse() * CF(onde)
		j.Parent = p0
	end
	local function em(membro: BasePart, p: Part): Part
		solda(membro, p)
		return p
	end
	local tronco = bola(m, "Tronco", c.tronco, CF(0, yT, 0), roupa, { sombra = true })
	local cabeca = bola(m, "Cabeca", c.cabeca, h, pele, { sombra = true })
	junta(raiz, tronco, V(0, c.perna, 0))
	junta(tronco, cabeca, V(0, yC - r * 0.92, 0))
	local boneco: any = { m = m, sorte = sorte, em = em, pele = pele, cabelo = cabelo, Tronco = tronco, Cabeca = cabeca, h = h, r = r, yT = yT }
	local ombro = V(c.tronco.X / 2 - 0.08, yT + c.tronco.Y * 0.24, 0)
	local quadril = V(math.max(0.4, c.tronco.X * 0.24), c.perna, 0)
	for _, lado in { "E", "D" } do
		local s = if lado == "E" then -1 else 1
		-- braço: manga + mão; o pivô da peça é o meio da manga
		local braco = bola(m, "Braco" .. lado, V(0.56, 1.5, 0.6), CF(s * (ombro.X + 0.2), ombro.Y - 0.52, 0) * ANG(0, 0, rad(s * 14)), c.manga or roupa)
		junta(tronco, braco, V(s * ombro.X, ombro.Y, 0))
		em(braco, bola(m, "Mao", 0.52, braco.CFrame * CF(0, -0.78, 0), if c.manga then c.manga else pele))
		boneco["Braco" .. lado] = braco
		local alt = c.perna - 0.15
		local perna = cil(m, "Perna" .. lado, 0.58, alt, CF(s * quadril.X, 0.15 + alt / 2, 0), c.calca)
		junta(raiz, perna, V(s * quadril.X, quadril.Y, 0))
		em(perna, bola(m, "Sapato", V(0.72, 0.5, 1.12), CF(s * quadril.X, 0.25, -0.16), if tipo == "maluco" and s > 0 then COR.vermelho else c.sapato))
		boneco["Perna" .. lado] = perna
	end
	if not c.semOlhos then
		for _, p in olhos(m, h * CF(0, 0.12, -r * 0.86), 0.5, 0.78) do
			em(cabeca, p)
		end
	end
	if tipo ~= "ninja" and tipo ~= "maluco" and tipo ~= "exigente" then
		em(cabeca, bola(m, "Boca", V(0.5, 0.14, 0.16), h * CF(0, -0.42, -r * 0.9) * ANG(0, 0, rad(sorte({ -8, 0, 8 }))), rgb(130, 50, 50)))
	end
	ACESSORIO[tipo](boneco)
	return m
end

return M
