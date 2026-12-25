-- Prancheta de tarefas e metas (direita), seta-guia da tarefa principal e fila de avisos no alto.
-- API: montar(), dados(t), aviso(a), discreto(sim), quadro()
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent.Kit)
local M = {}
local cor, quadro, texto, novo = Kit.cor, Kit.quadro, Kit.texto, Kit.novo
local eu = Players.LocalPlayer
local LARG, LINHA = 316, 44
local raiz: Frame, folha: Frame, papel: Frame
local estado: Instance
local escala: UIScale
type Linha = { f: Frame, icone: TextLabel, rotulo: TextLabel, dist: TextLabel, urgente: boolean }
local linhas: { Linha } = {}
local metas: { { f: Frame, t: TextLabel, n: TextLabel, definir: (number, Color3?) -> () } } = {}
local caixaMetas: Frame
local tarefas: { any } = {}
local escondida = false

-- ===== Seta-guia =====
local seta: Frame, setaIcone: TextLabel, setaDist: TextLabel, ponta: Frame
local function montarSeta()
	local gui = novo("ScreenGui", { Name = "SetaGuia", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = eu:WaitForChild("PlayerGui") })
	seta = quadro({ Name = "Seta", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(58, 58), Visible = false, Parent = gui })
	ponta = quadro({ Name = "Ponta", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = seta })
	quadro({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(24, 24), Rotation = 45, BackgroundColor3 = cor.vermelho, Parent = ponta }, { Kit.contorno(3) })
	local bola = quadro({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = cor.amarelo, ZIndex = 2, Parent = seta }, { Kit.canto(16), Kit.contorno(4) })
	setaIcone = texto({ TextSize = 32, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = bola })
	setaDist = Kit.etiqueta({ Cor = cor.noite, TextSize = 14, Contorno = 0, MargemX = 6, MargemY = 2, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), ZIndex = 4, Parent = seta })
end
local function meuLugar(): Vector3?
	local r = eu.Character and eu.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return r and r.Position
end
function M.quadro()
	local t, eu3 = tarefas[1], meuLugar()
	local cam = workspace.CurrentCamera
	if escondida or not t or typeof(t.pos) ~= "Vector3" or not eu3 or not cam or eu:GetAttribute("Caixa") then
		seta.Visible = false
		return
	end
	local d = ((t.pos - eu3) * Vector3.new(1, 0, 1)).Magnitude
	if d < 7 then -- chegou: quem fala agora é a etiqueta de ação
		seta.Visible = false
		return
	end
	seta.Visible = true
	setaIcone.Text = t.icone or "❗"
	setaDist.Text = `{math.floor(d)} m`
	local v = cam:WorldToViewportPoint(t.pos)
	local tela = cam.ViewportSize
	-- o alto da tela é do relógio e da receita: a seta fica abaixo deles
	local mx, topo, base = math.min(90, tela.X * 0.12), tela.Y * 0.38, tela.Y * 0.76
	local dentro = v.Z > 0 and v.X > mx and v.X < tela.X - mx and v.Y > topo and v.Y < base
	if dentro then
		local pula = if Kit.reduzido then 0 else math.abs(math.sin(os.clock() * 4)) * 10
		seta.Position = UDim2.fromOffset(v.X, v.Y - 30 - pula)
		ponta.Rotation = 0
		return
	end
	-- fora da vista: encosta na borda, apontando para o lado certo
	local l = cam.CFrame:PointToObjectSpace(t.pos)
	local dir = Vector2.new(l.X, -l.Y)
	if l.Z > 0 then
		dir = Vector2.new(l.X, math.abs(l.Z)) -- atrás do jogador: aponta para baixo
	end
	dir = if dir.Magnitude > 0.01 then dir.Unit else Vector2.new(0, 1)
	local meio = Vector2.new(tela.X / 2, (topo + base) / 2)
	local k = math.min((meio.X - mx) / math.max(math.abs(dir.X), 0.001), (base - meio.Y) / math.max(math.abs(dir.Y), 0.001))
	seta.Position = UDim2.fromOffset(meio.X + dir.X * k, meio.Y + dir.Y * k)
	ponta.Rotation = math.deg(math.atan2(dir.Y, dir.X)) - 90
