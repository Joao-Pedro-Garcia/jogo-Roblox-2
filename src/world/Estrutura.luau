-- O prédio e o lado de fora: piso, paredes, fachada com a Dona Oferta, vigas, sala do gerente, depósito e estacionamento.
-- Teto aberto de propósito: vigas sem colisão não atrapalham a câmera em terceira pessoa.
local Shared = script.Parent.Parent.shared
local Layout = require(Shared.Layout)
local Modelos = require(Shared.Modelos)
local P = require(script.Parent.Pecas)
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb, rad = Color3.fromRGB, math.rad
local Mat, Fonte = Enum.Material, Enum.Font
local COR = Modelos.cores
local bloco, cil, bola, cunha, texto = Modelos.bloco, Modelos.cil, Modelos.bola, Modelos.cunha, Modelos.texto
local SOLIDO: Modelos.Op = { colide = true, sombra = true }
local VIDRO: Modelos.Op = { colide = true, transp = 0.75, refl = 0.12 }
local FRENTE, TRAS = V(0, 0, 1), V(0, 0, -1)
local PAREDE, ASFALTO, CIMENTO = rgb(255, 238, 196), rgb(74, 78, 96), rgb(196, 190, 180)
local I, D, E = Layout.interior, Layout.deposito, Layout.estacionamento

local function piso(pai: Instance)
	bloco(pai, "Piso", V(88, 1, 80), CF(0, -0.5, 4), COR.creme, { colide = true })
	for x = 0, 10 do
		for z = 0, 9 do
			if (x + z) % 2 == 0 then
				bloco(pai, "Ladrilho", V(8, 0.1, 8), CF(-40 + x * 8, -0.02, -32 + z * 8), rgb(255, 224, 140))
			end
		end
	end
	bloco(pai, "Capacho", V(9, 0.12, 5), CF(26, 0.03, 40.5), COR.vermelho, { mat = Mat.Fabric })
	texto(Modelos.gui(bloco(pai, "CapachoTexto", V(8, 0.1, 4), CF(26, 0.06, 40.5), COR.vermelho, { mat = Mat.Fabric }), Enum.NormalId.Top, 30), "BEM-VINDO\n(não corra)", 0.5, 0.5, 0.9, 0.9, COR.amarelo)
	for _, c in Layout.caixas do -- pezinhos da fila
		for i, z in Layout.filaZ do
			if i > 1 then
				cil(pai, "Bolinha", 2, 0.06, CF(c.faixaX, 0.05, z), if i == 2 then COR.vermelho else COR.amarelo)
			end
		end
	end
end
-- Parede com rodapé, faixa vermelha e topo. `cf` = centro da base; X local = comprimento.
local function parede(pai: Instance, comp: number, alt: number, cf: CFrame, faixa: boolean?)
	bloco(pai, "Parede", V(comp, alt, 1), cf * CF(0, alt / 2, 0), PAREDE, SOLIDO)
	bloco(pai, "Rodape", V(comp, 0.8, 1.2), cf * CF(0, 0.4, 0), COR.noite)
	if faixa then
		bloco(pai, "Faixa", V(comp, 1.4, 1.1), cf * CF(0, alt - 3.4, 0), COR.vermelho)
		bloco(pai, "Faixa", V(comp, 0.4, 1.12), cf * CF(0, alt - 4.5, 0), COR.amarelo)
	end
