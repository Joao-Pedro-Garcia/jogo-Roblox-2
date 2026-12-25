-- Exporta assets/Mercado.rbxm para JSON, para o tools/render_mapa.py montar e renderizar no Blender.
-- Uso: lune run tools/exportar_cena.luau saida.json [povoar|catalogo]
--   povoar   = põe produtos, clientes, carrinhos e confusão em cena (só no JSON; o rbxm não muda)
--   catalogo = ignora o mapa e enfileira todos os modelos de src/shared/Modelos.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Ambiente = require("../src/world/Ambiente")
local Layout = Ambiente.carregar("src/shared/Layout")
local Modelos = Ambiente.carregar("src/shared/Modelos")
local Produtos = Ambiente.carregar("src/shared/Produtos")
local Cosmeticos = Ambiente.carregar("src/shared/Cosmeticos")
local V, CF, ANG = roblox.Vector3.new, roblox.CFrame.new, roblox.CFrame.Angles
local rad = math.rad

local saida, modo = process.args[1], process.args[2]
if not saida then
	print("Uso: lune run tools/exportar_cena.luau saida.json [povoar|catalogo]")
	process.exit(1)
end

local cena = { pecas = {}, luzes = {} }
local function cor(c)
	return { c.R, c.G, c.B }
end
local function udim2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
-- Árvore de interface de uma SurfaceGui
local function interface(o)
	local r = { filhos = {} }
	for _, f in o:GetChildren() do
		if f:IsA("GuiObject") and f.Visible then
			local n = interface(f)
			n.pos, n.tam, n.ancora = udim2(f.Position), udim2(f.Size), { f.AnchorPoint.X, f.AnchorPoint.Y }
			n.rot, n.z = f.Rotation, f.ZIndex
			n.fundo, n.fundoTransp = cor(f.BackgroundColor3), f.BackgroundTransparency
			if f:IsA("TextLabel") then
				n.texto, n.cor = f.Text, cor(f.TextColor3)
				n.fonte = string.match(f.FontFace.Family, "([^/]+)%.json$")
				n.lado = f.TextXAlignment.Name
			end
			table.insert(r.filhos, n)
		elseif f:IsA("UICorner") then
			r.raio = f.CornerRadius.Scale
		elseif f:IsA("UIStroke") then
			r.contorno, r.espessura = cor(f.Color), f.Thickness
		end
	end
	return r
end
local function forma(p)
	local malha = p:FindFirstChildOfClass("SpecialMesh")
	if malha then
		return "Ellipsoid"
	elseif p:IsA("WedgePart") then
		return "Wedge"
	elseif p:IsA("Part") then
		return p.Shape.Name
	end
	return "Block"
end
local function exportar(raiz)
	local lista = raiz:GetDescendants()
	table.insert(lista, raiz)
	for _, p in lista do
		if p:IsA("BasePart") then
			local n = { n = p.Name, f = forma(p), s = { p.Size.X, p.Size.Y, p.Size.Z }, cf = { p.CFrame:GetComponents() }, c = cor(p.Color), m = p.Material.Name, t = p.Transparency, r = p.Reflectance }
			local guis = {}
			for _, g in p:GetChildren() do
				if g:IsA("SurfaceGui") and g.Enabled then
					local i = interface(g)
					i.face, i.pps = g.Face.Name, g.PixelsPerStud
					table.insert(guis, i)
				elseif g:IsA("Light") then
					table.insert(cena.luzes, { cf = n.cf, tipo = g.ClassName, alcance = g.Range, brilho = g.Brightness, c = cor(g.Color) })
				end
			end
			if #guis > 0 then
				n.gui = guis
			end
			if n.t < 1 or n.gui then
				table.insert(cena.pecas, n)
			end
		end
	end
end
local function colocar(m, cf)
	m:PivotTo(cf)
	exportar(m)
end

if modo == "catalogo" then
	local x, z = 0, 0
	local function fila(m, passo)
		x += passo / 2
		colocar(m, CF(x, 0, z))
		x += passo / 2
	end
	for _, p in Produtos.lista do
		fila(Modelos.produto(p.id), 2.4)
	end
	x, z = 0, 5
	for _, p in Produtos.lista do
		x += 2.2
		colocar(Modelos.caixa(p.id, 6), CF(x - 0.4, 1.05, z) * ANG(0, rad(20), 0))
		x += 0.6
	end
	x, z = 0, 11
	for _, t in { "apressado", "indeciso", "impaciente", "comprador", "distraido", "exigente", "maluco", "vovo", "ninja", "turista" } do
		fila(Modelos.cliente(t, 3), 5)
	end
	x, z = 0, 19
	for _, i in Cosmeticos.itens do
		if i.cat == "carrinho" then
			fila(Modelos.carrinho(i.id), 5.4)
		end
	end
	fila(Modelos.galinha(), 4)
	x += 1
	colocar(Modelos.melancia(6), CF(x + 3, 3, z))
	x += 9
	fila(Modelos.poca(2, Modelos.cores.rosa), 6)
	x, z = 0, 26
	for _, i in Cosmeticos.itens do
		local h = i.cat == "chapeu" and Modelos.chapeu(i.id)
		if h then
			x += 3.4
			local cabeca = Modelos.bola(nil, "Cabeca", 1.25, CF(x, 1.9, z), roblox.Color3.fromRGB(240, 190, 150))
			exportar(cabeca)
			colocar(h, CF(x, 2.5, z))
		elseif i.cat == "ferramenta" then
			x += 2.4
			colocar(Modelos.esfregao(i.cor), CF(x, 4, z))
		end
	end
