-- A MELANCIA GIGANTE: cai pelo teto, rola sozinha pelos corredores e atropela quem estiver na frente.
-- Empurre-a (a pé ou, melhor, de carrinho) para fora por qualquer porta ou para o depósito. Batida forte demais racha.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Modelos = require(RS.Shared.Modelos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA
local D = { id = "melancia", nome = "MELANCIA GIGANTE", icone = "🍉", peso = 9, tensao = 2, antes = 3, prazo = 60, resta = 55, cada = 0.1, texto = "Empurre a melancia para fora ou para o depósito!" }
local DIAM = 7.6 -- passa nas portas de 10 com folga
local RAIO = DIAM / 2
local CASCA = 7 -- pancadas fortes que ela aguenta
local PASSEIO, V_MAX = 12, 34
local QUEDA = Vector3.new(18, 13, 26)
local PLANO = Vector3.new(1, 0, 1)
-- Só corredores largos o bastante, sempre vizinhos no grafo.
local PERMITIDO = { hall = true, f3b = true, f4 = true, f4b = true, f3 = true, f2 = true, f1 = true, c1 = true, c2 = true, c3 = true, c4 = true, t1 = true, t2 = true, t3 = true, t4 = true, t0 = true }
local vizinhos: { [string]: { string } } = {}
for _, a in Layout.arestas do
	if PERMITIDO[a[1]] and PERMITIDO[a[2]] then
		for i = 1, 2 do
			vizinhos[a[i]] = vizinhos[a[i]] or {}
			table.insert(vizinhos[a[i]], a[3 - i])
		end
	end
end
function D.pode()
	return true
end
function D.pos(ev)
	return ev.corpo and ev.corpo.Position + Vector3.new(0, RAIO + 2, 0)
end
function D.avisar()
	S.Caos.efeito("som", QUEDA, { nome = "buzina" })
	S.Caos.aviso("Que sombra é essa no teto?", "Saia de perto da entrada. Sério.", "info", 3)
end
function D.comecar(ev)
	local m = Modelos.melancia(DIAM)
	local corpo = m.PrimaryPart :: BasePart
	corpo.CustomPhysicalProperties = PhysicalProperties.new(0.18, 0.7, 0.45, 1, 10)
	m:PivotTo(CFrame.new(QUEDA))
	m.Parent = workspace.Soltos
	corpo:SetNetworkOwner(nil)
	corpo.AssemblyLinearVelocity = Vector3.new(0, -20, 0)
	table.insert(ev.coisas, m)
	ev.m, ev.corpo, ev.antes, ev.no, ev.vindo = m, corpo, Vector3.zero, "f3b", "hall"
	ev.dano, ev.batidaEm, ev.empurradaAte, ev.sustoEm, ev.trocaEm, ev.nasceu = 0, 0, 0, 0, 0, os.clock()
	S.Caos.aviso("MELANCIA GIGANTE!", "Empurre para a rua ou para o depósito", "caos", 5, "alarme")
	return true
end
local function proximoNo(ev, pos: Vector3)
	local agora = os.clock()
	local perto = ((Layout.nos[ev.no] - pos) * PLANO).Magnitude < 3
	if perto or agora - ev.trocaEm > 5 then
		if not perto then -- empacou: recomeça do nó mais próximo
			local melhor, d = ev.no, math.huge
			for nome in vizinhos do
				local x = ((Layout.nos[nome] - pos) * PLANO).Magnitude
				if nome ~= ev.no and x < d then
					melhor, d = nome, x
				end
			end
			ev.vindo, ev.no = ev.no, melhor
		else
			local op = {}
			for _, v in vizinhos[ev.no] do
				if v ~= ev.vindo then
					table.insert(op, v)
				end
			end
			ev.vindo, ev.no = ev.no, op[S.Caos.rng:NextInteger(1, math.max(1, #op))] or ev.vindo
		end
		ev.trocaEm = agora
	end
end
local function bater(ev, pos: Vector3, dir: Vector3, forca: number)
	ev.dano += 1
	ev.batidaEm = os.clock() + 0.7
	S.Caos.efeito("melanciaBate", pos + dir * RAIO)
	-- a prateleira mais próxima do impacto perde dois produtos
	for id, l in Layout.prateleiras do
		local d = ((pos + dir * RAIO - l.pos):Abs() - l.tam / 2):Max(Vector3.zero) * PLANO
		if d.Magnitude < 2.5 then
			for _ = 1, 2 do
				if S.Estoque.tirar(id, 1) then
					S.Estoque.soltarItem(id, CFrame.new(l.abordagem + Vector3.new(0, 5, 0)), S.Caos.rng:NextUnitVector() * 9 + Vector3.new(0, 14, 0))
				end
			end
			break
		end
	end
end
function D.passo(ev)
	local corpo = ev.corpo
	if not ev.m.Parent or not corpo.Parent then
		return "falha"
	end
	local agora, pos = os.clock(), corpo.Position
	local v = corpo.AssemblyLinearVelocity * PLANO
	if pos.Z > Layout.interior.z1 + 3 or pos.Z < Layout.interior.z0 - 5 then
		ev.fora = true
		return "ok"
	elseif pos.Y < -5 or pos.Y > 40 or math.abs(pos.X) > 60 then
		return "falha"
	end
	if pos.Y > RAIO + 2 and agora - ev.nasceu < 3 then
		return nil -- ainda caindo
	elseif not ev.pousou then
		ev.pousou = true
		S.Caos.efeito("melanciaBate", pos - Vector3.new(0, RAIO, 0))
		S.Clientes.assustar(pos, 18)
	end
	-- Perdeu velocidade de repente: bateu em alguma coisa.
	if ev.antes.Magnitude > 13 and v.Magnitude < ev.antes.Magnitude * 0.55 and agora > ev.batidaEm then
		bater(ev, pos, ev.antes.Unit, ev.antes.Magnitude)
		if ev.dano >= CASCA then
			ev.rachou = true
			return "ok"
		end
	end
	-- Quem empurra e quem está na frente
	local empurrao = Vector3.zero
	for _, p in Players:GetPlayers() do
		local raiz = S.Interacao.raiz(p)
		if not raiz then
			continue
		end
		local ponta = S.Carrinhos.frente(p)
		local de = ponta or raiz.Position
		local d = (pos - de) * PLANO
		local dist = d.Magnitude
		if dist > RAIO + 3.2 or dist < 0.1 then
			continue
		end
		local vp = raiz.AssemblyLinearVelocity * PLANO
		if v.Magnitude > 9 and v:Dot(-d.Unit) > v.Magnitude * 0.45 and vp:Dot(d.Unit) < 12 then
			if S.Carrinhos.derrubar(p, v.Unit * 30 + Vector3.new(0, 30, 0)) then
				S.Caos.efeito("pancada", raiz.Position)
			end
		elseif vp:Dot(d.Unit) > 4 then
			empurrao += d.Unit * vp.Magnitude * (if ponta then 1.25 else 0.9)
			S.Caos.ajudou("melancia", p, 0.1)
			ev.empurradaAte = agora + 1.3
		end
	end
	if empurrao.Magnitude > 0.1 then
		v = v:Lerp(empurrao, 0.45)
	elseif agora > ev.empurradaAte then
		proximoNo(ev, pos)
		local alvo = (Layout.nos[ev.no] - pos) * PLANO
		if alvo.Magnitude > 0.1 then
			v = v:Lerp(alvo.Unit * PASSEIO, 0.12)
		end
	end
	if v.Magnitude > V_MAX then
		v = v.Unit * V_MAX
	end
	corpo.AssemblyLinearVelocity = Vector3.new(v.X, math.clamp(corpo.AssemblyLinearVelocity.Y, -60, 15), v.Z)
	corpo.AssemblyAngularVelocity = Vector3.yAxis:Cross(v) / RAIO -- rola de verdade
	ev.antes = v
	if v.Magnitude > 6 then
		S.Carrinhos.derrubarLatas(pos, RAIO + 0.5, v)
		if agora > ev.sustoEm then
			ev.sustoEm = agora + 0.5
			S.Clientes.escorregarPerto(pos + v.Unit * 2, RAIO + 0.8)
			S.Clientes.assustar(pos + v.Unit * 4, RAIO + 6)
		end
	end
	ev.prog = ev.dano / CASCA
	return nil
end
local function explodir(pos: Vector3, n: number)
	S.Caos.efeito("melanciaQuebra", pos)
	for i = 1, n do
		local a = i / n * math.pi * 2
		S.Limpeza.criarPoca(pos + Vector3.new(math.cos(a), 0, math.sin(a)) * 4, Color3.fromRGB(235, 70, 85), 2.2)
	end
end
function D.terminar(ev, como)
	if not ev.corpo or como == "cancelado" then
		return
	end
	local pos = ev.corpo.Position
	if como == "ok" then
		local quem = S.Caos.premiar(ev, R.melancia, "melancia", pos, "melancias")
		if ev.fora then
			S.Caos.efeito("confete", pos)
			S.Caos.aviso("TCHAU, MELANCIA!", if quem then `{quem} mostrou a saída a ela` else "Ela achou a saída sozinha", "bom", 4, "conquista")
		else
			explodir(pos, 5)
			S.Caos.aviso("SALADA DE FRUTAS!", if quem then `{quem} rachou a melancia` else "Ela mesma se rachou", "bom", 4)
		end
	else
		explodir(pos, 5)
		S.Economia.reputacao(-4)
		S.Caos.aviso("A melancia passou do ponto", "Agora ela está em toda parte. Tragam o rodo.", "ruim", 4)
	end
end
return D
