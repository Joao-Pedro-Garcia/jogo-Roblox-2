-- Antes e depois do expediente: voto do modo (intervalo), cartaz de abertura e o resultado com estrelas carimbadas.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Config = require(RS.Shared.Config)
local Rede = require(RS.Shared.Rede)
local Kit = require(script.Parent.Kit)
local Desenhos = require(script.Parent.Desenhos)
local M = {}
local cor, quadro, texto, novo = Kit.cor, Kit.quadro, Kit.texto, Kit.novo
local eu = Players.LocalPlayer
local estado: Instance
local raiz: Frame
local ORDEM = { "normal", "lotado", "relogio", "apocalipse" }
local DICAS = {
	"Segure o clique para arremessar a caixa. De longe vale mais!", "O carrinho leva 4 caixas de uma vez.", "Turbo com o carrinho cheio: rápido e uma péssima ideia.",
	"Prateleira tremendo? Segure antes que caia.", "A melancia cansa se alguém empurrar. De preferência, para a rua.", "Combo: emende um serviço no outro para ganhar até o dobro.",
	"Quem está com esfregão na mão não escorrega.", "O autoatendimento só respeita quem bate nele.", "Leve a massa crua ao forno e não esqueça dela lá.",
}

-- ===== Voto =====
local voto: Frame, escalaVoto: UIScale, dica: TextLabel
local cartoes: { [string]: { b: Kit.Botao, votos: TextLabel, trava: TextLabel, selo: Frame } } = {}
local meuVoto: string? = nil
local function montarVoto()
	voto = quadro({ Name = "Voto", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(920, 292), Visible = false, Parent = raiz })
	escalaVoto = novo("UIScale", { Parent = voto })
	Kit.etiqueta({ Text = "QUAL VAI SER O TURNO?", Cor = cor.vermelho, TextColor3 = cor.amarelo, Contorno = 4, Estilo = "titulo", TextSize = 28, Rotation = -1.5, MargemX = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), ZIndex = 4, Parent = voto })
	for i, id in ORDEM do
		local modo, cara = Config.MODOS[id], Kit.modo[id]
		local b = Kit.botao({
			nome = "Modo_" .. id, cor = cor.creme, tamanho = UDim2.fromOffset(214, 176), posicao = UDim2.fromOffset(8 + (i - 1) * 230, 62), pai = voto, texto = "",
			ao = function()
				meuVoto = id
				Rede.remoto("Votar"):FireServer(id)
				M.pintarVoto()
			end,
		})
		b.inst.Rotation = ({ -1.5, 1, -0.8, 1.6 })[i]
		quadro({ Name = "Faixa", Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = cara.cor, ZIndex = 3, Parent = b.face }, { Kit.canto(8) })
		texto({ Text = cara.icone, TextSize = 44, Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(56, 56), ZIndex = 4, Parent = b.face })
		local claro = cara.cor == cor.amarelo
		texto({ Text = string.upper(modo.nome), Estilo = "titulo", TextSize = 21, TextWrapped = true, TextColor3 = if claro then cor.noite else cor.branco, Position = UDim2.fromOffset(62, 4), Size = UDim2.new(1, -68, 0, 56), ZIndex = 4, Parent = b.face })
		texto({ Text = modo.desc, TextSize = 14, TextWrapped = true, Position = UDim2.fromOffset(12, 68), Size = UDim2.new(1, -24, 0, 52), ZIndex = 4, Parent = b.face })
		local premio = math.floor((modo.premio - 1) * 100 + 0.5)
		texto({ Text = if premio > 0 then `+{premio}% moedas` else "prêmio normal", Estilo = "numero", TextSize = 16, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(12, 124), Size = UDim2.new(1, -24, 0, 18), ZIndex = 4, Parent = b.face })
		local votos = texto({ Text = "", TextSize = 18, Position = UDim2.fromOffset(12, 144), Size = UDim2.new(1, -24, 0, 24), ZIndex = 4, Parent = b.face })
		local trava = Kit.etiqueta({ Text = "", Cor = cor.noite, TextSize = 18, Rotation = -6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), ZIndex = 7, Parent = b.face })
		local selo = Kit.splash({ Tam = 62, Cor = cor.verde, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 4), ZIndex = 8, Visible = false, Parent = b.face })
		texto({ Text = "✔", Estilo = "forte", TextSize = 28, TextColor3 = cor.branco, Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = selo })
		cartoes[id] = { b = b, votos = votos, trava = trava, selo = selo }
	end
	dica = Kit.etiqueta({ Text = "", Cor = cor.noite, Contorno = 0, Estilo = "corpo", TextSize = 16, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Parent = voto })