else
	local mapa = roblox.deserializeModel(fs.readFile(Ambiente.raiz .. "assets/Mercado.rbxm"))[1]
	local fechadas = { sorvete = modo == "povoar" }
	for _, m in mapa.Prateleiras:GetChildren() do
		if not fechadas[m.Name] then
			m.Tapume:Destroy()
		end
	end
	if modo == "povoar" then
		for i, m in mapa.Prateleiras:GetChildren() do
			local qtd = if fechadas[m.Name] then 0 elseif m.Name == "feijao" then 9 elseif m.Name == "arroz" then 17 else 24
			for k = 1, qtd do
				colocar(Modelos.produto(m.Name), m.Vagas[string.format("V%02d", k)].CFrame)
			end
		end
		for i, m in mapa.Paletes:GetChildren() do
			for k = 1, 1 + (i * 5) % 8 do
				colocar(Modelos.caixa(m.Name, 6), m.Vagas["V" .. k].CFrame)
			end
		end
		local tipos = { "apressado", "indeciso", "impaciente", "comprador", "distraido", "exigente", "maluco", "vovo", "ninja", "turista" }
		local function gente(i, pos, para)
			colocar(Modelos.cliente(tipos[(i - 1) % #tipos + 1], i * 37), roblox.CFrame.lookAt(pos, V(para.X, pos.Y, para.Z)))
		end
		local n = 0
		for c = 1, 3 do
			for lugar = 1, ({ 5, 3, 4 })[c] do
				n += 1
				local pos = Layout.posFila(c, lugar)
				gente(n, pos, if lugar == 1 then V(pos.X - 4, 0, pos.Z) else pos + V(0, 0, 5))
			end
		end
		gente(13, V(-25, 0, -8), V(-20, 0, -8))
		gente(16, V(-14, 0, 2), V(-19, 0, 1))
		gente(14, V(6, 0, -9), V(1, 0, -9))
		gente(17, V(26, 0, 50), V(26, 0, 40))
		gente(20, V(33, 0, -6), V(40, 0, -5))
		gente(12, V(-24, 0, -23.5), V(-24, 0, -30))
		for i, skin in { "c_padrao", "c_taxi", "c_bolha", "c_foguete" } do
			local m = Modelos.carrinho(skin)
			if i == 2 then
				for k = 1, 3 do
					local v = m.PrimaryPart["Vaga" .. k]
					local cx = Modelos.caixa(({ "refri", "biscoito", "leite" })[k], 6)
					colocar(cx, CF(-8, 0, 6) * ANG(0, rad(-24), 0) * CF(0, 1.6, 0) * v.CFrame)
				end
				colocar(m, CF(-8, 0, 6) * ANG(0, rad(-24), 0))
			else
				colocar(m, CF(Layout.baiaCarrinhos[i]))
			end
		end
		colocar(Modelos.melancia(6), CF(9, 3, 4) * ANG(rad(-10), rad(200), 0))
		for i, p in { V(-12, 0, -14), V(14, 0, -13), V(20, 0, 14), V(-34, 0, 14), V(3, 0, 52) } do
			colocar(Modelos.galinha(), CF(p) * ANG(0, rad(i * 80), 0))
		end
		colocar(Modelos.poca(2.4, roblox.Color3.fromRGB(150, 210, 255)), CF(-35, 0, 3))
		colocar(Modelos.poca(1.8, Modelos.cores.rosa), CF(12, 0, -20))
		colocar(Modelos.caminhao(), CF(Layout.caminhao.parado))
		for i, id in { "arroz", "cafe", "banana", "refri", "sabao" } do
			colocar(Modelos.caixa(id, 6), CF(-6 + i * 2.7, 1.05, -60 + (i % 3) * 1.4) * ANG(0, rad(i * 25), 0))
		end
	end
	exportar(mapa)
end

fs.writeFile(saida, serde.encode("json", cena))
print(`{saida}: {#cena.pecas} peças visíveis, {#cena.luzes} luzes`)