end

-- ===== Lista =====
local function montarLista()
	papel, folha = Kit.papel({ Name = "Prancheta", Size = UDim2.fromOffset(LARG, 100), AnchorPoint = Vector2.new(1, 0), Visible = false, Parent = raiz })
	escala = novo("UIScale", { Parent = papel })
	quadro({ Name = "Presilha", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(92, 20), BackgroundColor3 = cor.noite, ZIndex = 5, Parent = papel }, { Kit.canto(5) })
	texto({ Text = "FAÇA JÁ!", Estilo = "titulo", TextSize = 25, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(12, 13), Size = UDim2.new(1, -24, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	for i = 1, 4 do
		local f = quadro({ Name = "Tarefa" .. i, Position = UDim2.fromOffset(8, 44 + (i - 1) * LINHA), Size = UDim2.new(1, -16, 0, LINHA - 5), BackgroundColor3 = cor.branco, Visible = false, Parent = folha }, { Kit.canto(4) })
		linhas[i] = {
			f = f, urgente = false,
			icone = texto({ TextSize = 24, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0, 34, 1, 0), Parent = f }),
			rotulo = texto({ TextSize = 15, TextWrapped = true, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -92, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f }),
			dist = texto({ Estilo = "numero", TextSize = 15, TextColor3 = cor.anil, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.new(0, 42, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = f }),
		}
	end
	caixaMetas = quadro({ Name = "Metas", Size = UDim2.new(1, -16, 0, 106), Parent = folha })
	quadro({ Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = cor.palha, Parent = caixaMetas })
	texto({ Text = "METAS DA EQUIPE", Estilo = "numero", TextSize = 15, TextColor3 = cor.mata, Position = UDim2.fromOffset(4, 7), Size = UDim2.new(1, -8, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, Parent = caixaMetas })
	for i = 1, 3 do
		local f = quadro({ Position = UDim2.fromOffset(4, 26 + (i - 1) * 26), Size = UDim2.new(1, -8, 0, 24), Parent = caixaMetas })
		local t = texto({ TextSize = 13, Size = UDim2.new(1, -54, 0, 15), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
		local n = texto({ Estilo = "numero", TextSize = 13, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(52, 15), TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
		local _, definir = Kit.barra({ Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 8), Parent = f })
		metas[i] = { f = f, t = t, n = n, definir = definir }
	end
end
local function arrumar()
	local t = Kit.tela
	escala.Scale = if t.compacto then 0.56 else 1
	papel.Position = if t.compacto then UDim2.new(1, -8, 0, 62) else UDim2.new(1, -20, 0, t.topo + 22)
	local max = if t.compacto then 3 else 4
	local n = math.min(#tarefas, max)
	caixaMetas.Visible = not t.compacto
	caixaMetas.Position = UDim2.fromOffset(8, 48 + n * LINHA)
	papel.Size = UDim2.fromOffset(LARG, 50 + n * LINHA + (if t.compacto then 0 else 108))
	papel.Visible = not escondida and estado:GetAttribute("Fase") == "Turno"
end
local function distancias()
	local p = meuLugar()
	for i, l in linhas do
		local t = tarefas[i]
		l.dist.Text = if t and p and typeof(t.pos) == "Vector3" then `{math.floor((t.pos - p).Magnitude)} m` else ""
	end
end
function M.dados(d: any)
	tarefas = if type(d.tarefas) == "table" then d.tarefas else {}
	local max = if Kit.tela.compacto then 3 else 4
	for i, l in linhas do
		local t = if i <= max then tarefas[i] else nil
		l.f.Visible = t ~= nil
		if t then
			l.icone.Text = t.icone or "•"
			l.rotulo.Text = t.texto or ""
			l.urgente = t.urgente == true
			l.f.BackgroundColor3 = if l.urgente then cor.vermelho elseif i == 1 then cor.amarelo else cor.branco
			l.rotulo.TextColor3 = if l.urgente then cor.branco else cor.noite
			l.dist.TextColor3 = if l.urgente then cor.amarelo else cor.anil
		end
	end
	for i, x in metas do
		local m = d.metas and d.metas[i]
		x.f.Visible = m ~= nil
		if m then
			x.t.Text = (if m.feito then "✔ " else "") .. m.texto
			x.t.TextColor3 = if m.feito then cor.mata else cor.noite
			x.n.Text = `{m.atual}/{m.alvo}`
			x.definir(m.atual / math.max(m.alvo, 1), if m.feito then cor.verde else cor.ouro)
		end
	end
	arrumar()
	distancias()
end
function M.tique()
	distancias()
	local pisca = os.clock() % 0.8 < 0.4 and not Kit.reduzido
	for _, l in linhas do
		if l.urgente and l.f.Visible then
			l.f.BackgroundColor3 = if pisca then cor.vinho else cor.vermelho
		end
	end
end
function M.discreto(sim: boolean)
	escondida = sim
	arrumar()
end

-- ===== Avisos =====
local fila: { any } = {}
local mostrando = false
local TINTA = { bom = { cor.verde, cor.branco }, ruim = { cor.vinho, cor.branco }, caos = { cor.vermelho, cor.amarelo }, info = { cor.noite, cor.branco } }
local function proximo()
	local a = table.remove(fila, 1)
	if not a then
		mostrando = false
		return
	end
	mostrando = true
	local tinta = TINTA[a.cor or "info"] or TINTA.info
	local caos = a.cor == "caos"
	local compacto = Kit.tela.compacto
	local grupo = quadro({ Name = "Aviso", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compacto then 112 else 326), Size = UDim2.fromOffset(700, 100), Parent = raiz }, {
		novo("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }),
	})
	local e = novo("UIScale", { Scale = if Kit.reduzido then 1 else 0.4, Parent = grupo })
	Kit.etiqueta({ Text = a.texto or "", Cor = tinta[1], TextColor3 = tinta[2], Contorno = 4, Estilo = "titulo", TextSize = if caos then 38 else 30, Rotation = if caos then -2.5 else -1, MargemX = 20, LayoutOrder = 1, Parent = grupo })
	if a.sub and a.sub ~= "" then
		Kit.etiqueta({ Text = a.sub, Cor = cor.creme, TextColor3 = cor.noite, Contorno = 3, Estilo = "corpo", TextSize = 17, Rotation = 0.8, LayoutOrder = 2, Parent = grupo })
	end
	local alvo = if compacto then 0.62 else 1
	Kit.anima(e, 0.28, { Scale = alvo }, Enum.EasingStyle.Back)
	local dur = math.clamp(tonumber(a.dur) or 3, 1.2, 7)
	task.delay(if #fila > 1 then math.min(dur, 1.5) else dur, function()
		Kit.anima(e, 0.16, { Scale = 0.01 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.17)
		grupo:Destroy()
		proximo()
	end)
end
function M.aviso(a: any)
	if type(a) ~= "table" then
		return
	end
	if a.cor == "caos" then -- emergência fura a fila
		table.insert(fila, 1, a)
	else
		table.insert(fila, a)
	end
	while #fila > 4 do
		table.remove(fila)
	end
	if not mostrando then
		proximo()
	end
end
function M.montar()
	estado = RS:WaitForChild("Estado")
	raiz = Kit.palco("MercadoTarefas", 3)
	montarLista()
	montarSeta()
	Kit.aoMudar:Connect(arrumar)
	estado:GetAttributeChangedSignal("Fase"):Connect(arrumar)
	arrumar()
end
return M
