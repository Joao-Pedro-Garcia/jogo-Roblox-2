-- Setores de venda: prateleiras, balcões, paletes, caixas e tudo em que se mexe dentro da loja.
local Shared = script.Parent.Parent.shared
local Layout = require(Shared.Layout)
local Produtos = require(Shared.Produtos)
local Modelos = require(Shared.Modelos)
local P = require(script.Parent.Pecas)
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb, rad = Color3.fromRGB, math.rad
local Mat, Fonte = Enum.Material, Enum.Font
local COR = Modelos.cores
local bloco, cil, bola, cunha, texto = Modelos.bloco, Modelos.cil, Modelos.bola, Modelos.cunha, Modelos.texto
local SOMBRA: Modelos.Op = { sombra = true }
local VIDRO: Modelos.Op = { transp = 0.78, refl = 0.1 }
local GELO = rgb(190, 232, 255)

local function preco(p: any): string
	return `R$ {p.preco}`
end
-- Testeira com nome e preço do produto: a etiqueta oficial do setor
local function testeira(m: Model, cf: CFrame, larg: number, alt: number, prod: any, fundo: Color3)
	local g = P.placa(m, "Etiqueta", larg, alt, cf, fundo, math.min(48, 88 / alt), 0.35)
	local estrela = math.min(alt * 1.3, 2.6)
	texto(g, string.upper(prod.nome), 0.5 - estrela / larg * 0.5, 0.52, 0.94 - estrela / larg * 1.2, 0.72, COR.branco, { contorno = COR.noite, espessura = 4 })
	P.estrela(g, larg, alt, 1 - estrela * 0.62 / larg, 0.5, estrela, COR.amarelo, preco(prod), COR.vermelho)
end
-- Tapume de setor bloqueado: o cliente esconde quando o nível libera
local function tapume(m: Model, cf: CFrame, larg: number, alt: number, nivel: number)
	local t = P.modelo(m, "Tapume")
	local g, p = P.placa(t, "Tabua", larg, alt, cf * CF(0, alt / 2, 0), COR.madeira, math.min(24, 90 / alt * 1.6), 0.3)
	p.Material = Mat.WoodPlanks
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, true, true, true
	P.zebra(g, 0.5, 0.07, 1, 0.14)
	P.zebra(g, 0.5, 0.93, 1, 0.14)
	Modelos.quadro(g, 0.5, 0.5, math.min(0.9, 9 / larg), 0.56, COR.creme, { contorno = COR.noite, espessura = 4, rot = -2, raio = 0.08 })
	texto(g, "EM OBRAS", 0.5, 0.42, math.min(0.8, 8 / larg), 0.3, COR.vermelho, { rot = -2 })
	texto(g, `Abre no nível {nivel}. Capacete não incluso.`, 0.5, 0.65, math.min(0.8, 8 / larg), 0.16, COR.noite, { fonte = Fonte.FredokaOne, rot = -2 })
	t.PrimaryPart = p
end
-- 24 vagas em `linhas` fileiras; enche da esquerda para a direita de quem olha, coluna por coluna
local function vagas(m: Model, linhas: number, larg: number, onde: (linha: number, x: number) -> CFrame)
	local pasta = P.pasta(m, "Vagas")
	local colunas = 24 / linhas
	local n = 0
	for c = 0, colunas - 1 do
		local x = larg / 2 - (c + 0.5) * larg / colunas
		for l = 1, linhas do
			n += 1
			P.vaga(pasta, string.format("V%02d", n), onde(l, x))
		end
	end
end

-- PRATELEIRAS: cf no centro da base, -Z para o corredor; L = comprimento, D = profundidade ----------------------------

local MONTAR: { [string]: (Model, CFrame, number, number, number, any) -> () } = {}

function MONTAR.gondola(m, cf, L, H, D, prod)
	local z = D / 2
	bloco(m, "Rodape", V(L, 0.8, D - 0.15), cf * CF(0, 0.4, 0.05), COR.noite, SOMBRA)
	bloco(m, "Costas", V(L, H - 1.6, 0.25), cf * CF(0, H / 2 - 0.2, z - 0.13), rgb(255, 232, 178), SOMBRA)
	for i, t in { { 0.9, D - 0.1 }, { 3.4, D - 0.55 } } do
		local y, prof = t[1], t[2]
		bloco(m, "Tabua", V(L - 0.3, 0.2, prof), cf * CF(0, y - 0.1, z - prof / 2), COR.vermelho, SOMBRA)
		local g = P.placa(m, "Trilho", L - 0.3, 0.44, cf * CF(0, y - 0.12, z - prof - 0.04), COR.amarelo, 60, 0.1)
		for k = 0, 3 do
			texto(g, if i == 1 then preco(prod) else string.upper(prod.nome), 0.125 + k * 0.25, 0.5, 0.2, 0.86, COR.noite, { fonte = Fonte.FredokaOne })
		end
	end
	for _, s in { -1, 1 } do
		bloco(m, "Lateral", V(0.2, H - 0.9, D - 0.1), cf * CF(s * (L / 2 - 0.1), H / 2, 0.05), COR.vermelho, SOMBRA)
	end
	testeira(m, cf * CF(0, H - 0.65, -0.1), L, 1.3, prod, COR.vermelho)
	vagas(m, 2, L - 1, function(l, x)
		return cf * CF(x, if l == 1 then 0.9 else 3.4, if l == 1 then -0.2 else 0.1)
	end)
end