end
local function paredes(pai: Instance)
	for _, s in { -1, 1 } do
		parede(pai, 80, 18, CF(s * 44, 0, 4) * ANG(0, rad(90), 0), true)
		parede(pai, 38, 18, CF(s * 25, 0, I.z0), true)
		parede(pai, 30, D.altura, CF(s * 30, 0, -51) * ANG(0, rad(90), 0))
		parede(pai, 23, D.altura, CF(s * 18.5, 0, D.z0))
	end
	bloco(pai, "Verga", V(12, 5, 1), CF(0, 15.5, I.z0), COR.vermelho, SOLIDO)
	bloco(pai, "Verga", V(14, 4, 1), CF(0, 14, D.z0), COR.noite, SOLIDO)
	local g = P.placa(pai, "SoFuncionarios", 11, 2.6, P.olhando(V(0, 15, I.z0 + 0.65), FRENTE), COR.noite, 34)
	texto(g, "SÓ FUNCIONÁRIOS (e galinhas)", 0.5, 0.52, 0.94, 0.62, COR.amarelo)
	for i = -4, 4 do -- cortina de tiras do depósito
		bloco(pai, "Tira", V(1.2, 9, 0.08), CF(i * 1.3, 8.4, I.z0 + (i % 2) * 0.12), rgb(190, 230, 240), { transp = 0.6 })
	end
	-- frente: vitrine entre as portas
	for _, v in { { -31, 26 }, { 6.5, 29 } } do
		local x, L = v[1], v[2]
		bloco(pai, "Peitoril", V(L, 3, 1), CF(x, 1.5, I.z1), COR.vermelho, SOLIDO)
		bloco(pai, "Vitrine", V(L, 8, 0.3), CF(x, 7, I.z1), rgb(180, 226, 245), VIDRO)
		bloco(pai, "Frente", V(L, 7, 1), CF(x, 14.5, I.z1), PAREDE, SOLIDO)
		for i = 0, 3 do
			bloco(pai, "Montante", V(0.5, 8, 0.6), CF(x - L / 2 + 0.25 + i * (L - 0.5) / 3, 7, I.z1), COR.noite)
		end
	end
	parede(pai, 13, 18, CF(37.5, 0, I.z1))
	for _, p in { Layout.portas.entrada, Layout.portas.saida } do
		bloco(pai, "Verga", V(10, 7.4, 1), CF(p.pos.X, 14.3, I.z1), PAREDE, SOLIDO)
		for _, s in { -1, 1 } do
			bloco(pai, "Batente", V(0.6, 10.6, 1.3), CF(p.pos.X + s * 5, 5.3, I.z1), COR.noite)
		end
	end
	for nome, x in { ENTRADA = 26, ["SAÍDA"] = -13 } do
		for _, d in { FRENTE, TRAS } do
			local q = P.placa(pai, "Aviso", 7, 1.7, P.olhando(V(x, 11.8, I.z1 + d.Z * 0.75), d), if x > 0 then COR.verde else COR.noite, 34)
			texto(q, nome, 0.5, 0.54, 0.9, 0.8, COR.branco)
		end
	end
end
local function vigas(mapa: Instance, pai: Instance)
	for _, z in { -26, -10, 6, 22, 38 } do
		bloco(pai, "Viga", V(87, 0.7, 0.7), CF(0, 17.2, z), COR.vermelho)
		bloco(pai, "Viga", V(87, 0.35, 0.35), CF(0, 15.9, z), COR.vermelho)
		for i = 0, 10 do
			bloco(pai, "Trelica", V(0.25, 1.7, 0.25), CF(-40 + i * 8, 16.5, z) * ANG(0, 0, rad(if i % 2 == 0 then 38 else -38)), COR.vermelho)
		end
	end
	local luzes = P.pasta(mapa, "Luzes")
	for _, x in { -31, -10, 10, 31 } do
		for _, z in { -24, -2, 24 } do
			bloco(pai, "Fio", V(0.1, 2, 0.1), CF(x, 15.4, z), COR.noite)
			bloco(pai, "Pantalha", V(2, 0.5, 7.4), CF(x, 14.4, z), COR.noite)
			local l = bloco(luzes, "Luminaria", V(1.5, 0.2, 6.8), CF(x, 14.1, z), rgb(255, 248, 220), { mat = Mat.Neon })
			local s = Instance.new("SurfaceLight")
			s.Face = Enum.NormalId.Bottom
			s.Range = 20
			s.Angle = 110
			s.Brightness = 0.55
			s.Color = rgb(255, 238, 205)
			s.Shadows = false
			s.Parent = l
		end
	end
	for _, x in { -14, 14 } do
		local l = bloco(luzes, "Luminaria", V(1.2, 0.3, 8), CF(x, 14, -52), rgb(255, 240, 200), { mat = Mat.Neon })
		local s = Instance.new("PointLight")
		s.Range, s.Brightness, s.Shadows = 26, 0.6, false
		s.Parent = l
	end
	-- placas de corredor
	for i, c in { { -31, "1", "FRIOS", "e indiretas" }, { -10, "2", "GRÃOS & LANCHES", "e tropeços" }, { 10, "3", "PAPEL & CAFÉ", "nesta ordem" }, { 31, "4", "LIMPEZA & FEIRA", "separados, por favor" } } do
		local x = c[1] :: number
		for _, s in { -1, 1 } do
			bloco(pai, "Corrente", V(0.12, 3, 0.12), CF(x + s * 3.4, 14, 9.5), COR.noite)
		end
		for _, d in { FRENTE, TRAS } do
			local g = P.placa(pai, "Corredor", 9, 2.8, P.olhando(V(x, 11.2, 9.5 + d.Z * 0.12), d), COR.amarelo, 34)
			Modelos.quadro(g, 0.11, 0.5, 0.2, 0.9, COR.vermelho)
			texto(g, c[2], 0.11, 0.54, 0.18, 0.8, COR.branco)
			texto(g, c[3], 0.6, 0.38, 0.74, 0.46, COR.noite)
			texto(g, c[4], 0.6, 0.76, 0.7, 0.3, COR.vermelho, { fonte = Fonte.FredokaOne })
		end
	end
