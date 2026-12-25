--!nocheck
-- Mapa mínimo com as instâncias obrigatórias do contrato (docs/ARQUITETURA.md), para rodar o jogo no
-- simulador quando o place não traz Workspace.Mercado. Coordenadas de Shared/Layout.
local roblox = require("@lune/roblox")
local V3, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local function I(classe, nome, v, a, f)
	return { classe = classe, nome = nome, v = v or {}, a = a, f = f or {} }
end
local function peca(nome, pos, tam, extra)
	local v = { CFrame = CF.new(pos), Size = tam, Anchored = true }
	for k, x in extra or {} do
		v[k] = x
	end
	return I("Part", nome, v)
end
local FANTASMA = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }
local function alvo(nome, tipo, attrs, f)
	local a = { Tipo = tipo }
	for k, x in attrs or {} do
		a[k] = x
	end
	local m = I("Model", nome, {}, a, f)
	m.t = { Interativo = true }
	return m
end
local function chao(nome, r)
	return peca(nome, V3.new((r.x0 + r.x1) / 2, -0.5, (r.z0 + r.z1) / 2), V3.new(r.x1 - r.x0, 1, r.z1 - r.z0))
end
local function texto(nome)
	return I("SurfaceGui", "Gui", {}, nil, { I("TextLabel", nome) })
end
return function(L, Produtos)
	local up = function(p, h)
		return V3.new(p.X, p.Y + h, p.Z)
	end
	local prateleiras, paletes, caixas, luzes, spawns, latas = {}, {}, {}, {}, {}, {}
	for id, d in L.prateleiras do
		local vagas = {}
		for i = 1, 24 do
			local u = (i - 12.5) / 24
			table.insert(vagas, peca(string.format("V%02d", i), up(d.pos + d.ao * (u * (d.tam * d.ao).Magnitude), 1.5), V3.new(0.2, 0.2, 0.2), FANTASMA))
		end
		table.insert(prateleiras, alvo(id, "Prateleira", { Produto = id, Estoque = 0, Capacidade = 24, Bloqueada = false, Nivel = Produtos.porId[id].nivel }, {
			peca("Corpo", up(d.pos, d.tam.Y / 2), d.tam), I("Folder", "Vagas", {}, nil, vagas),
			I("Model", "Tapume", {}, nil, { peca("Tabua", up(d.pos + d.face, d.tam.Y / 2), V3.new(1, d.tam.Y, 1)) }),
		}))
	end
	for id, p in L.paletes do
		local vagas = {}
		for i = 1, 8 do
			table.insert(vagas, peca("V" .. i, up(p, 0.5 + i * 0.3), V3.new(0.2, 0.2, 0.2), FANTASMA))
		end
		table.insert(paletes, alvo(id, "Palete", { Produto = id, Estoque = 0, Bloqueada = false }, { peca("Base", up(p, 0.3), V3.new(4, 0.6, 4)), I("Folder", "Vagas", {}, nil, vagas) }))
	end
	for _, c in L.caixas do
		table.insert(caixas, alvo("Caixa" .. c.id, "Registradora", { Id = c.id, Operador = 0, Automatico = c.auto, Travado = false }, {
			peca("Balcao", up(c.balcao, L.balcaoTam.Y / 2), L.balcaoTam), I("Part", "Tela", { CFrame = CF.new(up(c.balcao, 4)), Size = V3.new(1, 1, 1), Anchored = true }, nil, { texto("Texto") }), peca("Luz", up(c.balcao, 6), V3.new(0.5, 0.5, 0.5)),
		}))
	end
	for i = 1, 6 do
		table.insert(luzes, I("Part", "Luminaria", { CFrame = CF.new(-30 + i * 9, 17, 0), Size = V3.new(4, 0.4, 2), Anchored = true, Material = Enum.Material.Neon }, nil, { I("PointLight", "Luz") }))
	end
	for _, p in L.spawnJogadores do
		table.insert(spawns, I("SpawnLocation", "Spawn", { CFrame = CF.new(up(p, 0.25)), Size = V3.new(3, 0.5, 3), Anchored = true, CanCollide = false }))
	end
	for i, p in L.piramides do
		local f = {}
		for k = 0, 9 do
			table.insert(f, peca("Lata", up(p, 0.5 + (k // 4)) + V3.new((k % 4) - 1.5, 0, 0), V3.new(0.9, 1, 0.9)))
		end
		table.insert(latas, I("Folder", "P" .. i, {}, nil, f))
	end
	local function porta(nome, p)
		return I("Model", nome, {}, nil, { peca("FolhaE", up(p, 4) - V3.new(2.5, 0, 0), V3.new(5, 8, 0.4), { CanCollide = false }), peca("FolhaD", up(p, 4) + V3.new(2.5, 0, 0), V3.new(5, 8, 0.4), { CanCollide = false }) })
	end
	local mapa = I("Model", "Mercado", {}, nil, {
		chao("Piso", L.interior), chao("PisoDeposito", L.deposito), chao("Estacionamento", L.estacionamento),
		I("Folder", "Prateleiras", {}, nil, prateleiras), I("Folder", "Paletes", {}, nil, paletes), I("Folder", "Caixas", {}, nil, caixas), I("Folder", "Luzes", {}, nil, luzes), I("Folder", "Piramides", {}, nil, latas), I("Folder", "Spawns", {}, nil, spawns),
		alvo("Forno", "Forno", { Estado = "vazio", Bloqueada = false }, {
			peca("Corpo", up(L.forno.pos, L.forno.tam.Y / 2), L.forno.tam), peca("Porta", up(L.forno.pos, 2), V3.new(3, 2, 0.2)),
			I("Part", "Fumaca", { CFrame = CF.new(up(L.forno.pos, 7)), Size = V3.new(1, 1, 1), Anchored = true }, nil, { I("ParticleEmitter", "Emissor", { Enabled = false }) }),
		}),
		alvo("Pedidos", "Pedidos", { Falta = "" }, { peca("Balcao", up(L.pedidos.pos, 2), L.pedidos.tam) }),
		alvo("Telefone", "Telefone", { Tocando = false }, { peca("Gancho", L.telefone, V3.new(1, 1, 1)) }),
		alvo("Disjuntor", "Disjuntor", { Desligado = false }, { peca("Caixa", L.disjuntor, V3.new(0.6, 2, 1.4)), peca("Alavanca", L.disjuntor - V3.new(0.5, 0, 0), V3.new(0.3, 0.8, 0.3)) }),
		alvo("Armario", "Armario", {}, { peca("Corpo", up(L.armarios, 3), V3.new(3, 6, 4)) }),
		alvo("Esfregoes", "Esfregoes", {}, { peca("Suporte", up(L.esfregoes, 2), V3.new(2, 4, 3)) }),
		alvo("Galinheiro", "Galinheiro", {}, { peca("Casa", up(L.galinheiro, 1.5), V3.new(5, 3, 4)) }),
		I("Part", "QuadroRecordes", { CFrame = CF.new(L.quadroRecordes), Size = V3.new(8, 5, 0.4), Anchored = true }, nil, { texto("Lista") }),
		I("Model", "Placa", {}, nil, { peca("Letreiro", V3.new(0, 20, 45), V3.new(20, 4, 1)) }),
		I("Folder", "Portas", {}, nil, { porta("Entrada", L.portas.entrada.pos), porta("Saida", L.portas.saida.pos) }), porta("PortaDoca", L.portas.doca.pos),
	})
	return mapa
end