function MONTAR.geladeira(m, cf, L, H, D, prod)
	local z1 = D / 2 - 0.5 -- a parede da loja come meio stud
	local cor = if prod.id == "leite" then rgb(50, 120, 220) else prod.cor
	bloco(m, "Base", V(L, 1, D - 0.6), cf * CF(0, 0.5, -0.2), COR.noite, SOMBRA)
	bloco(m, "Fundo", V(L, H - 1, 0.3), cf * CF(0, H / 2 + 0.4, z1 - 0.15), rgb(236, 248, 255))
	bloco(m, "Cabeca", V(L, 1.7, D - 0.5), cf * CF(0, H - 0.85, -0.25), cor, SOMBRA)
	bloco(m, "LuzFria", V(L - 1, 0.12, 0.4), cf * CF(0, H - 1.76, -0.9), rgb(226, 246, 255), { mat = Mat.Neon })
	for _, s in { -1, 1 } do
		bloco(m, "Lateral", V(0.4, H - 1, D - 0.5), cf * CF(s * (L / 2 - 0.2), H / 2 + 0.2, -0.25), cor, SOMBRA)
	end
	for _, y in { 1.1, 3.2, 5.3 } do
		bloco(m, "Grade", V(L - 0.8, 0.12, 2.4), cf * CF(0, y - 0.06, 0.1), rgb(205, 216, 228))
	end
	local w = (L - 0.8) / 4
	for i = 0, 3 do
		local x = -L / 2 + 0.4 + (i + 0.5) * w
		bloco(m, "Vidro", V(w - 0.3, H - 2.9, 0.1), cf * CF(x, H / 2 - 0.35, -D / 2 + 0.2), GELO, VIDRO)
		bloco(m, "Montante", V(0.3, H - 2.6, 0.26), cf * CF(x - w / 2, H / 2 - 0.35, -D / 2 + 0.2), COR.branco)
		cil(m, "Puxador", 0.18, 1.8, cf * CF(x + (if i % 2 == 0 then -1 else 1) * (w / 2 - 0.4), 4, -D / 2), COR.metal)
	end
	bloco(m, "Montante", V(0.3, H - 2.6, 0.26), cf * CF(L / 2 - 0.4, H / 2 - 0.35, -D / 2 + 0.2), COR.branco)
	testeira(m, cf * CF(0, H - 0.8, -D / 2 - 0.05), L - 0.4, 1.35, prod, cor)
	vagas(m, 3, L - 1.1, function(l, x)
		return cf * CF(x, 1.1 + (l - 1) * 2.1, -0.5)
	end)
end

function MONTAR.freezer(m, cf, L, H, D, prod)
	local rosa = rgb(255, 130, 175)
	bloco(m, "Base", V(L, 1.5, D - 0.6), cf * CF(0, 0.75, -0.25), COR.branco, SOMBRA)
	bloco(m, "Faixa", V(L + 0.06, 0.5, D - 0.54), cf * CF(0, 1.1, -0.25), rosa)
	for _, s in { -1, 1 } do
		bloco(m, "Parede", V(L, H - 1.9, 0.4), cf * CF(0, H / 2 + 0.55, -0.25 + s * (D / 2 - 0.5)), COR.branco, SOMBRA)
		bloco(m, "Borda", V(L + 0.1, 0.3, 0.6), cf * CF(0, H - 0.35, -0.25 + s * (D / 2 - 0.5)), rosa)
		bloco(m, "Parede", V(0.4, H - 1.9, D - 1.4), cf * CF(s * (L / 2 - 0.2), H / 2 + 0.55, -0.25), COR.branco)
		bloco(m, "Borda", V(0.6, 0.3, D - 1), cf * CF(s * (L / 2 - 0.25), H - 0.36, -0.25), rosa)
		bloco(m, "Tampa", V(L / 2 - 0.2, 0.1, D - 1.3), cf * CF(s * (L / 4 - 0.1), H - 0.45 + s * 0.06, -0.25), GELO, VIDRO)
	end
	bloco(m, "Gelo", V(L - 0.8, 0.2, D - 1.3), cf * CF(0, 1.6, -0.25), rgb(236, 250, 255))
	local g = P.placa(m, "Etiqueta", L - 1, 1.1, cf * CF(0, 2.55, -D / 2 + 0.02), rosa, 60, 0.1)
	texto(g, "SORVETE VULCÃO", 0.4, 0.5, 0.7, 0.84, COR.branco, { contorno = COR.noite, espessura = 4 })
	texto(g, preco(prod), 0.88, 0.5, 0.2, 0.8, COR.amarelo, { contorno = COR.noite, espessura = 4 })
	vagas(m, 3, L - 1.3, function(l, x)
		return cf * CF(x, 1.7, -1.85 + (l - 1) * 1.6)
	end)
end

function MONTAR.banca(m, cf, L, H, D, prod)
	local tabua: Modelos.Op = { mat = Mat.WoodPlanks, sombra = true }
	local claro, escuro = rgb(206, 150, 90), rgb(150, 98, 54)
	local rampa = cf * CF(0, 2.1, -0.2) * ANG(rad(16), 0, 0)
	bloco(m, "Saia", V(L, 1.5, 0.3), cf * CF(0, 0.75, -D / 2 + 0.3), claro, tabua)
	bloco(m, "Rampa", V(L, 0.3, 6.2), rampa, claro, tabua)
	bloco(m, "Beira", V(L + 0.2, 0.7, 0.3), rampa * CF(0, 0.2, -3.15), escuro, tabua)
	for i = 0, 4 do
		bloco(m, "Divisa", V(0.2, 0.6, 6), rampa * CF(-L / 2 + 0.1 + i * (L - 0.2) / 4, 0.3, 0), escuro, tabua)
	end
	for _, s in { -1, 1 } do
		bloco(m, "Lateral", V(0.3, 2, 6), cf * CF(s * (L / 2 - 0.2), 1, 0), escuro, tabua)
		for _, z in { -D / 2 + 0.3, D / 2 - 0.4 } do
			cil(m, "Mastro", 0.45, 9, cf * CF(s * (L / 2 - 0.1), 4.5, z), escuro, { mat = Mat.Wood, sombra = true })
		end
	end
	P.toldo(m, cf * CF(0, 9.9, D / 2 - 0.2), L + 1, D + 0.8, 1.9, 9, COR.verde, COR.creme)
	local g = P.placa(m, "Etiqueta", 9, 1.9, cf * CF(0, 7, -D / 2 - 0.5) * ANG(0, 0, rad(2)), COR.noite, 44, 0.25)
	texto(g, "BANANA NERVOSA", 0.4, 0.36, 0.74, 0.56, COR.amarelo)
	texto(g, "Não encare. Ela percebe.", 0.4, 0.8, 0.74, 0.3, COR.creme, { fonte = Fonte.FredokaOne })
	P.estrela(g, 9, 1.9, 0.89, 0.5, 2, COR.vermelho, preco(prod), COR.branco)
	for _, s in { -1, 1 } do
		cil(m, "Corda", 0.08, 1, cf * CF(s * 3.8, 8.3, -D / 2 - 0.5), COR.creme)
	end
	vagas(m, 3, L - 0.6, function(l, x)
		return rampa * CF(x, 0.15, -2 + (l - 1) * 1.95)
	end)