end
-- Cartazes nas paredes internas
local function cartazes(pai: Instance)
	local function cartaz(pos: Vector3, dir: Vector3, larg: number, alt: number, fundo: Color3, titulo: string, sub: string, corT: Color3)
		local g = P.quadro(pai, "Cartaz", larg, alt, P.olhando(pos, dir), fundo, COR.noite, 26)
		texto(g, titulo, 0.5, 0.4, 0.9, 0.56, corT, { rot = -2 })
		texto(g, sub, 0.5, 0.8, 0.88, 0.24, COR.noite, { fonte = Fonte.FredokaOne })
	end
	local L, O = V(-1, 0, 0), V(1, 0, 0)
	cartaz(V(-43.3, 11, 20), O, 10, 4.4, COR.amarelo, "SORRIA!", "a câmera quebrou, mas sorria", COR.vermelho)
	cartaz(V(43.3, 11, -20), L, 10, 4.4, COR.creme, "FALE COM O GERENTE", "ele também não sabe", COR.vermelho)
	cartaz(V(43.3, 11.4, 9), L, 9, 4, COR.amarelo, "PROIBIDO MELANCIA", "acima de 2 metros", COR.verde)
	cartaz(V(-10, 12.6, I.z0 + 0.7), FRENTE, 9, 3.8, COR.creme, "PISO MOLHADO", "sempre. em algum lugar.", COR.vermelho)
	cartaz(V(9.5, 12.6, I.z0 + 0.7), FRENTE, 6.5, 3.8, COR.amarelo, "0 DIAS", "sem acidentes", COR.vermelho)
	cartaz(V(-29.3, 10.5, -58), O, 9, 4, COR.amarelo, "LEVANTE COM AS PERNAS", "ou arremesse", COR.vermelho)
	cartaz(V(29.3, 10.5, -44), L, 9, 4, COR.creme, "NÃO ALIMENTE", "as galinhas (nem os boatos)", COR.vermelho)
