-- Minijogo do caixa: esteira com os produtos, BIP, item sem código (3 nomes) e troco (3 opções). Só mostra e responde;
-- quem decide é o servidor. Teclas: E bipa, 1/2/3 escolhem, Q sai. Controle: X bipa, X/Y/B escolhem, direcional para baixo sai.
local RS = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local Kit = require(script.Parent.Kit)
local Desenhos = require(script.Parent.Desenhos)
local M = {}
local cor, quadro, texto, novo = Kit.cor, Kit.quadro, Kit.texto, Kit.novo
local raiz: Frame, painel: Frame, folha: Frame, escala: UIScale
local titulo: TextLabel, total: TextLabel, combo: TextLabel, recado: TextLabel, pergunta: TextLabel, contagem: TextLabel
local trilho: Frame, vidro: Frame
local bip: Kit.Botao
local opcoes: { Kit.Botao } = {}
local estado: any = nil
local celas: { Frame } = {}
local assinatura = ""
local CELA = 96

local function enviar(acao: string, valor: any?)
	Rede.remoto("Caixa"):FireServer(acao, valor)
end
local function bipar()
	if estado and estado.fase == "bipar" then
		enviar("bipar")
	end
end
local function escolher(i: number)
	if not estado or not estado.opcoes or estado.opcoes[i] == nil then
		return
	end
	if estado.fase == "codigo" then
		enviar("produto", estado.opcoes[i])
	elseif estado.fase == "troco" then
		enviar("troco", i)
	end
end
local function sair()
	enviar("sair")
end
function M.aberto(): boolean
	return estado ~= nil