end

-- Vitrine com três degraus, usada por padaria e açougue
local function vitrine(m: Model, cf: CFrame, L: number, H: number, D: number, cor: Color3, forro: Color3)
	local z0, z1 = -D / 2, D / 2
	bloco(m, "Base", V(L, 1.2, D), cf * CF(0, 0.6, 0), cor, SOMBRA)
	bloco(m, "Rodape", V(L + 0.05, 0.4, D + 0.05), cf * CF(0, 0.2, 0), COR.noite)
	bloco(m, "Costas", V(L, H - 1.2, 0.2), cf * CF(0, H / 2 + 0.6, z1 - 0.1), forro, SOMBRA)
	for l = 1, 3 do
		bloco(m, "Degrau", V(L - 0.4, 0.14, 1), cf * CF(0, 1.13 + (l - 1) * 1.12, z0 + 0.62 + (l - 1) * 0.55), COR.creme)
	end
	for _, s in { -1, 1 } do
		bloco(m, "Lateral", V(0.25, H - 1.3, D), cf * CF(s * (L / 2 - 0.12), H / 2 + 0.55, 0), cor)
	end
	bloco(m, "Tampo", V(L + 0.2, 0.25, D + 0.1), cf * CF(0, H - 0.1, 0), COR.creme, SOMBRA)
	bloco(m, "Vidro", V(L - 0.4, H - 1.5, 0.08), cf * CF(0, H / 2 + 0.5, z0 + 0.06), GELO, VIDRO)
	bloco(m, "LuzVitrine", V(L - 0.8, 0.1, 0.2), cf * CF(0, H - 0.3, z0 + 0.4), rgb(255, 244, 214), { mat = Mat.Neon })
end

function MONTAR.padaria(m, cf, L, H, D, prod)
	vitrine(m, cf, L, H, D, rgb(196, 124, 62), rgb(255, 226, 170))
	-- cestos de pão em cima do balcão
	for i, x in { -5.2, -2.9, 5 } do
		cil(m, "Cesto", 1.9, 0.8, cf * CF(x, H + 0.4, 0.1), rgb(206, 160, 96), { mat = Mat.Fabric, sombra = true })
		for k = 0, 3 do
			bola(m, "Baguete", V(0.36, 1.9, 0.36), cf * CF(x + (k - 1.5) * 0.36, H + 1.3 + (k % 2) * 0.2, 0.1) * ANG(rad(k * 8 - 12), 0, rad((k - 1.5) * -14)), if (k + i) % 2 == 0 then prod.cor else rgb(236, 184, 110))
		end
	end
	testeira(m, cf * CF(0, 0.72, -D / 2 - 0.06), 9, 0.9, prod, COR.vermelho)
	vagas(m, 3, L - 1, function(l, x)
		return cf * CF(x, 1.2 + (l - 1) * 1.12, -D / 2 + 0.6 + (l - 1) * 0.55) * ANG(rad(-6), 0, 0)
	end)
end

function MONTAR.acougue(m, cf, L, H, D, prod)
	vitrine(m, cf, L, H, D, rgb(200, 40, 52), rgb(255, 236, 232))
	-- tábua, cutelo e balança
	cil(m, "Tabua", 2.4, 0.5, cf * CF(5, H + 0.25, 0.1), COR.madeira, { mat = Mat.Wood, sombra = true })
	bloco(m, "Cutelo", V(1.3, 0.9, 0.1), cf * CF(5.1, H + 0.95, 0) * ANG(0, 0, rad(-24)), COR.metal, { mat = Mat.Metal })
	cil(m, "CaboCutelo", 0.24, 1, cf * CF(4.1, H + 1.45, 0) * ANG(0, 0, rad(66)), COR.preto)
	bloco(m, "Balanca", V(1.7, 0.7, 1.4), cf * CF(-5.4, H + 0.35, 0), COR.branco, SOMBRA)
	cil(m, "Prato", 1.7, 0.12, cf * CF(-5.4, H + 0.86, 0), COR.metal, { mat = Mat.Metal })
	bola(m, "Bisteca", V(1.2, 0.4, 0.8), cf * CF(-5.4, H + 1.05, 0), prod.cor)
	testeira(m, cf * CF(0, 0.72, -D / 2 - 0.06), 10, 0.9, prod, COR.noite)
	vagas(m, 3, L - 0.8, function(l, x)
		return cf * CF(x, 1.2 + (l - 1) * 1.12, -D / 2 + 0.62 + (l - 1) * 0.55) * ANG(rad(14), 0, 0)
	end)
end