end
local function gerencia(pai: Instance)
	local G = Layout.gerencia
	bloco(pai, "Divisoria", V(9.5, 4, 0.6), CF(39.2, 2, G.z0), COR.verde, SOLIDO)
	bloco(pai, "DivisoriaVidro", V(9.5, 4.5, 0.2), CF(39.2, 6.2, G.z0), rgb(180, 226, 245), VIDRO)
	bloco(pai, "Cimalha", V(9.8, 0.6, 0.8), CF(39.1, 8.7, G.z0), COR.noite)
	local g = P.placa(pai, "Gerente", 7, 1.5, P.olhando(V(39, 9.8, G.z0 - 0.2), TRAS), COR.amarelo, 34)
	texto(g, "GERENTE (sumido)", 0.5, 0.54, 0.92, 0.76, COR.noite)
	bloco(pai, "Tapete", V(8, 0.1, 9), CF(39, 0.03, 38), COR.verde, { mat = Mat.Fabric })
	bloco(pai, "Mesa", V(5, 0.4, 2.6), CF(40.6, 2.9, 41.6), COR.madeira, { sombra = true })
	bloco(pai, "MesaPainel", V(4.6, 2.7, 2.2), CF(40.6, 1.35, 41.7), rgb(140, 90, 50), SOLIDO)
	bloco(pai, "Monitor", V(1.8, 1.3, 0.2), CF(41.2, 4, 41.8), COR.noite)
	bloco(pai, "Papelada", V(1, 0.7, 0.8), CF(39.2, 3.45, 41.6) * ANG(0, rad(14), 0), COR.creme)
	cil(pai, "Caneca", 0.5, 0.6, CF(40, 3.4, 40.8), COR.vermelho)
	bloco(pai, "Cofre", V(2.4, 3, 2.2), CF(35.9, 1.5, 42.3), COR.noite, SOLIDO)
	cil(pai, "Segredo", 1, 0.2, CF(35.9, 1.7, 41.15) * ANG(rad(90), 0, 0), COR.amarelo)
	cil(pai, "Vaso", 1.4, 1.4, CF(43, 0.7, 33.6), COR.vermelho)
	for i = 0, 4 do
		bola(pai, "Folha", V(0.5, 2.4, 0.9), CF(43, 2.2, 33.6) * ANG(rad(22), rad(i * 72), 0) * CF(0, 0.4, 0), COR.verde)
	end
	local q = P.quadro(pai, "FuncionarioDoMes", 3.6, 4, P.olhando(V(39.5, 7.4, I.z1 - 0.7), TRAS), COR.creme, COR.madeira, 34)
	texto(q, "🐔", 0.5, 0.38, 0.9, 0.62, COR.noite)
	texto(q, "FUNCIONÁRIA DO MÊS\n(37º mês seguido)", 0.5, 0.84, 0.94, 0.26, COR.vermelho)
end
local function deposito(mapa: Instance, pai: Instance)
	bloco(pai, "PisoDeposito", V(60, 1, 30), CF(0, -0.5, -51), CIMENTO, { colide = true, mat = Mat.Concrete })
	local z = Layout.zonaEntrega
	local X, Z = z.tam.X, z.tam.Z
	for i = 0, 7 do -- moldura zebrada da zona de entrega
		local cor = if i % 2 == 0 then COR.amarelo else COR.noite
		for _, s in { -1, 1 } do
			bloco(pai, "Zebra", V(X / 8, 0.08, 0.8), z.centro and CF(z.centro + V(-X / 2 + (i + 0.5) * X / 8, 0.04, s * Z / 2)), cor)
			if i < 4 then
				bloco(pai, "Zebra", V(0.8, 0.08, Z / 4), CF(z.centro + V(s * X / 2, 0.04, -Z / 2 + (i + 0.5) * Z / 4)), cor)
			end
		end
	end
	local t = bloco(pai, "ZonaTexto", V(9, 0.06, 4), CF(z.centro + V(0, 0.03, 0)) * ANG(0, rad(180), 0), CIMENTO, { mat = Mat.Concrete })
	texto(Modelos.gui(t, Enum.NormalId.Top, 26), "CUIDADO:\nCHOVE CAIXA", 0.5, 0.5, 0.95, 0.95, COR.noite)
	for _, x in { -12, 12 } do
		bloco(pai, "Viga", V(0.6, 0.7, 30), CF(x, 15.4, -51), COR.noite)
	end
	local doca = P.modelo(mapa, "PortaDoca")
	doca:SetAttribute("Aberta", false)
	doca.PrimaryPart = bloco(doca, "Folha", V(14, 12, 0.4), CF(0, 6, D.z0), rgb(190, 196, 206), { colide = true })
	for i = 0, 5 do
		bloco(doca, "Friso", V(14, 0.3, 0.6), CF(0, 1 + i * 2, D.z0), rgb(140, 148, 162))
	end
	for _, s in { -1, 1 } do
		bloco(pai, "Trilho", V(0.6, 12.4, 1.3), CF(s * 7.2, 6.2, D.z0), COR.amarelo)
	end
	-- pátio da doca, com a rampa do caminhão
	bloco(pai, "Patio", V(40, 1, 140), CF(0, -0.55, -136), ASFALTO, { colide = true, mat = Mat.Asphalt })
	for _, s in { -1, 1 } do
		P.colisor(pai, V(1, 40, 34), CF(s * 20, 20, -83))
		bloco(pai, "Cerca", V(0.5, 5, 130), CF(s * 20.6, 2.5, -132), rgb(120, 170, 110))
	end
	P.colisor(pai, V(40, 40, 1), CF(0, 20, -101))