end
function M.pintarVoto()
	local nivel = estado:GetAttribute("Nivel") or 1
	for id, c in cartoes do
		local modo = Config.MODOS[id]
		local livre = nivel >= modo.nivel
		local n = estado:GetAttribute("Votos_" .. id) or 0
		c.votos.Text = if n > 0 then string.rep("🙋", math.min(n, 8)) else ""
		c.trava.Text = `🔒 NÍVEL {modo.nivel}`
		c.trava.Visible = not livre
		c.selo.Visible = meuVoto == id
		c.b.definir(nil, if meuVoto == id then Color3.fromRGB(255, 236, 160) else cor.creme, livre)
	end
end

-- ===== Abertura =====
local function abertura()
	local id = estado:GetAttribute("Modo")
	local modo, cara = Config.MODOS[id], Kit.modo[id]
	if not modo then
		return
	end
	local cena = quadro({ Name = "Abertura", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(640, 260), Parent = raiz })
	local e = novo("UIScale", { Scale = if Kit.reduzido then 1 else 0.1, Parent = cena })
	local s = Kit.splash({ Tam = 250, Quadrados = 5, Contorno = 6, Cor = cara.cor, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Parent = cena })
	Kit.pulsar(s, 1.2, { Rotation = 12 })
	texto({ Text = cara.icone, TextSize = 92, Position = UDim2.fromScale(0, -0.12), Size = UDim2.new(1, 0, 0, 120), ZIndex = 5, Parent = cena })
	Kit.etiqueta({ Text = string.upper(modo.nome), Cor = cor.vermelho, TextColor3 = cor.amarelo, Contorno = 5, Estilo = "titulo", TextSize = 54, Rotation = -3, MargemX = 26, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(320, 106), ZIndex = 6, Parent = cena })
	local mod = estado:GetAttribute("Modificador") ~= "nenhum"
	Kit.etiqueta({ Text = if mod then `MALUQUICE DO DIA: {estado:GetAttribute("ModNome")}` else modo.desc, Cor = cor.creme, TextColor3 = cor.noite, TextSize = 22, Rotation = 1.5, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(320, 192), ZIndex = 6, Parent = cena })
	if mod then
		Kit.etiqueta({ Text = estado:GetAttribute("ModDesc") or "", Cor = cor.noite, Contorno = 0, Estilo = "corpo", TextSize = 16, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(320, 236), ZIndex = 6, Parent = cena })
	end
	Kit.som("conquista")
	Kit.anima(e, 0.4, { Scale = if Kit.tela.compacto then 0.62 else 1 }, Enum.EasingStyle.Back)
	task.delay(2.9, function()
		Kit.anima(e, 0.2, { Scale = 0.01 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.22)
		cena:Destroy()
	end)
end

-- ===== Resultado =====
local resultado: Frame? = nil
local vez = 0
local FRASES = { [0] = "O gerente está sem palavras. E sem mercado.", "Sobrevivemos! Tecnicamente.", "Que turno! O chão quase nem grudou.", "LENDÁRIOS! Cancelem as férias de todo mundo." }
function M.fecharResultado()
	vez += 1
	if resultado then
		resultado:Destroy()
		resultado = nil
		Kit.focar(nil)
	end
end
function M.resumo(r: any)
	if type(r) ~= "table" then
		return
	end
	M.fecharResultado()
	local minha = vez
	local fundo = quadro({ Name = "Resultado", Size = UDim2.fromScale(1, 1), BackgroundColor3 = cor.noite, BackgroundTransparency = 0.35, Parent = raiz })
	resultado = fundo
	local _, folha = Kit.papel({ Name = "Cartaz", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromOffset(880, 560), Contorno = 6, Sombra = 10, Parent = fundo })
	local suporte = folha.Parent :: Frame
	local e = novo("UIScale", { Scale = if Kit.tela.compacto then 0.6 else 1, Parent = suporte })
	Kit.picote(suporte, "baixo", 880, cor.creme, 6, 30)
	quadro({ Size = UDim2.new(1, 0, 0, 176), BackgroundColor3 = cor.vermelho, Parent = folha }, { Kit.canto(4) })
	texto({ Text = if r.estrelas > 0 then "TURNO ENCERRADO!" else "QUE TURNO FOI ESSE?", Estilo = "titulo", TextSize = 42, TextColor3 = cor.amarelo, Borda = cor.noite, Position = UDim2.fromOffset(28, 14), Size = UDim2.fromOffset(500, 48), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	texto({ Text = FRASES[math.clamp(r.estrelas, 0, 3)], TextSize = 17, TextColor3 = cor.branco, TextWrapped = true, Position = UDim2.fromOffset(28, 64), Size = UDim2.fromOffset(440, 40), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	texto({ Text = `R$ {Kit.milhar(r.receita)}`, Estilo = "titulo", TextSize = 52, TextColor3 = cor.branco, Borda = cor.noite, Position = UDim2.fromOffset(28, 108), Size = UDim2.fromOffset(420, 58), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	for i = 1, 3 do
		local x = 540 + (i - 1) * 116
		local s = Kit.splash({ Tam = 104, Cor = cor.vinho, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, 78), Parent = folha })
		local t = texto({ Text = "★", TextSize = 62, TextColor3 = cor.vermelho, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = s })
		texto({ Text = `R$ {Kit.milhar(r.metas[i])}`, Estilo = "numero", TextSize = 16, TextColor3 = cor.branco, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 138), Size = UDim2.fromOffset(110, 20), Parent = folha })
		if i <= r.estrelas then
			task.delay(0.35 + i * 0.5, function()
				if vez ~= minha then
					return
				end
				Kit.pintarSplash(s, cor.amarelo)
				t.TextColor3 = cor.vermelho
				local es = novo("UIScale", { Scale = 2.6, Parent = s })
				Kit.anima(es, 0.35, { Scale = 1 }, Enum.EasingStyle.Bounce)
				Kit.som("estrela", 1, 0.9 + i * 0.12)
			end)
		end
	end
	if r.recordeEquipe then
		Kit.carimbo({ Text = "RECORDE DA EQUIPE!", TextSize = 26, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(330, 470), ZIndex = 9, Parent = folha })
	end
	texto({ Text = "FOLHA DE PAGAMENTO", Estilo = "titulo", TextSize = 22, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(28, 190), Size = UDim2.fromOffset(400, 26), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	for i, j in r.jogadores do
		if i > 6 then
			break
		end
		local eh = j.id == eu.UserId
		local f = quadro({ Position = UDim2.fromOffset(28, 220 + (i - 1) * 44), Size = UDim2.fromOffset(400, 40), BackgroundColor3 = if eh then cor.amarelo else cor.branco, Parent = folha }, { Kit.canto(4) })
		texto({ Text = `{i}º`, Estilo = "titulo", TextSize = 22, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 40, 1, 0), Parent = f })
		texto({ Text = j.nome, Estilo = "forte", TextSize = 17, Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, -180, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
		texto({ Text = `R$ {Kit.milhar(j.moedas)}{if j.recorde then " 🏆" else ""}`, Estilo = "numero", TextSize = 20, TextColor3 = cor.mata, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 130, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
	end
	texto({ Text = "PRÊMIOS DO TURNO", Estilo = "titulo", TextSize = 22, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(456, 190), Size = UDim2.fromOffset(396, 26), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	for i, p in r.premios do
		if i > 4 then
			break
		end
		local f = quadro({ Position = UDim2.fromOffset(456, 220 + (i - 1) * 60), Size = UDim2.fromOffset(396, 54), BackgroundColor3 = cor.branco, Rotation = if i % 2 == 0 then 0.8 else -0.8, Parent = folha }, { Kit.canto(4), Kit.contorno(3) })
		texto({ Text = p.icone, TextSize = 34, Size = UDim2.new(0, 56, 1, 0), Parent = f })
		texto({ Text = `{p.nome} ({p.valor})`, Estilo = "numero", TextSize = 18, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -64, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		texto({ Text = p.jogador, TextSize = 15, Position = UDim2.fromOffset(58, 28), Size = UDim2.new(1, -64, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	end
	if #r.premios == 0 then
		texto({ Text = "Ninguém aprontou o bastante. Decepcionante.", TextSize = 17, TextWrapped = true, Position = UDim2.fromOffset(456, 226), Size = UDim2.fromOffset(390, 44), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	end
	texto({ Text = `Satisfação dos clientes: {math.floor(r.reputacao)}%{if r.reputacao < 35 then "  (custou uma estrela!)" else ""}`, TextSize = 16, Position = UDim2.fromOffset(28, 508), Size = UDim2.fromOffset(420, 24), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	local b = Kit.botao({ nome = "Continuar", texto = "SÓ MAIS UM!", cor = cor.verde, letra = 26, tamanho = UDim2.fromOffset(250, 62), posicao = UDim2.new(1, -24, 1, -20), ancora = Vector2.new(1, 1), pai = folha, z = 5, ao = M.fecharResultado })
	Kit.focar(if Kit.tela.controle then b.inst else nil)
	if not Kit.reduzido then
		local cheia = e.Scale
		e.Scale = cheia * 0.5
		Kit.anima(e, 0.35, { Scale = cheia }, Enum.EasingStyle.Back)
	end
end

-- ===== Fases =====
local function arrumar()
	local c = Kit.tela.compacto
	-- no computador a carteira mora no canto de baixo: os cartões encolhem um pouco e vão para o lado
	escalaVoto.Scale = if c then 0.6 elseif Kit.tela.toque then 1 else 0.86
	voto.Position = UDim2.new(0.5, if c or Kit.tela.toque then 0 else 124, 1, if c then -6 elseif Kit.tela.toque then -122 else -22)
end
function M.discreto(sim: boolean)
	voto.Visible = not sim and estado:GetAttribute("Fase") == "Intervalo"
end
local function mudou()
	local fase = estado:GetAttribute("Fase")
	voto.Visible = fase == "Intervalo"
	if fase == "Intervalo" then
		meuVoto = nil
		dica.Text = "DICA: " .. DICAS[math.random(1, #DICAS)]
		M.fecharResultado()
		M.pintarVoto()
	elseif fase == "Turno" then
		if Kit.tela.controle then
			Kit.focar(nil)
		end
		M.fecharResultado()
		task.defer(abertura) -- modo e maluquice chegam no mesmo pacote
	end
end
function M.montar()
	estado = RS:WaitForChild("Estado")
	raiz = Kit.palco("MercadoTurno", 5)
	montarVoto()
	for id in Config.MODOS do
		estado:GetAttributeChangedSignal("Votos_" .. id):Connect(M.pintarVoto)
	end
	estado:GetAttributeChangedSignal("Nivel"):Connect(M.pintarVoto)
	estado:GetAttributeChangedSignal("Fase"):Connect(mudou)
	Kit.aoMudar:Connect(arrumar)
	-- no controle, o direcional para baixo entra nos cartões de voto
	UserInputService.InputBegan:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.DPadDown and voto.Visible and game:GetService("GuiService").SelectedObject == nil then
			Kit.focar(cartoes.normal.b.inst)
		end
	end)
	arrumar()
	mudou()
end
return M
