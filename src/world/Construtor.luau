-- Esqueleto inicial: todas as instâncias do contrato, visual provisório.
local Layout = require(script.Parent.Parent.shared.Layout)
local Produtos = require(script.Parent.Parent.shared.Produtos)
local Modelos = require(script.Parent.Parent.shared.Modelos)
local P = require(script.Parent.Pecas)
local V, CF = Vector3.new, CFrame.new
local COR = Modelos.cores
local bloco = Modelos.bloco

return function(): Model
	local mapa = Instance.new("Model")
	mapa.Name = "Mercado"
	local I, D, E = Layout.interior, Layout.deposito, Layout.estacionamento
	local casca = P.pasta(mapa, "Estrutura")
	local op = { colide = true }
	bloco(casca, "Piso", V(88, 1, 80), CF(0, -0.5, 4), COR.creme, op)
	bloco(casca, "PisoDeposito", V(60, 1, 30), CF(0, -0.5, -51), COR.metal, op)
	bloco(casca, "Asfalto", V(140, 1, 60), CF(0, -0.5, 74), COR.preto, op)
	bloco(casca, "Patio", V(40, 1, 34), CF(0, -0.5, -83), COR.preto, op)
	bloco(casca, "ParedeO", V(1, 18, 80), CF(I.x0, 9, 4), COR.creme, op)
	bloco(casca, "ParedeL", V(1, 18, 80), CF(I.x1, 9, 4), COR.creme, op)
	for _, s in { -1, 1 } do
		bloco(casca, "ParedeFundo", V(38, 18, 1), CF(s * 25, 9, I.z0), COR.creme, op)
		bloco(casca, "ParedeDep", V(1, 16, 30), CF(s * 30, 8, -51), COR.creme, op)
		bloco(casca, "ParedeDoca", V(23, 16, 1), CF(s * 18.5, 8, D.z0), COR.creme, op)
		P.colisor(casca, V(1, 40, 60), CF(s * E.x1, 20, 74))
		P.colisor(casca, V(26, 40, 1), CF(s * 57, 20, 44))
		P.colisor(casca, V(1, 40, 34), CF(s * 20, 20, -83))
	end
	P.colisor(casca, V(140, 40, 1), CF(0, 20, E.z1))
	P.colisor(casca, V(40, 40, 1), CF(0, 20, -100))
	bloco(casca, "Frente", V(26, 18, 1), CF(-31, 9, 44), COR.creme, op)
	bloco(casca, "Frente", V(29, 18, 1), CF(6.5, 9, 44), COR.creme, op)
	bloco(casca, "Frente", V(13, 18, 1), CF(37.5, 9, 44), COR.creme, op)

	local prateleiras = P.pasta(mapa, "Prateleiras")
	for id, d in Layout.prateleiras do
		local prod = Produtos.porId[id]
		local m = P.interativo(prateleiras, id, "Prateleira", { Produto = id, Estoque = 0, Capacidade = 24, Bloqueada = false, Nivel = prod.nivel })
		local cf = P.olhando(d.pos, d.face)
		local larg = if d.face.X ~= 0 then d.tam.Z else d.tam.X
		local fundo = if d.face.X ~= 0 then d.tam.X else d.tam.Z
		if id == "pao" then
			fundo = 2.4
			cf *= CF(0, 0, -0.3)
		end
		m.PrimaryPart = P.colisor(m, V(larg, d.tam.Y, fundo), cf * CF(0, d.tam.Y / 2, 0))
		bloco(m, "Corpo", V(larg, d.tam.Y, 0.3), cf * CF(0, d.tam.Y / 2, 0.3), prod.cor2)
		local vagas = P.pasta(m, "Vagas")
		for i = 0, 23 do
			P.vaga(vagas, string.format("V%02d", i + 1), cf * CF((i % 12 - 5.5) * larg / 12.5, 0.8 + (i // 12) * 2.2, -0.4))
		end
		local _, g = P.placa(m, "Etiqueta", 6, 1.2, cf * CF(0, d.tam.Y - 0.7, -fundo / 2), COR.amarelo, 40)
		Modelos.texto(g, `{prod.nome} R$ {prod.preco}`, 0.5, 0.5, 0.95, 0.9, COR.noite)
		local tapume = P.modelo(m, "Tapume")
		local t = bloco(tapume, "Tabua", V(larg, d.tam.Y, 0.2), cf * CF(0, d.tam.Y / 2, -fundo / 2 - 0.2), COR.madeira, op)
		Modelos.texto(Modelos.gui(t, Enum.NormalId.Front, 20), "EM OBRAS", 0.5, 0.5, 0.8, 0.5, COR.noite)
	end

	local paletes = P.pasta(mapa, "Paletes")
	for id, pos in Layout.paletes do
		local m = P.interativo(paletes, id, "Palete", { Produto = id, Estoque = 0, Bloqueada = false })
		local cf = P.olhando(pos, V(if pos.X < 0 then 1 else -1, 0, 0))
		m.PrimaryPart = bloco(m, "Estrado", V(4.4, 0.5, 4.8), cf * CF(0, 0.25, 0), COR.madeira, op)
		local vagas = P.pasta(m, "Vagas")
		for i = 0, 7 do
			P.vaga(vagas, `V{i + 1}`, cf * CF((i % 2 - 0.5) * 2.24, 1.55 + (i // 4) * 2.1, (i // 2 % 2 - 0.5) * 2.44) * CFrame.Angles(0, math.rad(90), 0))
		end
	end

	local forno = P.interativo(mapa, "Forno", "Forno", { Estado = "vazio", Bloqueada = false })
	forno.PrimaryPart = bloco(forno, "Corpo", V(7, 7, 2.3), CF(-24, 3.5, -34.35), COR.vermelho, op)
	bloco(forno, "Porta", V(3, 2.4, 0.3), CF(-24, 3, -33.1), COR.preto)
	local fumaca = bloco(forno, "Fumaca", V(1, 1, 1), CF(-24, 9, -34.5), COR.preto, { transp = 1 })
	local pe = Instance.new("ParticleEmitter")
	pe.Enabled = false
	pe.Parent = fumaca

	local caixas = P.pasta(mapa, "Caixas")
	for _, c in Layout.caixas do
		local m = P.interativo(caixas, "Caixa" .. c.id, "Registradora", { Id = c.id, Operador = 0, Automatico = c.auto, Travado = false })
		m.PrimaryPart = bloco(m, "Balcao", Layout.balcaoTam, CF(c.balcao) * CF(0, 1.7, 0), COR.vermelho, op)
		local _, g = P.placa(m, "Tela", 2.6, 1.6, CF(c.balcao) * CF(0, 7, 0), COR.noite, 50)
		Modelos.texto(g, "LIVRE", 0.5, 0.5, 0.9, 0.7, COR.amarelo).Name = "Texto"
		Modelos.bola(m, "Luz", 0.8, CF(c.balcao) * CF(0, 8.4, 0), COR.verde, { mat = Enum.Material.Neon })
	end

	local function alvo(nome: string, tipo: string, tam: Vector3, pos: Vector3, attrs: any?, colide: boolean?)
		local m = P.interativo(mapa, nome, tipo, attrs)
		m.PrimaryPart = bloco(m, "Corpo", tam, CF(pos), COR.amarelo, { colide = colide })
		return m
	end
	alvo("Pedidos", "Pedidos", Layout.pedidos.tam, Layout.pedidos.pos + V(0, 2, 0), { Falta = "" }, true)
	alvo("Telefone", "Telefone", V(1.4, 1, 1.4), Layout.telefone + V(0, 0.5, 0), { Tocando = false })
	local dis = alvo("Disjuntor", "Disjuntor", V(0.8, 3, 2.4), Layout.disjuntor, { Desligado = false })
	bloco(dis, "Alavanca", V(0.3, 1, 0.3), CF(Layout.disjuntor - V(0.5, 0, 0)), COR.vermelho)
	alvo("Armario", "Armario", V(3, 7, 7), Layout.armarios + V(0, 3.5, 0), nil, true)
	alvo("Esfregoes", "Esfregoes", V(2, 5, 4), Layout.esfregoes + V(0, 2.5, 0), nil, true)
	alvo("Galinheiro", "Galinheiro", V(5, 4, 5), Layout.galinheiro + V(0, 2, 0), nil, true)

	local quadro = P.modelo(mapa, "QuadroRecordes")
	local q, gq = P.placa(quadro, "Quadro", 11, 7, P.olhando(Layout.quadroRecordes, V(0, 0, -1)), COR.noite, 30)
	quadro.PrimaryPart = q
	Modelos.texto(gq, "", 0.5, 0.58, 0.9, 0.7, COR.creme).Name = "Lista"
	local placa = P.modelo(mapa, "Placa")
	local pl, gp = P.placa(placa, "Letreiro", 40, 8, P.olhando(V(0, 22, 46), V(0, 0, 1)), COR.vermelho, 12)
	placa.PrimaryPart = pl
	Modelos.texto(gp, "MERCADO MALUCO", 0.5, 0.5, 0.95, 0.9, COR.amarelo)

	local luzes = P.pasta(mapa, "Luzes")
	for _, x in { -31, -10, 10, 30 } do
		for _, z in { -20, 2, 26 } do
			local l = bloco(luzes, "Luminaria", V(1, 0.3, 7), CF(x, 15, z), COR.creme, { mat = Enum.Material.Neon })
			local s = Instance.new("SurfaceLight")
			s.Face = Enum.NormalId.Bottom
			s.Range = 24
			s.Parent = l
		end
	end
	local portas = P.pasta(mapa, "Portas")
	for nome, d in { Entrada = Layout.portas.entrada, Saida = Layout.portas.saida } do
		local m = P.modelo(portas, nome)
		for lado, s in { FolhaE = -1, FolhaD = 1 } do
			local f = bloco(m, lado, V(5, 10, 0.2), CF(d.pos + V(s * 2.5, 5, 0.3)), COR.metal, { transp = 0.6 })
			m.PrimaryPart = m.PrimaryPart or f
		end
	end
	local doca = P.modelo(mapa, "PortaDoca")
	doca.PrimaryPart = bloco(doca, "Folha", V(14, 12, 0.4), CF(0, 6, -66), COR.metal)

	local piramides = P.pasta(mapa, "Piramides")
	for i, pos in Layout.piramides do
		local f = P.pasta(piramides, "P" .. i)
		local n = 0
		for nivel = 0, 3 do
			local lado = 4 - nivel
			for a = 0, lado - 1 do
				for b = 0, lado - 1 do
					n += 1
					Modelos.cil(f, "Lata" .. n, 1.2, 1.4, CF(pos + V((a - (lado - 1) / 2) * 1.24, 0.7 + nivel * 1.4, (b - (lado - 1) / 2) * 1.24)), if i == 1 then COR.verde else COR.vermelho, op)
				end
			end
		end
	end
	local spawns = P.pasta(mapa, "Spawns")
	for i, pos in Layout.spawnJogadores do
		local s = Instance.new("SpawnLocation")
		s.Name = "Spawn" .. i
		s.Size = V(3, 0.2, 3)
		s.CFrame = CF(pos + V(0, 0.1, 0))
		s.Transparency = 1
		s.CanCollide = false
		s.Neutral = true
		s.Duration = 0
		s.Parent = spawns
	end
	for _, d in mapa:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return mapa
end