end
-- Mascote: a galinha do jogo em tamanho outdoor, com avental e plaquinha de preço.
local function donaOferta(pai: Instance, pos: Vector3, k: number)
	local m = P.modelo(pai, "DonaOferta")
	local g = Modelos.galinha()
	local cf = CF(pos) * ANG(0, rad(180 + 14), 0)
	for _, d in g:GetDescendants() do
		if d:IsA("BasePart") then
			local copia = d:Clone()
			copia:ClearAllChildren()
			copia.Size = d.Size * k
			copia.CFrame = cf * (d.CFrame.Rotation + d.CFrame.Position * k)
			copia.CastShadow = true
			copia.Parent = m
		end
	end
	g:Destroy()
	bola(m, "Avental", V(1.02, 0.98, 0.5) * k, cf * CF(0, 0.88 * k, -0.7 * k), COR.vermelho)
	bola(m, "Bolso", V(0.5, 0.34, 0.2) * k, cf * CF(0, 0.72 * k, -0.94 * k), COR.amarelo)
	P.barra(m, "Haste", (cf * CF(0.72 * k, 0.9 * k, -0.5 * k)).Position, (cf * CF(1.05 * k, 1.9 * k, -0.6 * k)).Position, 0.09 * k, COR.madeira)
	P.estrela3d(m, cf * CF(1.1 * k, 2.2 * k, -0.6 * k) * ANG(0, 0, rad(-6)), 1.15 * k, COR.amarelo, "R$ 1\n(talvez)", COR.vermelho, 20)
end
local function fachada(mapa: Instance, pai: Instance)
	local z = I.z1 + 0.7
	bloco(pai, "Testada", V(90, 12, 1.6), CF(0, 24, I.z1), COR.vermelho, SOLIDO)
	bloco(pai, "Friso", V(91, 1, 2.2), CF(0, 30.2, I.z1), COR.amarelo, { sombra = true })
	bloco(pai, "Friso", V(91, 1, 2.2), CF(0, 18.2, I.z1), COR.amarelo, { sombra = true })
	local placa = P.modelo(mapa, "Placa")
	local g, q = P.placa(placa, "Letreiro", 56, 10, P.olhando(V(8, 24.3, z + 0.45), FRENTE), COR.vermelho, 14)
	placa.PrimaryPart = q
	texto(g, "MERCADO MALUCO", 0.5, 0.47, 0.98, 0.84, COR.amarelo, { contorno = COR.noite, espessura = 9, rot = -1.5 })
	texto(g, "DESDE ONTEM  •  ONDE A OFERTA CORRE ATRÁS DE VOCÊ", 0.52, 0.91, 0.86, 0.13, COR.branco, { fonte = Fonte.FredokaOne })
	for i = 0, 14 do -- lâmpadas de circo
		P.lampada(pai, "Lampada", 0.9, CF(-19 + i * 3.9, 30.2, z + 0.7), if i % 2 == 0 then COR.creme else COR.amarelo)
	end
	P.estrela3d(pai, P.olhando(V(40, 21.5, z + 1), FRENTE) * ANG(0, 0, rad(10)), 9.5, COR.verde, "ABERTO\nATÉ CAIR", COR.branco, 18)
	donaOferta(pai, V(-32, 30.7, I.z1 - 0.5), 6.4)
	P.toldo(pai, P.olhando(V(0, 17.6, z), FRENTE), 88, 6, 2.6, 22, COR.vermelho, COR.creme)
	local d = { { -31, "LEVE 3", "PAGUE 4" }, { 6.5, "TUDO PELA", "METADE DO DOBRO" } }
	for _, f in d do
		local gg = P.placa(pai, "Vidraca", 12, 3.4, P.olhando(V(f[1] :: number, 8.4, I.z1 + 0.35), FRENTE) * ANG(0, 0, rad(3)), COR.amarelo, 26, 0.1)
		texto(gg, f[2], 0.5, 0.32, 0.9, 0.42, COR.vermelho)
		texto(gg, f[3], 0.5, 0.72, 0.9, 0.42, COR.noite)
	end
end