local function prateleiras(mapa: Model)
	local pasta = P.pasta(mapa, "Prateleiras")
	for _, prod in Produtos.lista do
		local d = Layout.prateleiras[prod.id]
		local m = P.interativo(pasta, prod.id, "Prateleira", { Produto = prod.id, Estoque = 0, Capacidade = 24, Bloqueada = false, Nivel = prod.nivel })
		local cf = P.olhando(d.pos, d.face)
		local aoLongoZ = d.face.X ~= 0
		local L, D = if aoLongoZ then d.tam.Z else d.tam.X, if aoLongoZ then d.tam.X else d.tam.Z
		if d.tipo == "padaria" then
			-- mais raso: sobra passagem de verdade entre o balcão e o forno
			D = 2.4
			cf *= CF(0, 0, -0.3)
		end
		local alt = if d.tipo == "banca" then 3 else d.tam.Y
		m.PrimaryPart = P.colisor(m, V(L, alt, D), cf * CF(0, alt / 2, 0))
		MONTAR[d.tipo](m, cf, L, d.tam.Y, D, prod)
		tapume(m, cf * CF(0, 0, -D / 2 - 0.3), L, math.max(d.tam.Y, 5), prod.nivel)
	end
end

-- ESTOQUE, FORNO E CAIXAS ---------------------------------------------------------------------------------------------