end
local function montar()
	painel, folha = Kit.papel({ Name = "Caixa", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(760, 326), Contorno = 5, Sombra = 8, Visible = false, Parent = raiz })
	escala = novo("UIScale", { Parent = painel })
	Kit.picote(painel, "cima", 760, cor.creme, 5, 24)
	titulo = texto({ Estilo = "titulo", TextSize = 24, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(20, 14), Size = UDim2.fromOffset(340, 28), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	total = texto({ Estilo = "numero", TextSize = 32, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -76, 0, 10), Size = UDim2.fromOffset(180, 34), TextXAlignment = Enum.TextXAlignment.Right, Parent = folha })
	combo = Kit.etiqueta({ Cor = cor.verde, TextSize = 18, Rotation = -4, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(420, 12), Parent = folha })
	Kit.botao({ nome = "Sair", texto = "X", cor = cor.vermelho, letra = 24, tamanho = UDim2.fromOffset(46, 46), posicao = UDim2.new(1, -56, 0, 8), pai = folha, z = 5, ao = sair }).inst.Selectable = false
	-- esteira
	local esteira = quadro({ Name = "Esteira", Position = UDim2.fromOffset(16, 56), Size = UDim2.new(1, -32, 0, 112), BackgroundColor3 = cor.noite, ClipsDescendants = true, Parent = folha }, { Kit.canto(6) })
	for i = 0, 15 do
		quadro({ Position = UDim2.fromOffset(i * 48, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = cor.anil, BackgroundTransparency = 0.5, Parent = esteira })
	end
	trilho = quadro({ Name = "Trilho", Position = UDim2.fromOffset(60, 8), Size = UDim2.new(0, 10, 1, -16), Parent = esteira })
	vidro = quadro({ Name = "Leitor", Position = UDim2.fromOffset(52, 0), Size = UDim2.new(0, CELA + 16, 1, 0), BackgroundColor3 = cor.vermelho, BackgroundTransparency = 0.72, ZIndex = 5, Parent = esteira }, {
		quadro({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = cor.vermelho, ZIndex = 6 }),
	})
	recado = texto({ Estilo = "titulo", TextSize = 26, TextColor3 = cor.amarelo, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = esteira })
	pergunta = texto({ Estilo = "numero", TextSize = 21, Position = UDim2.fromOffset(20, 174), Size = UDim2.new(1, -120, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	contagem = texto({ Estilo = "titulo", TextSize = 28, TextColor3 = cor.vermelho, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 174), Size = UDim2.fromOffset(80, 30), TextXAlignment = Enum.TextXAlignment.Right, Parent = folha })
	bip = Kit.botao({ nome = "Bipar", texto = "BIP!", estilo = "titulo", cor = cor.vermelho, letra = 48, tamanho = UDim2.new(1, -40, 0, 96), posicao = UDim2.fromOffset(20, 210), pai = folha, folga = 0.05, som = "", ao = bipar })
	Kit.tecla({ Tecla = "E", Botao = Enum.KeyCode.ButtonX, Position = UDim2.fromOffset(16, 28), Size = UDim2.fromOffset(38, 38), ZIndex = 6, Parent = bip.inst })
	local botoes = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB }
	for i = 1, 3 do
		opcoes[i] = Kit.botao({ nome = "Opcao" .. i, cor = cor.amarelo, letra = 21, tamanho = UDim2.fromOffset(230, 96), posicao = UDim2.fromOffset(20 + (i - 1) * 245, 210), pai = folha, folga = 0.15, ao = function()
			escolher(i)
		end })
		Kit.tecla({ Tecla = tostring(i), Botao = botoes[i], Position = UDim2.fromOffset(-6, -8), ZIndex = 6, Parent = opcoes[i].inst })
	end
end
local function desenharItens(e: any)
	local nova = table.concat(e.itens, ",") .. (e.cliente or "")
	if nova ~= assinatura or e.indice == 1 and e.total == 0 and #celas ~= #e.itens then
		assinatura = nova
		for _, c in celas do
			c:Destroy()
		end
		table.clear(celas)
		for i, id in e.itens do
			local c = quadro({ Position = UDim2.fromOffset((i - 1) * (CELA + 14), 0), Size = UDim2.fromOffset(CELA, CELA), BackgroundColor3 = cor.creme, Parent = trilho }, { Kit.canto(8) })
			local d = Desenhos.produto(id, CELA - 10)
			d.Position = UDim2.fromOffset(5, 5)
			d.Parent = c
			celas[i] = c
		end
		trilho.Position = UDim2.fromOffset(760, 8)
	end
	Kit.anima(trilho, 0.16, { Position = UDim2.fromOffset(60 - (math.max(e.indice, 1) - 1) * (CELA + 14), 8) })
	for i, c in celas do
		c.BackgroundTransparency = if i < e.indice then 0.7 else 0
	end
end
function M.definir(e: any)
	estado = if type(e) == "table" then e else nil
	painel.Visible = estado ~= nil
	if not estado then
		assinatura = ""
		for _, c in celas do
			c:Destroy()
		end
		table.clear(celas)
		return
	end
	local fase = estado.fase
	titulo.Text = if fase == "espera" then `CAIXA {estado.caixa}` else string.upper("Cliente " .. (estado.cliente or ""))
	total.Text = "R$ " .. Kit.milhar(estado.total or 0)
	combo.Text = `COMBO x{estado.combo or 0}`
	combo.Visible = (estado.combo or 0) >= 2
	desenharItens(estado)
	vidro.Visible = fase == "bipar" or fase == "codigo"
	recado.Text = if fase == "espera" then (if (estado.fila or 0) > 0 then "O PRÓXIMO JÁ VEM..." else "PRÓXIMO! (cadê o próximo?)") elseif fase == "troco" then "PAGOU EM DINHEIRO!" else ""
	pergunta.Text = if fase == "bipar"
		then `Item {estado.indice} de {#estado.itens}`
		elseif fase == "codigo" then "Sem código de barras! Que produto é esse?"
		elseif fase == "troco" then `Deu R$ {Kit.milhar(estado.pago or 0)}. Quanto é o troco?`
		else "Fique por perto. Andar para longe fecha o caixa."
	bip.inst.Visible = fase == "bipar" or fase == "espera"
	bip.definir(if fase == "espera" then "..." else "BIP!", nil, fase == "bipar")
	for i, b in opcoes do
		local o = estado.opcoes and estado.opcoes[i]
		b.inst.Visible = o ~= nil
		if o ~= nil then
			b.definir(if fase == "codigo" then (if Produtos.porId[o] then Produtos.porId[o].nome else "?") else `R$ {o}`, nil, true)
			b.rotulo.TextSize = if fase == "troco" then 34 else 21
		end
	end
end
function M.tique(agora: number)
	local p = estado and estado.prazo
	contagem.Text = if p then tostring(math.max(0, math.ceil(p - agora))) else ""
end
function M.montar()
	raiz = Kit.palco("MercadoCaixa", 6)
	montar()
	local function arrumar()
		local t = Kit.tela
		escala.Scale = if t.compacto then 0.66 else 1
		painel.Position = UDim2.new(0.5, if t.compacto or t.toque then 0 else 110, 1, if t.compacto then -8 elseif t.toque then -130 else -26)
	end
	arrumar()
	Kit.aoMudar:Connect(arrumar)
	Rede.remoto("EstadoCaixa").OnClientEvent:Connect(M.definir)
	UserInputService.InputBegan:Connect(function(i)
		if not estado or UserInputService:GetFocusedTextBox() then
			return
		end
		local k = i.KeyCode
		local escolhendo = estado.opcoes ~= nil
		if k == Enum.KeyCode.E or k == Enum.KeyCode.ButtonX and not escolhendo then
			bipar()
		elseif k == Enum.KeyCode.One or k == Enum.KeyCode.KeypadOne or k == Enum.KeyCode.ButtonX then
			escolher(1)
		elseif k == Enum.KeyCode.Two or k == Enum.KeyCode.KeypadTwo or k == Enum.KeyCode.ButtonY then
			escolher(2)
		elseif k == Enum.KeyCode.Three or k == Enum.KeyCode.KeypadThree or k == Enum.KeyCode.ButtonB then
			escolher(3)
		elseif k == Enum.KeyCode.Q or k == Enum.KeyCode.DPadDown then
			sair()
		end
	end)
end
return M