-- LADO DE FORA -------------------------------------------------------------------------------------------------------
local function carro(pai: Instance, cf: CFrame, cor: Color3, rack: boolean?)
	local m = P.modelo(pai, "Carro")
	bloco(m, "Chassi", V(5.6, 1.7, 11), cf * CF(0, 1.75, 0), cor, SOLIDO)
	bola(m, "Capo", V(5.4, 1.9, 4), cf * CF(0, 2.3, -4), cor)
	bola(m, "Mala", V(5.4, 1.9, 3.6), cf * CF(0, 2.3, 4.2), cor)
	bloco(m, "Cabine", V(4.8, 1.9, 5.4), cf * CF(0, 3.5, 0.4), rgb(170, 220, 240), { refl = 0.15, sombra = true })
	bloco(m, "Teto", V(5, 0.4, 5.2), cf * CF(0, 4.6, 0.4), cor, { sombra = true })
	for _, s in { -1, 1 } do
		for _, t in { -3.5, 3.5 } do
			cil(m, "Roda", 2.2, 0.8, cf * CF(s * 2.7, 1.1, t) * ANG(0, 0, rad(90)), COR.preto)
			cil(m, "Calota", 1.1, 0.86, cf * CF(s * 2.7, 1.1, t) * ANG(0, 0, rad(90)), COR.metal)
		end
		bola(m, "Farol", V(1, 0.9, 0.5), cf * CF(s * 1.8, 2, -5.6), COR.creme)
		bloco(m, "Lanterna", V(0.9, 0.6, 0.2), cf * CF(s * 1.9, 2, 5.55), COR.vermelho)
	end
	bloco(m, "Parachoque", V(5.8, 0.6, 0.5), cf * CF(0, 1.1, -5.6), COR.metal)
	if rack then
		bloco(m, "Bagagem", V(3.4, 1.3, 3.6), cf * CF(0, 5.4, 0.4) * ANG(0, rad(8), 0), COR.papelao, { sombra = true })
		bloco(m, "Fita", V(3.5, 0.2, 0.5), cf * CF(0, 6.05, 0.4) * ANG(0, rad(8), 0), COR.vermelho)
	end
end
local function arvore(pai: Instance, pos: Vector3, k: number)
	cil(pai, "Tronco", 1.2 * k, 6 * k, CF(pos + V(0, 3 * k, 0)), rgb(134, 90, 56), { sombra = true })
	bola(pai, "Copa", 7 * k, CF(pos + V(0, 8 * k, 0)), rgb(88, 176, 84), { sombra = true })
	bola(pai, "Copa", 5 * k, CF(pos + V(2 * k, 10.5 * k, 0.8 * k)), rgb(116, 200, 96), { sombra = true })
	bola(pai, "Copa", 4.4 * k, CF(pos + V(-2.2 * k, 9.6 * k, -1 * k)), rgb(70, 154, 76))
end
local function poste(pai: Instance, pos: Vector3, lado: number)
	cil(pai, "Poste", 0.6, 15, CF(pos + V(0, 7.5, 0)), COR.noite, { colide = true })
	bloco(pai, "Braco", V(4, 0.4, 0.4), CF(pos + V(lado * 1.8, 14.8, 0)), COR.noite)
	P.lampada(pai, "Globo", 1.5, CF(pos + V(lado * 3.6, 14.2, 0)), rgb(255, 240, 190))
end
local function predio(pai: Instance, x: number, z: number, w: number, h: number, cor: Color3, giro: number)
	local cf = CF(x, 0, z) * ANG(0, rad(giro), 0) -- -Z olha para o mercado
	bloco(pai, "Predio", V(w, h, 14), cf * CF(0, h / 2, 0), cor)
	bloco(pai, "Platibanda", V(w + 1, 1.2, 15), cf * CF(0, h, 0), COR.creme)
	for a = 1, math.floor(h / 7) do
		bloco(pai, "Janelas", V(w - 4, 2.6, 0.3), cf * CF(0, a * 7 - 1, -7.1), rgb(120, 170, 200))
	end