local function paletes(mapa: Model)
	local pasta = P.pasta(mapa, "Paletes")
	local op: Modelos.Op = { mat = Mat.WoodPlanks, sombra = true }
	for id, pos in Layout.paletes do
		local prod = Produtos.porId[id]
		local m = P.interativo(pasta, id, "Palete", { Produto = id, Estoque = 0, Bloqueada = false })
		local cf = P.olhando(pos, V(-math.sign(pos.X), 0, 0))
		m.PrimaryPart = P.colisor(m, V(4.4, 0.5, 4.9), cf * CF(0, 0.25, 0))
		for i = -1, 1 do
			bloco(m, "Ripa", V(1.2, 0.18, 4.9), cf * CF(i * 1.55, 0.41, 0), COR.madeira, op)
			bloco(m, "Pe", V(4.3, 0.32, 0.5), cf * CF(0, 0.16, i * 2.1), rgb(140, 92, 52), op)
		end
		-- placa do produto fincada na frente do estrado
		local g = P.placa(m, "PlacaPalete", 2.9, 0.95, cf * CF(0, 0.62, -2.62) * ANG(rad(-14), 0, 0), prod.cor, 60, 0.12)
		texto(g, Modelos.rotulo[id], 0.5, 0.5, 0.92, 0.86, COR.branco, { contorno = COR.noite, espessura = 5 })
		local v = P.pasta(m, "Vagas")
		for i = 0, 7 do
			P.vaga(v, `V{i + 1}`, cf * CF((i % 2 - 0.5) * 2.26, 1.55 + (i // 4) * 2.1, (0.5 - i // 2 % 2) * 2.44) * ANG(0, rad(90), 0))
		end
	end
end

local function forno(mapa: Model)
	local m = P.interativo(mapa, "Forno", "Forno", { Estado = "vazio", Bloqueada = false })
	local cf = P.olhando(Layout.forno.pos - V(0, 0, 0.35), V(0, 0, 1)) -- encostado na parede do fundo
	local tijolo: Modelos.Op = { mat = Mat.Brick, sombra = true }
	local cor = rgb(196, 92, 62)
	m.PrimaryPart = P.colisor(m, V(7, 7, 2.3), cf * CF(0, 3.5, 0))
	bloco(m, "Corpo", V(7, 3.6, 2.3), cf * CF(0, 1.8, 0), cor, tijolo)
	cil(m, "Abobada", 7, 2.3, cf * CF(0, 3.5, 0) * ANG(rad(90), 0, 0), cor, tijolo)
	cil(m, "Boca", 4.4, 2.4, cf * CF(0, 3.4, 0) * ANG(rad(90), 0, 0), rgb(120, 116, 124))
	cil(m, "Brasa", 3.5, 2.46, cf * CF(0, 3.4, 0) * ANG(rad(90), 0, 0), rgb(255, 110, 30), { mat = Mat.Neon })
	local porta = cil(m, "Porta", 3.7, 0.16, cf * CF(0, 3.4, -1.3) * ANG(rad(90), 0, 0), rgb(62, 62, 74), { mat = Mat.Metal })
	porta.CastShadow = true
	bloco(m, "PuxadorForno", V(1.6, 0.24, 0.2), cf * CF(0, 3.9, -1.45), COR.amarelo)
	bloco(m, "Soleira", V(5, 0.4, 2.5), cf * CF(0, 1.1, -0.02), COR.noite)
	cil(m, "Chamine", 1.6, 9.6, cf * CF(0, 11.4, 0.3), COR.metal, { mat = Mat.Metal, sombra = true })
	cil(m, "Colar", 2.1, 0.5, cf * CF(0, 7.1, 0.3), COR.noite)
	local g = P.placa(m, "Termometro", 3.2, 0.7, cf * CF(0, 0.55, -1.2), COR.creme, 70, 0.1)
	texto(g, "TEMPERATURA: VULCÃO", 0.5, 0.5, 0.94, 0.8, COR.vermelho)
	local fumaca = bloco(m, "Fumaca", V(1, 0.4, 1), cf * CF(0, 6.2, -1.2), COR.preto, { transp = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Emissor"
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(rgb(60, 56, 62))
	e.Size = NumberSequence.new(1.2, 4)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Lifetime = NumberRange.new(1.5, 2.5)
	e.Rate = 14
	e.Speed = NumberRange.new(3, 5)
	e.SpreadAngle = Vector2.new(18, 18)
	e.Acceleration = V(0, 3, 0)
	e.Parent = fumaca
end

-- cf: +X = lado do cliente, -X = lado do operador, +Z = saída
local function caixa(pasta: Folder, c: any)
	local m = P.interativo(pasta, "Caixa" .. c.id, "Registradora", { Id = c.id, Operador = 0, Automatico = c.auto, Travado = false })
	local cf = CF(c.balcao)
	local t = Layout.balcaoTam
	local cor = if c.auto then rgb(46, 110, 200) else COR.vermelho
	m.PrimaryPart = P.colisor(m, t, cf * CF(0, t.Y / 2, 0))
	bloco(m, "Corpo", V(2.8, 2.8, 10.7), cf * CF(0, 1.5, 0), cor, SOMBRA)
	bloco(m, "Rodape", V(2.9, 0.5, 10.8), cf * CF(0, 0.25, 0), COR.noite)
	bloco(m, "Faixa", V(2.86, 0.5, 10.76), cf * CF(0, 2.2, 0), COR.amarelo)
	bloco(m, "Tampo", V(3, 0.3, 10.9), cf * CF(0, 3.05, 0), COR.creme, SOMBRA)
	bloco(m, "Esteira", V(2, 0.12, 5.6), cf * CF(0.2, 3.26, -2.4), rgb(48, 48, 58), { mat = Mat.Rubber })
	for i = 0, 6 do
		bloco(m, "Friso", V(2, 0.14, 0.1), cf * CF(0.2, 3.26, -4.9 + i * 0.84), rgb(82, 82, 96))
	end
	bloco(m, "Leitor", V(1.4, 0.1, 1.2), cf * CF(0.3, 3.25, 1.4), rgb(40, 60, 76), { refl = 0.2 })
	bloco(m, "Laser", V(1, 0.12, 0.08), cf * CF(0.3, 3.25, 1.4), rgb(255, 50, 50), { mat = Mat.Neon })
	-- sacolas na ponta
	for i = 0, 1 do
		bloco(m, "Sacola", V(1.1, 1.3, 0.8), cf * CF(0.5, 3.85, 3.5 + i * 1.1) * ANG(0, rad(6 - i * 14), 0), if i == 0 then COR.branco else COR.amarelo)
	end
	-- mastro com a tela virada para os corredores e a luz de aberto
	cil(m, "Mastro", 0.36, 6.4, cf * CF(-0.9, 6.2, -5), COR.metal, { mat = Mat.Metal })
	bloco(m, "MolduraTela", V(4, 2.7, 0.5), cf * CF(-0.9, 8.6, -5), COR.noite, SOMBRA)
	local g = P.placa(m, "Tela", 3.5, 1.2, cf * CF(-0.9, 8.1, -5.24), rgb(18, 26, 38), 60, 0.12)
	texto(g, "FECHADO", 0.5, 0.5, 0.92, 0.8, rgb(120, 255, 150), { fonte = Fonte.FredokaOne }).Name = "Texto"
	local g2 = P.placa(m, "Numero", 3.5, 0.95, cf * CF(-0.9, 9.35, -5.24), COR.amarelo, 60, 0.12)
	texto(g2, if c.auto then "AUTOATENDIMENTO" else `CAIXA {c.id}`, 0.5, 0.52, 0.94, 0.84, COR.noite)
	cil(m, "BaseLuz", 0.8, 0.3, cf * CF(-0.9, 10.1, -5), COR.metal)
	P.lampada(m, "Luz", 0.9, cf * CF(-0.9, 10.6, -5), rgb(90, 230, 110))
	if c.auto then
		-- a máquina ranzinza, de cara para o cliente
		local r = cf * CF(-1.7, 0, 1.6) * ANG(0, rad(-90), 0)
		bloco(m, "Robo", V(3.4, 5.6, 1.5), r * CF(0, 3.6, 0), rgb(214, 226, 240), SOMBRA)
		cil(m, "Testa", 3.4, 1.5, r * CF(0, 6.3, 0) * ANG(rad(90), 0, 0), rgb(214, 226, 240), SOMBRA)
		cil(m, "Antena", 0.14, 1.2, r * CF(0.8, 8.4, 0) * ANG(0, 0, rad(-14)), COR.metal)
		P.lampada(m, "PontaAntena", 0.44, r * CF(0.95, 9, 0), COR.vermelho)
		bloco(m, "CaraFundo", V(2.8, 2, 0.1), r * CF(0, 5.9, -0.78), rgb(24, 34, 56))
		for _, s in { -1, 1 } do
			bloco(m, "OlhoRobo", V(0.66, 0.66, 0.12), r * CF(s * 0.66, 6, -0.82), rgb(130, 240, 255), { mat = Mat.Neon })
			bloco(m, "CenhoRobo", V(1, 0.3, 0.14), r * CF(s * 0.62, 6.44, -0.86) * ANG(0, 0, rad(s * 20)), rgb(24, 34, 56))
		end
		bloco(m, "BocaRobo", V(1.3, 0.16, 0.12), r * CF(0, 5.24, -0.82) * ANG(0, 0, rad(-4)), rgb(255, 120, 90), { mat = Mat.Neon })
		bloco(m, "Fenda", V(1.5, 0.2, 0.1), r * CF(0, 4.2, -0.78), COR.noite)
		bloco(m, "Cupom", V(0.8, 0.9, 0.06), r * CF(0.1, 3.86, -0.86) * ANG(rad(-12), 0, 0), COR.branco)
	else
		-- registradora gorducha com teclas
		bloco(m, "Registradora", V(1.5, 1.3, 1.9), cf * CF(-0.6, 3.85, 1.7), COR.noite, SOMBRA)
		cunha(m, "Teclado", V(1.9, 0.9, 1), cf * CF(-1.2, 3.65, 1.7) * ANG(0, rad(90), 0), rgb(70, 76, 120))
		for i = 0, 5 do
			bloco(m, "Tecla", V(0.24, 0.16, 0.4), cf * CF(-1.05 - (i // 3) * 0.34, 3.78 - (i // 3) * 0.3, 1.1 + (i % 3) * 0.6) * ANG(0, 0, rad(42)), if i == 4 then COR.vermelho else COR.creme)
		end
		bloco(m, "Visor", V(0.2, 0.6, 1.5), cf * CF(-0.3, 4.8, 1.7), rgb(120, 255, 150), { mat = Mat.Neon })
		bloco(m, "Capacho", V(2.6, 0.06, 3.4), CF(c.operador + V(0.2, 0.05, 0)), COR.noite, { mat = Mat.Fabric })
	end
	-- lugares da fila pintados no chão
	for i, z in Layout.filaZ do
		cil(m, "Pegada", if i == 1 then 2.2 else 1.6, 0.06, CF(c.faixaX, 0.05, z), if i == 1 then COR.verde else rgb(255, 196, 70))
	end
end

-- Expositor de guloseimas e revistas entre as filas
local function impulso(pai: Instance, x: number, capas: { { any } })
	local cf = CF(x, 0, 28) * ANG(0, rad(90), 0) -- -Z local = -X do mapa (de frente para a fila)
	P.colisor(pai, V(8, 4, 0.9), cf * CF(0, 2, 0))
	bloco(pai, "Movel", V(8, 3.8, 0.7), cf * CF(0, 1.9, 0.1), COR.amarelo, SOMBRA)
	bloco(pai, "Rodape", V(8.1, 0.4, 0.9), cf * CF(0, 0.2, 0), COR.noite)
	for i, c in capas do
		local g = P.placa(pai, "Revista", 1.7, 2.1, cf * CF(5 - i * 2, 2.6, -0.4) * ANG(rad(8), 0, 0), c[1], 46, 0.08)
		texto(g, c[2], 0.5, 0.24, 0.9, 0.34, COR.branco, { contorno = COR.noite, espessura = 2 })
		texto(g, c[3], 0.5, 0.72, 0.88, 0.44, c[4] or COR.noite, { fonte = Fonte.FredokaOne })
	end
	for i = 0, 9 do
		local cor = ({ COR.rosa, COR.verde, COR.laranja, rgb(70, 190, 230), COR.vermelho })[i % 5 + 1]
		bola(pai, "Bala", 0.5, cf * CF(-3.6 + i * 0.8, 4, 0.05), cor)
	end
end

-- BALCÕES E COISAS DE PAREDE --------------------------------------------------------------------------------------------

local function pedidos(mapa: Model)
	local d = Layout.pedidos
	local m = P.interativo(mapa, "Pedidos", "Pedidos", { Falta = "" })
	local cf = P.olhando(d.pos, V(-1, 0, 0))
	local L, D = d.tam.Z, d.tam.X
	m.PrimaryPart = P.colisor(m, V(L, d.tam.Y, D), cf * CF(0, d.tam.Y / 2, 0))
	bloco(m, "Corpo", V(L, 3.6, D - 0.2), cf * CF(0, 1.8, 0), COR.verde, SOMBRA)
	bloco(m, "Rodape", V(L + 0.05, 0.5, D), cf * CF(0, 0.25, 0), COR.noite)
	bloco(m, "Tampo", V(L + 0.3, 0.4, D), cf * CF(0, 3.8, 0), COR.creme, SOMBRA)
	for i = 0, 3 do
		bloco(m, "Ripa", V(0.3, 2.6, 0.1), cf * CF(-4.5 + i * 3, 1.9, -D / 2 + 0.06), COR.amarelo)
	end
	-- pacotes esperando dono
	for i, x in { 2.2, 3.7, 5 } do
		local alt = 1.4 + (i % 2) * 0.5
		bloco(m, "Pacote", V(1.1, alt, 0.9), cf * CF(x, 4 + alt / 2, 0.5) * ANG(0, rad(i * 9 - 16), 0), COR.papelao, { mat = Mat.Cardboard, sombra = true })
		bloco(m, "Grampo", V(0.5, 0.4, 0.06), cf * CF(x, 4.3 + alt / 2, 0.02) * ANG(0, rad(i * 9 - 16), 0), if i == 2 then COR.vermelho else COR.amarelo)
	end
	cil(m, "PratoSino", 0.9, 0.12, cf * CF(-0.4, 4.06, -0.7), COR.noite)
	bola(m, "Sino", V(0.74, 0.6, 0.74), cf * CF(-0.4, 4.24, -0.7), COR.amarelo, { mat = Mat.Metal, refl = 0.2 })
end

local function telefone(mapa: Model)
	local m = P.interativo(mapa, "Telefone", "Telefone", { Tocando = false })
	local cf = P.olhando(Layout.telefone, V(-1, 0, 0)) -- em cima do balcão de pedidos
	m.PrimaryPart = bloco(m, "Corpo", V(1.7, 0.5, 1.5), cf * CF(0, 0.25, 0), COR.vermelho, SOMBRA)
	cunha(m, "Costas", V(1.4, 0.7, 1.2), cf * CF(0, 0.8, 0.1), COR.vermelho, SOMBRA)
	cil(m, "Disco", 0.9, 0.14, cf * CF(0, 0.86, -0.1) * ANG(rad(-60), 0, 0) * ANG(rad(90), 0, 0) * ANG(rad(90), 0, 0), COR.creme)
	cil(m, "Miolo", 0.34, 0.22, cf * CF(0, 0.86, -0.1) * ANG(rad(-60), 0, 0) * ANG(rad(90), 0, 0) * ANG(rad(90), 0, 0), COR.vermelho)
	local fone = bloco(m, "Fone", V(2.1, 0.3, 0.4), cf * CF(0, 1.36, 0.3), COR.vermelho, SOMBRA)
	fone.Name = "Fone"
	for _, s in { -1, 1 } do
		bola(m, "Concha", 0.62, cf * CF(s * 0.96, 1.2, 0.3), COR.vermelho)
	end
end

local function disjuntor(mapa: Model)
	local m = P.interativo(mapa, "Disjuntor", "Disjuntor", { Desligado = false })
	local cf = P.olhando(Layout.disjuntor, V(-1, 0, 0))
	m.PrimaryPart = bloco(m, "Quadro", V(2.8, 3.6, 0.9), cf, rgb(120, 130, 146), { mat = Mat.Metal, sombra = true })
	bloco(m, "Fundo", V(2.2, 3, 0.1), cf * CF(0, 0, -0.46), COR.noite)
	bloco(m, "Trilho", V(0.3, 1.8, 0.1), cf * CF(0, 0.2, -0.52), COR.preto)
	-- alavanca para cima = ligado
	bloco(m, "Alavanca", V(0.5, 1.2, 0.5), cf * CF(0, 0.7, -0.8), COR.vermelho, SOMBRA)
	P.lampada(m, "LedEnergia", 0.36, cf * CF(0.75, 1.1, -0.52), rgb(90, 230, 110))
	local g = P.placa(m, "Aviso", 2, 0.62, cf * CF(0, -1.1, -0.54), COR.amarelo, 60, 0.06)
	texto(g, "NÃO MEXA. EXCETO NO ESCURO.", 0.5, 0.5, 0.94, 0.9, COR.noite)
end

local function armario(mapa: Model)
	local m = P.interativo(mapa, "Armario", "Armario")
	local cf = P.olhando(Layout.armarios, V(1, 0, 0))
	m.PrimaryPart = P.colisor(m, V(8, 7, 3), cf * CF(0, 3.5, 0))
	bloco(m, "Movel", V(8, 6.6, 2.7), cf * CF(0, 3.5, 0.15), COR.noite, SOMBRA)
	local cores = { COR.vermelho, COR.amarelo, COR.verde, rgb(70, 150, 230) }
	for i = 0, 3 do
		local x = -3 + i * 2
		local aberto = i == 2
		if aberto then
			-- armário aberto com o avental da firma
			bloco(m, "Vao", V(1.7, 5.8, 0.1), cf * CF(x, 3.6, -1.22), rgb(20, 22, 44))
			bloco(m, "PortaAberta", V(0.12, 5.8, 1.7), cf * CF(x - 0.92, 3.6, -2.05), cores[i + 1], SOMBRA)
			bloco(m, "Avental", V(1.1, 2.2, 0.16), cf * CF(x, 3.4, -1.36), COR.vermelho)
			bloco(m, "Peitilho", V(0.7, 0.9, 0.16), cf * CF(x, 4.8, -1.36), COR.vermelho)
			bloco(m, "Bolso", V(0.6, 0.5, 0.06), cf * CF(x, 3.1, -1.46), COR.amarelo)
		else
			bloco(m, "PortaArmario", V(1.8, 5.8, 0.2), cf * CF(x, 3.6, -1.25), cores[i + 1])
			for k = 0, 2 do
				bloco(m, "Veneziana", V(1.1, 0.14, 0.06), cf * CF(x, 5.6 - k * 0.34, -1.37), COR.noite)
			end
			bola(m, "Macaneta", 0.26, cf * CF(x - 0.6, 3.6, -1.4), COR.creme)
		end
	end
	for i, id in { "h_padeiro", "h_coroa", "h_bone" } do
		P.enfeite(m, Modelos.chapeu(id) :: Model, cf * CF(5.2 - i * 2.6, if id == "h_padeiro" then 7.1 else 7.3, -0.2) * ANG(0, rad(i * 20 - 40), 0))
	end
	local g = P.placa(m, "Letreiro", 7.6, 1.7, cf * CF(0, 9.6, 1) * ANG(0, 0, rad(2)), COR.amarelo, 52, 0.3)
	texto(g, "UNIFORMES", 0.5, 0.36, 0.92, 0.6, COR.vermelho, { contorno = COR.creme, espessura = 3 })
	texto(g, "Vista-se por sua conta e risco", 0.5, 0.82, 0.92, 0.28, COR.noite, { fonte = Fonte.FredokaOne })
end

local function esfregoes(mapa: Model)
	local m = P.interativo(mapa, "Esfregoes", "Esfregoes")
	local cf = P.olhando(Layout.esfregoes, V(1, 0, 0))
	m.PrimaryPart = P.colisor(m, V(6, 5, 2.4), cf * CF(0, 2.5, -0.2))
	bloco(m, "Painel", V(6, 5.6, 0.3), cf * CF(0, 4, 1.3), rgb(70, 170, 220), SOMBRA)
	bloco(m, "Travessa", V(5.6, 0.4, 0.5), cf * CF(0, 6, 1), COR.creme)
	for i, cor in { rgb(150, 110, 70), rgb(60, 180, 230), rgb(255, 90, 40) } do
		P.enfeite(m, Modelos.esfregao(cor), cf * CF(4 - i * 2, 5, 0.75) * ANG(rad(-3), 0, rad(i * 3 - 6)))
	end
	-- balde com rodinhas e placa de piso molhado
	cil(m, "Balde", 1.9, 1.7, cf * CF(1.6, 1, -0.4), COR.amarelo, SOMBRA)
	cil(m, "Agua", 1.6, 0.1, cf * CF(1.6, 1.86, -0.4), rgb(130, 205, 240), { refl = 0.2 })
	bloco(m, "Espremedor", V(1.4, 0.8, 0.5), cf * CF(1.6, 2.1, 0.3), COR.vermelho)
	for _, s in { -1, 1 } do
		local g = P.placa(m, "Cavalete", 1.7, 2.6, cf * CF(-1.6, 1.3, -0.4 + s * 0.42) * ANG(rad(s * 15), if s > 0 then rad(180) else 0, 0), COR.amarelo, 40, 0.1)
		texto(g, "PISO MOLHADO", 0.5, 0.36, 0.86, 0.46, COR.noite)
		texto(g, "(sempre)", 0.5, 0.76, 0.8, 0.2, COR.vermelho, { fonte = Fonte.FredokaOne })
	end
end

local function galinheiro(mapa: Model)
	local m = P.interativo(mapa, "Galinheiro", "Galinheiro")
	local cf = P.olhando(Layout.galinheiro, V(-0.35, 0, -1))
	cf = P.olhando(Layout.galinheiro, V(0, 0, -1))
	local op: Modelos.Op = { mat = Mat.WoodPlanks, sombra = true }
	local vermelho = rgb(190, 62, 50)
	m.PrimaryPart = P.colisor(m, V(5.2, 4.6, 4.4), cf * CF(0, 2.3, 0.4))
	bloco(m, "Casa", V(5, 3.2, 3.6), cf * CF(0, 2.4, 0.8), vermelho, op)
	for _, s in { -1, 1 } do
		bloco(m, "Telhado", V(3.5, 0.3, 4.8), cf * CF(s * 1.45, 4.75, 0.6) * ANG(0, 0, rad(-s * 32)), COR.noite, op)
		bloco(m, "Pe", V(0.5, 0.9, 0.5), cf * CF(s * 2.1, 0.45, -0.7), COR.madeira, op)
		bloco(m, "Pe", V(0.5, 0.9, 0.5), cf * CF(s * 2.1, 0.45, 2.3), COR.madeira, op)
		cunha(m, "Oitao", V(3.4, 1.5, 2.4), cf * CF(s * 1.2, 4.6, 0.8) * ANG(0, rad(-s * 90), 0), vermelho, op)
		cil(m, "Janela", 1.3, 0.1, cf * CF(s * 1.5, 2.8, -1.05) * ANG(rad(90), 0, 0), rgb(50, 26, 24))
	end
	cil(m, "Entrada", 1.5, 0.12, cf * CF(0, 2.3, -1.06) * ANG(rad(90), 0, 0), rgb(50, 26, 24))
	bloco(m, "Rampa", V(1.3, 0.14, 2.2), cf * CF(0, 0.75, -1.9) * ANG(rad(40), 0, 0), COR.madeira, op)
	bola(m, "Palha", V(5.8, 0.5, 5), cf * CF(0, 0.05, 0), rgb(236, 200, 96), { mat = Mat.Fabric })
	for i, x in { -1.9, 1.8 } do
		bola(m, "Ovo", V(0.44, 0.56, 0.44), cf * CF(x, 0.45, -1.9 - i * 0.2), COR.creme)
	end
	local g = P.placa(m, "Letreiro", 4.6, 1.3, cf * CF(0, 6, -1) * ANG(0, 0, rad(-3)), COR.creme, 60, 0.2)
	texto(g, "HOTEL DAS PENAS", 0.5, 0.36, 0.92, 0.56, COR.vermelho)
	texto(g, "check-out: 5h, aos berros", 0.5, 0.8, 0.92, 0.28, COR.noite, { fonte = Fonte.FredokaOne })
	cil(m, "Estaca", 0.3, 1.6, cf * CF(0, 5.4, -0.8), COR.madeira)
end

-- Latas empilhadas, ancoradas: o servidor solta quando alguém bate
local function piramides(mapa: Model, enfeites: Instance)
	local pasta = P.pasta(mapa, "Piramides")
	local marca = {
		{ cor = rgb(255, 210, 60), tampa = COR.verde, nome = "MILHO CAPRICHADO", frase = "NÃO ENCOSTE. NEM OLHE FORTE." },
		{ cor = COR.vermelho, tampa = COR.creme, nome = "MOLHO TOMATE UMA", frase = "Empilhado por quem já pediu demissão" },
	}
	for i, pos in Layout.piramides do
		local f = P.pasta(pasta, "P" .. i)
		local n = 0
		for nivel = 0, 3 do
			local k = 4 - nivel
			for a = 0, k - 1 do
				for b = 0, k - 1 do
					n += 1
					cil(f, "Lata" .. n, 1.24, 1.4, CF(pos + V((a - (k - 1) / 2) * 1.28, 0.75 + nivel * 1.4, (b - (k - 1) / 2) * 1.28)), if (a + b + nivel) % 2 == 0 then marca[i].cor else marca[i].tampa, { colide = true, sombra = true })
				end
			end
		end
		cil(enfeites, "PisoPiramide", 8, 0.05, CF(pos + V(0, 0.05, 0)), COR.noite)
		cil(enfeites, "PisoPiramide", 7.4, 0.07, CF(pos + V(0, 0.05, 0)), COR.creme)
		local cf = CF(pos + V(0, 0, 3.6))
		cil(enfeites, "Haste", 0.2, 2.6, cf * CF(0, 1.3, 0), COR.metal)
		local g = P.placa(enfeites, "Oferta", 3.2, 1.7, cf * CF(0, 3, 0) * ANG(0, rad(180), rad(-3)), marca[i].cor, 56, 0.16)
		texto(g, marca[i].nome, 0.5, 0.34, 0.92, 0.5, COR.branco, { contorno = COR.noite, espessura = 4 })
		texto(g, marca[i].frase, 0.5, 0.78, 0.92, 0.32, COR.noite, { fonte = Fonte.FredokaOne })
	end
end

return function(mapa: Model, enfeites: Instance)
	prateleiras(mapa)
	paletes(mapa)
	forno(mapa)
	local pasta = P.pasta(mapa, "Caixas")
	for _, c in Layout.caixas do
		caixa(pasta, c)
	end
	impulso(enfeites, -23, {
		{ COR.vermelho, "FOFOCA", "Quem mexeu no arroz?", COR.creme },
		{ rgb(120, 220, 240), "PALAVRAS CRUZADAS", "Já feitas pelo gerente" },
		{ COR.laranja, "DIETA JÁ", "Comece segunda" },
		{ rgb(150, 230, 140), "GALINHAS & CIA", "Especial de moda" },
	})
	impulso(enfeites, -10, {
		{ rgb(110, 90, 200), "NOVELA", "O gêmeo mau voltou", COR.amarelo },
		{ COR.verde, "PESCA", "O maior peixe que não vi", COR.creme },
		{ COR.amarelo, "ECONOMIA", "Leve 3, pague 4" },
		{ COR.rosa, "HORÓSCOPO", "Leão: cuidado com carrinhos" },
	})
	pedidos(mapa)
	telefone(mapa)
	disjuntor(mapa)
	armario(mapa)
	esfregoes(mapa)
	galinheiro(mapa)
	piramides(mapa, enfeites)
end
