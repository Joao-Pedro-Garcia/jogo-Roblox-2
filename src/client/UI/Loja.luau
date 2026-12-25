-- Encarte da loja: uniformes, chapéus, carrinhos, ferramentas, melhorias coletivas, conquistas, números e ajustes.
-- API: montar(), abrir(), fechar(), aberta(), perfil(p)
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Conquistas = require(RS.Shared.Conquistas)
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Rede = require(RS.Shared.Rede)
local C = require(script.Parent.Parent.Contexto)
local Kit = require(script.Parent.Kit)
local Desenhos = require(script.Parent.Desenhos)
local M = {}
local cor, quadro, texto, novo = Kit.cor, Kit.quadro, Kit.texto, Kit.novo
local estado: Instance
local raiz: Frame, tela: Frame, folha: Frame, escala: UIScale, lista: ScrollingFrame, grade: UIGridLayout
local saldo: TextLabel, cofre: TextLabel
local perfil: any = { moedas = 0, possui = {}, equipado = {}, stats = {}, conquistas = {}, titulo = "", recorde = 0 }
local aba = "uniforme"
local abas: { [string]: Kit.Botao } = {}
local ABAS = { { "uniforme", "UNIFORMES" }, { "chapeu", "CHAPÉUS" }, { "carrinho", "CARRINHOS" }, { "ferramenta", "ESFREGÕES" }, { "melhorias", "MERCADO" }, { "conquistas", "CONQUISTAS" }, { "numeros", "NÚMEROS" }, { "ajustes", "AJUSTES" } }
local ajuste = { Musica = true, Efeitos = true, reduzido = false }
local NUMEROS = {
	{ "turnos", "Turnos trabalhados", "🕐" }, { "estrelas", "Estrelas ganhas", "⭐" }, { "caixasRepostas", "Caixas repostas", "📦" }, { "cestas", "Cestas de longe", "🏀" },
	{ "clientesAtendidos", "Clientes atendidos", "💳" }, { "itensVendidos", "Itens bipados", "🛒" }, { "pedidosFeitos", "Pedidos entregues", "🎁" }, { "pocasLimpas", "Poças limpas", "🧽" },
	{ "galinhas", "Galinhas devolvidas", "🐔" }, { "ladroes", "Ninjas agarrados", "🥷" }, { "melancias", "Melancias vencidas", "🍉" }, { "paesAssados", "Pães assados", "🥖" },
	{ "carrinhosDomados", "Carrinhos domados", "🤠" }, { "trombadas", "Trombadas", "💥" }, { "tombos", "Tombos", "🤕" },
}

local function limpar()
	for _, f in lista:GetChildren() do
		if f:IsA("GuiObject") then
			f:Destroy()
		end
	end
end
local function cartao(ordem: number, nome: string, larg: number, alt: number): Frame
	grade.CellSize = UDim2.fromOffset(larg, alt)
	return quadro({ Name = nome, LayoutOrder = ordem, BackgroundColor3 = cor.branco, Parent = lista }, { Kit.canto(6), Kit.contorno(3) })
end
local function pintarItens(cat: string)
	local n = 0
	for _, item in Cosmeticos.itens do
		if item.cat ~= cat then
			continue
		end
		n += 1
		local tem, usa = perfil.possui[item.id] == true, perfil.equipado[cat] == item.id
		local f = cartao(n, item.id, 232, 218)
		f.BackgroundColor3 = if usa then Color3.fromRGB(255, 240, 180) else cor.branco
		local d = Desenhos.cosmetico(item.id, 108)
		d.AnchorPoint, d.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6)
		d.Parent = f
		texto({ Text = item.nome, Estilo = "numero", TextSize = 17, TextWrapped = true, Position = UDim2.fromOffset(6, 116), Size = UDim2.new(1, -12, 0, 36), Parent = f })
		local pode = tem or perfil.moedas >= item.preco
		local b = Kit.botao({
			nome = "Acao", texto = if usa then "EM USO" elseif tem then "USAR" else `R$ {Kit.milhar(item.preco)}`, cor = if tem then cor.verde else cor.vermelho, letra = 20,
			tamanho = UDim2.new(1, -20, 0, 46), posicao = UDim2.new(0, 10, 1, -56), pai = f, folga = 0.5,
			ao = function()
				Rede.remoto("Loja"):FireServer(if perfil.possui[item.id] then "equipar" else "comprar", item.id)
			end,
		})
		b.definir(nil, nil, not usa and pode)
	end