end
local function onibus(pai: Instance, cf: CFrame)
	bloco(pai, "Onibus", V(7, 7.4, 26), cf * CF(0, 5, 0), COR.amarelo, SOLIDO)
	bloco(pai, "OnibusFaixa", V(7.1, 1.6, 26.1), cf * CF(0, 3, 0), rgb(70, 190, 200))
	bloco(pai, "OnibusVidro", V(7.12, 2.4, 23), cf * CF(0, 6.6, 0), rgb(90, 130, 160), { refl = 0.15 })
	for _, s in { -1, 1 } do
		for _, z in { -8.5, 8.5 } do
			cil(pai, "Roda", 2.8, 0.9, cf * CF(s * 3.3, 1.4, z) * ANG(0, 0, rad(90)), COR.preto)
		end
		local g = P.placa(pai, "OnibusNome", 18, 1.5, cf * CF(s * 3.62, 3, 0) * ANG(0, rad(-s * 90), 0), rgb(70, 190, 200), 24, 0.1)
		texto(g, "TREME-TREME TURISMO", 0.5, 0.54, 0.96, 0.9, COR.branco)
	end
end
local function rua(pai: Instance)
	bloco(pai, "Terreno", V(700, 1, 700), CF(0, -1.2, 0), rgb(130, 196, 104), { mat = Mat.Grass })
	bloco(pai, "Asfalto", V(140, 1, 50), CF(0, -0.55, 79), ASFALTO, { colide = true, mat = Mat.Asphalt })
	bloco(pai, "Calcada", V(140, 1, 10), CF(0, -0.45, 49), CIMENTO, { colide = true, mat = Mat.Concrete })
	bloco(pai, "MeioFio", V(140, 0.5, 0.6), CF(0, -0.18, 54), COR.amarelo)
	bloco(pai, "Avenida", V(400, 0.4, 22), CF(0, -0.75, 122), rgb(64, 66, 82), { mat = Mat.Asphalt })
	for i = -9, 9 do
		bloco(pai, "Faixa", V(9, 0.1, 0.7), CF(i * 20, -0.53, 122), COR.creme)
	end
	for i = 0, 6 do -- faixa de pedestres até a entrada
		bloco(pai, "Pedestre", V(11, 0.06, 2), CF(26, -0.02, 57 + i * 4.4), COR.creme)
	end
	for _, l in { { -57, 7 }, { 42, 2 } } do -- vagas
		for i = 0, l[2] do
			bloco(pai, "Vaga", V(0.4, 0.06, 13), CF(l[1] + i * 9.5, -0.02, 78), COR.amarelo)
		end
	end
	local cores = { rgb(70, 150, 220), COR.verde, COR.laranja, rgb(150, 90, 200), COR.rosa }
	for i, x in { -52.2, -42.7, -23.7, -14.2, 4.8 } do
		carro(pai, CF(x, 0, 78) * ANG(0, rad(if i % 2 == 0 then 180 else 0), 0) * ANG(0, rad((i % 3 - 1) * 4), 0), cores[i], i == 2)
	end
	carro(pai, CF(46.8, 0, 78), COR.vermelho)
	carro(pai, CF(57, 0, 79) * ANG(0, rad(28), 0), COR.creme, true) -- estacionou de qualquer jeito
	onibus(pai, CF(-34, 0, 98) * ANG(0, rad(90), 0))
	-- ponto de ônibus
	bloco(pai, "PontoTeto", V(12, 0.4, 4), CF(-58, 8, 95), COR.vermelho, { sombra = true })
	for _, s in { -1, 1 } do
		bloco(pai, "PontoPe", V(0.4, 8, 0.4), CF(-58 + s * 5.5, 4, 96.5), COR.noite)
	end
	bloco(pai, "Banco", V(9, 0.4, 1.6), CF(-58, 1.8, 96), COR.madeira, { colide = true })
	bloco(pai, "BancoPe", V(8, 1.6, 0.5), CF(-58, 0.8, 96), COR.noite)
	local g = P.placa(pai, "PontoPlaca", 8, 2, P.olhando(V(-58, 9.4, 93.2), TRAS), COR.amarelo, 30)
	texto(g, "PRÓXIMO: UM DIA", 0.5, 0.54, 0.92, 0.8, COR.noite)
	-- totem na esquina
	bloco(pai, "Totem", V(1.4, 20, 1.4), CF(63, 10, 99), COR.noite, SOLIDO)
	for _, d in { FRENTE, TRAS } do
		P.estrela3d(pai, P.olhando(V(63, 23, 99 + d.Z * 0.6), d), 11, COR.amarelo, "OFERTA\nMALUCA", COR.vermelho, 18)
	end
	for _, p in { V(-66, 0, 66), V(-66, 0, 86), V(66, 0, 70), V(66, 0, 88), V(-54, 0, 49), V(58, 0, 49) } do
		arvore(pai, p, 1)
	end
	for _, p in { V(-90, -0.7, 30), V(-84, -0.7, -10), V(90, -0.7, 24), V(86, -0.7, -24), V(-70, -0.7, -60), V(72, -0.7, -70), V(-100, -0.7, 100), V(104, -0.7, 92) } do
		arvore(pai, p, 1.5)
	end
	for i, x in { -47, -4, 37 } do
		poste(pai, V(x, 0, 88), if i == 2 then -1 else 1)
	end
	for _, x in { 14, 38 } do -- floreiras
		bloco(pai, "Floreira", V(5, 1.6, 2), CF(x, 0.8, 47), COR.vermelho, SOLIDO)
		for i = 0, 3 do
			bola(pai, "Flor", 1.5, CF(x - 1.8 + i * 1.2, 2, 47), if i % 2 == 0 then COR.amarelo else COR.rosa)
		end
	end
	local paleta = { rgb(240, 150, 120), rgb(140, 190, 220), rgb(250, 205, 120), rgb(170, 210, 150), rgb(210, 160, 210), rgb(240, 180, 170) }
	for i = 0, 7 do
		predio(pai, -133 + i * 38, 148 + (i % 2) * 5, 30, 26 + (i * 13) % 24, paleta[i % 6 + 1], 0)
	end
	for i, z in { 88, 44, 0, -44 } do
		predio(pai, -128, z, 34, 24 + i * 5, paleta[i + 1], -90)
		predio(pai, 128, z, 34, 40 - i * 4, paleta[i % 3 + 3], 90)
	end
	for _, s in { -1, 1 } do
		P.colisor(pai, V(1, 40, 60), CF(s * E.x1, 20, 74))
		P.colisor(pai, V(26, 40, 1), CF(s * 57.5, 20, 44.6))
	end
	P.colisor(pai, V(140, 40, 1), CF(0, 20, E.z1))
end
local function portas(mapa: Instance)
	local pasta = P.pasta(mapa, "Portas")
	for nome, d in { Entrada = Layout.portas.entrada, Saida = Layout.portas.saida } do
		local m = P.modelo(pasta, nome)
		for lado, s in { FolhaE = -1, FolhaD = 1 } do
			local f = bloco(m, lado, V(4.7, 10.4, 0.2), CF(d.pos + V(s * 2.35, 5.2, 0.7)), rgb(190, 232, 246), { transp = 0.6, refl = 0.1 })
			m.PrimaryPart = m.PrimaryPart or f
		end
	end
end
local function quadroRecordes(mapa: Instance)
	local m = P.modelo(mapa, "QuadroRecordes")
	local g, q = P.quadro(m, "Quadro", 11, 7, P.olhando(Layout.quadroRecordes + V(0, 4.6, -0.2), TRAS), COR.noite, COR.amarelo, 34)
	m.PrimaryPart = q
	texto(g, "LENDAS DO MERCADO", 0.5, 0.12, 0.92, 0.17, COR.amarelo)
	texto(g, "", 0.5, 0.6, 0.9, 0.72, COR.creme, { fonte = Fonte.FredokaOne }).Name = "Lista"
end
return function(mapa: Instance, enfeites: Instance)
	piso(enfeites)
	paredes(enfeites)
	vigas(mapa, enfeites)
	cartazes(enfeites)
	gerencia(enfeites)
	deposito(mapa, enfeites)
	fachada(mapa, enfeites)
	rua(enfeites)
	portas(mapa)
	quadroRecordes(mapa)
	local spawns = P.pasta(mapa, "Spawns")
	for i, pos in Layout.spawnJogadores do
		local s = Instance.new("SpawnLocation")
		s.Name = "Spawn" .. i
		s.Size = V(3, 0.2, 3)
		s.CFrame = CF(pos + V(0, 0.1, 0)) -- de frente (-Z) para a loja
		s.Transparency = 1
		s.CanCollide = false
		s.Neutral = true
		s.Duration = 0
		s.Parent = spawns
	end
end