end
local function pintarMelhorias()
	for i, m in Config.MELHORIAS do
		local n, max = estado:GetAttribute("M_" .. m.id) or 0, #m.precos
		local preco, livre = m.precos[n + 1], (estado:GetAttribute("Nivel") or 1) >= m.nivel
		local f = cartao(i, m.id, 356, 150)
		texto({ Text = m.icone, TextSize = 46, Position = UDim2.fromOffset(6, 8), Size = UDim2.fromOffset(64, 60), Parent = f })
		texto({ Text = m.nome, Estilo = "numero", TextSize = 20, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(74, 8), Size = UDim2.new(1, -80, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		texto({ Text = m.desc, Estilo = "miudo", TextSize = 14, TextWrapped = true, Position = UDim2.fromOffset(74, 32), Size = UDim2.new(1, -82, 0, 40), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = f })
		for k = 1, max do
			quadro({ Position = UDim2.fromOffset(12 + (k - 1) * 34, 104), Size = UDim2.fromOffset(28, 16), BackgroundColor3 = if k <= n then cor.verde else cor.palha, Parent = f }, { Kit.canto(3), Kit.contorno(2) })
		end
		local b = Kit.botao({
			nome = "Acao", texto = if not preco then "COMPLETO" elseif not livre then `NÍVEL {m.nivel}` else `R$ {Kit.milhar(preco)}`, cor = cor.vermelho, letra = 20, tamanho = UDim2.fromOffset(190, 48),
			posicao = UDim2.new(1, -200, 1, -58), pai = f, folga = 0.5,
			ao = function()
				Rede.remoto("Loja"):FireServer("melhoria", m.id)
			end,
		})
		b.definir(nil, nil, preco ~= nil and livre and (estado:GetAttribute("Cofre") or 0) >= preco)
	end
end
local function pintarConquistas()
	for i, c in Conquistas do
		local tem, q = perfil.conquistas[c.id] == true, perfil.stats[c.stat] or 0
		local f = cartao(i, c.id, 356, 124)
		f.BackgroundColor3 = if tem then Color3.fromRGB(255, 240, 180) else cor.branco
		texto({ Text = c.nome, Estilo = "numero", TextSize = 19, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		texto({ Text = `Título: {c.titulo}`, TextSize = 14, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		if tem then
			local usa = perfil.titulo == c.titulo
			Kit.botao({ nome = "Acao", texto = if usa then "EM USO" else "USAR TÍTULO", cor = cor.verde, letra = 18, tamanho = UDim2.new(1, -24, 0, 46), posicao = UDim2.new(0, 12, 1, -54), pai = f, folga = 0.5, ao = function()
				Rede.remoto("Loja"):FireServer("titulo", c.id)
			end }).definir(nil, nil, not usa)
		else
			local _, definir = Kit.barra({ Position = UDim2.fromOffset(12, 64), Size = UDim2.new(1, -24, 0, 18), Cor = cor.ouro, Parent = f })
			definir(q / c.alvo)
			texto({ Text = `{math.min(q, c.alvo)}/{c.alvo}   prêmio R$ {c.premio}`, TextSize = 14, Position = UDim2.fromOffset(12, 88), Size = UDim2.new(1, -24, 0, 22), Parent = f })
		end
	end
end
local function pintarNumeros()
	for i, n in NUMEROS do
		local f = cartao(i, n[1], 232, 84)
		texto({ Text = n[3], TextSize = 32, Size = UDim2.new(0, 60, 1, 0), Parent = f })
		texto({ Text = Kit.milhar(perfil.stats[n[1]] or 0), Estilo = "numero", TextSize = 28, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(62, 10), Size = UDim2.new(1, -68, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		texto({ Text = n[2], TextSize = 13, Position = UDim2.fromOffset(62, 46), Size = UDim2.new(1, -68, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	end
	local f = cartao(0, "recorde", 232, 84)
	f.BackgroundColor3 = cor.amarelo
	texto({ Text = "🏆", TextSize = 32, Size = UDim2.new(0, 60, 1, 0), Parent = f })
	texto({ Text = "R$ " .. Kit.milhar(perfil.recorde or 0), Estilo = "numero", TextSize = 25, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(62, 10), Size = UDim2.new(1, -68, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	texto({ Text = "Recorde num turno", TextSize = 13, Position = UDim2.fromOffset(62, 46), Size = UDim2.new(1, -68, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
end
local pintar
local function pintarAjustes()
	for i, a in { { "Musica", "Música" }, { "Efeitos", "Efeitos sonoros" }, { "reduzido", "Movimento reduzido" } } do
		local chave = a[1]
		local f = cartao(i, chave, 356, 124)
		texto({ Text = a[2], Estilo = "numero", TextSize = 22, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 30), Parent = f })
		local liga = ajuste[chave]
		Kit.botao({ nome = "Acao", texto = if liga then "LIGADO" else "DESLIGADO", cor = if liga then cor.verde else cor.anil, letra = 22, tamanho = UDim2.new(1, -40, 0, 54), posicao = UDim2.new(0, 20, 1, -64), pai = f, ao = function()
			ajuste[chave] = not ajuste[chave]
			if chave == "reduzido" then
				Kit.reduzido = ajuste.reduzido
			elseif C.Audio then
				C.Audio.volume(chave, if ajuste[chave] then 1 else 0)
				if chave == "Efeitos" then
					C.Audio.volume("Ambiente", if ajuste[chave] then 1 else 0)
				end
			end
			pintar()
		end })
	end
end
function pintar()
	if not tela.Visible then
		return
	end
	local rolagem = lista.CanvasPosition
	local foco = game:GetService("GuiService").SelectedObject
	local nomeFoco = foco and foco:IsDescendantOf(lista) and foco.Parent and foco.Parent.Name
	limpar()
	saldo.Text = "R$ " .. Kit.milhar(perfil.moedas)
	cofre.Text = `COFRE DA EQUIPE: R$ {Kit.milhar(estado:GetAttribute("Cofre") or 0)}`
	cofre.Visible = aba == "melhorias"
	if aba == "melhorias" then
		pintarMelhorias()
	elseif aba == "conquistas" then
		pintarConquistas()
	elseif aba == "numeros" then
		pintarNumeros()
	elseif aba == "ajustes" then
		pintarAjustes()
	else
		pintarItens(aba)
	end
	for id, b in abas do
		b.definir(nil, if id == aba then cor.amarelo else cor.vermelho, nil)
	end
	lista.CanvasPosition = rolagem
	if nomeFoco then -- o controle continua no mesmo cartão depois de comprar
		local f = lista:FindFirstChild(nomeFoco)
		Kit.focar(f and f:FindFirstChild("Acao") :: GuiObject?)
	end
end
function M.perfil(p: any)
	perfil = p
	pintar()
end
function M.aberta(): boolean
	return tela ~= nil and tela.Visible
end
function M.fechar()
	if M.aberta() then
		tela.Visible = false
		limpar()
		Kit.focar(nil)
		if M.aoAlternar then
			M.aoAlternar(false)
		end
	end
end
function M.abrir(qual: string?)
	if M.aberta() then
		return M.fechar()
	end
	aba = qual or aba
	tela.Visible = true
	pintar()
	Kit.focar(if Kit.tela.controle then abas[aba].inst else nil)
	if not Kit.reduzido then
		local cheia = escala.Scale
		escala.Scale = cheia * 0.7
		Kit.anima(escala, 0.22, { Scale = cheia }, Enum.EasingStyle.Back)
	end
	if M.aoAlternar then
		M.aoAlternar(true)
	end
end
function M.montar()
	estado = RS:WaitForChild("Estado")
	raiz = Kit.palco("MercadoLoja", 8)
	tela = quadro({ Name = "Loja", Size = UDim2.fromScale(1, 1), BackgroundColor3 = cor.noite, BackgroundTransparency = 0.4, Active = true, Visible = false, Parent = raiz })
	local suporte
	suporte, folha = Kit.papel({ Name = "Encarte", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(1080, 640), Contorno = 6, Sombra = 10, Parent = tela })
	escala = novo("UIScale", { Parent = suporte })
	quadro({ Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = cor.amarelo, Parent = folha }, { Kit.canto(4) })
	texto({ Text = "ENCARTE DO FUNCIONÁRIO", Estilo = "titulo", TextSize = 40, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(26, 18), Size = UDim2.fromOffset(620, 48), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	saldo = Kit.etiqueta({ Cor = cor.noite, TextColor3 = cor.amarelo, TextSize = 28, Rotation = 2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -96, 0, 42), Parent = folha })
	Kit.botao({ nome = "Fechar", texto = "X", cor = cor.vermelho, letra = 30, tamanho = UDim2.fromOffset(58, 58), posicao = UDim2.new(1, -74, 0, 12), pai = folha, z = 6, ao = M.fechar })
	for i, a in ABAS do
		local id = a[1]
		abas[id] = Kit.botao({ nome = "Aba_" .. id, texto = a[2], cor = cor.vermelho, letra = 17, tamanho = UDim2.fromOffset(176, 54), posicao = UDim2.fromOffset(18, 100 + (i - 1) * 65), pai = folha, ao = function()
			aba = id
			lista.CanvasPosition = Vector2.zero
			pintar()
		end })
	end
	cofre = Kit.etiqueta({ Cor = cor.verde, TextSize = 20, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, 636, 1, -14), ZIndex = 6, Parent = folha })
	lista = novo("ScrollingFrame", {
		Name = "Itens", Position = UDim2.fromOffset(212, 98), Size = UDim2.new(1, -226, 1, -112), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 10,
		ScrollBarImageColor3 = cor.noite, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false, Parent = folha,
	}, { Kit.margem(8, 8) })
	grade = novo("UIGridLayout", { CellPadding = UDim2.fromOffset(18, 18), CellSize = UDim2.fromOffset(232, 218), SortOrder = Enum.SortOrder.LayoutOrder, Parent = lista })
	local function arrumar()
		escala.Scale = if Kit.tela.compacto then math.min(Kit.tela.h / 660, Kit.tela.w / 1100) else 1
	end
	arrumar()
	Kit.aoMudar:Connect(arrumar)
	for _, a in { "Cofre", "Nivel" } do
		estado:GetAttributeChangedSignal(a):Connect(function()
			if aba == "melhorias" then
				pintar()
			end
		end)
	end
	for _, m in Config.MELHORIAS do
		estado:GetAttributeChangedSignal("M_" .. m.id):Connect(function()
			if aba == "melhorias" then
				pintar()
			end
		end)
	end
end
return M
