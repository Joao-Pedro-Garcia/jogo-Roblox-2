-- Toca tudo que está em Shared/Sons. API: tocar(nome, pos?, op?) e volume(grupo, 0..1).
-- Cada som guarda até MAX_VOZES instâncias prontas e as reaproveita; a mais antiga é roubada quando falta voz.
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local Sons = require(RS.Shared.Sons)
local Rede = require(RS.Shared.Rede)
local M = {}
local MAX_VOZES = 4
local REPETE = 0.045 -- o mesmo som não toca duas vezes dentro deste intervalo
local PASSO_RODA = 6.5 -- studs rodados entre um rangido e outro
type Voz = { som: Sound, lugar: Attachment?, em: number }
local vozes: { [string]: { Voz } } = {}
local ultimo: { [string]: number } = {}
local grupos: { [string]: SoundGroup } = {}
local rng = Random.new()

for _, nome in { "Efeitos", "Ambiente", "Musica" } do
	local g = Instance.new("SoundGroup")
	g.Name = nome
	g.Volume = 1
	g.Parent = SoundService
	grupos[nome] = g
end
-- Endereço do som e se é o original (tom natural) ou a reserva (tom ajustado).
local function fonte(def: Sons.Som): (string?, boolean)
	if def.id ~= "" then
		return if string.match(def.id, "^%d+$") then "rbxassetid://" .. def.id else def.id, true
	end
	return def.reserva, false
end
local function criar(nome: string, def: Sons.Som, endereco: string): Sound
	local s = Instance.new("Sound")
	s.Name = nome
	s.SoundId = endereco
	s.Looped = def.loop == true
	s.SoundGroup = grupos[def.grupo or "Efeitos"]
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = def.alcance or 80
	return s
end
function M.tocar(nome: string, pos: Vector3?, op: { volume: number?, pitch: number? }?): Sound?
	local def = Sons[nome]
	local endereco, original = nil, false
	if def then
		endereco, original = fonte(def)
	end
	local agora = os.clock()
	if not endereco or agora - (ultimo[nome] or 0) < REPETE then
		return nil
	end
	ultimo[nome] = agora
	local chave = if pos then nome .. "@" else nome
	local lista = vozes[chave]
	if not lista then
		lista = {}
		vozes[chave] = lista
	end
	local voz: Voz? = nil
	for _, v in lista do
		if not v.som.IsPlaying then
			voz = v
			break
		end
	end
	if not voz and #lista < MAX_VOZES then
		local som = criar(nome, def, endereco :: string)
		local lugar: Attachment? = nil
		if pos then
			lugar = Instance.new("Attachment")
			lugar.Name = "Som_" .. nome;
			(lugar :: Attachment).Parent = workspace.Terrain
			som.Parent = lugar
		else
			som.Parent = grupos[def.grupo or "Efeitos"]
		end
		voz = { som = som, lugar = lugar, em = 0 }
		table.insert(lista, voz :: Voz)
	end
	if not voz then
		voz = lista[1]
		for _, v in lista do
			if v.em < (voz :: Voz).em then
				voz = v
			end
		end
	end
	local v = voz :: Voz
	v.em = agora
	if v.lugar and pos then
		v.lugar.Position = pos -- o Terrain fica na origem, então local = mundo
	end
	v.som.Volume = def.volume * (op and op.volume or 1)
	v.som.PlaybackSpeed = (if original then 1 else def.pitch) * (op and op.pitch or 1) * rng:NextNumber(0.95, 1.06)
	v.som.TimePosition = 0
	v.som:Play()
	return v.som
end
function M.volume(grupo: string, v: number)
	if grupos[grupo] then
		TweenService:Create(grupos[grupo], TweenInfo.new(0.25), { Volume = math.clamp(v, 0, 1) }):Play()
	end
end
-- Música e zum-zum do mercado: só existem depois que os ids forem preenchidos.
local function trilha()
	local faixas: { [string]: Sound } = {}
	for _, nome in { "musica", "musicaRapida", "ambiente" } do
		local endereco = fonte(Sons[nome])
		if endereco then
			local s = criar(nome, Sons[nome], endereco)
			s.Volume = 0
			s.Parent = grupos[Sons[nome].grupo or "Musica"]
			s:Play()
			faixas[nome] = s
		end
	end
	if next(faixas) == nil then
		return
	end
	local estado = RS:WaitForChild("Estado")
	local atual = {}
	while true do
		local turno = estado:GetAttribute("Fase") == "Turno"
		local falta = (estado:GetAttribute("FimEm") or 0) - workspace:GetServerTimeNow()
		local corre = turno and faixas.musicaRapida ~= nil and (falta < 30 or (estado:GetAttribute("Caos") or 0) >= 85)
		local apagao = estado:GetAttribute("Apagao") == true
		for nome, s in faixas do
			local alvo = Sons[nome].volume
			if nome == "ambiente" then
				alvo *= if apagao then 0.3 else 1
			elseif apagao or (nome == "musicaRapida") ~= corre then
				alvo = 0 -- a rádio da loja também cai no apagão
			elseif not turno then
				alvo *= 0.55
			end
			if atual[nome] ~= alvo then
				if nome == "musicaRapida" and alvo > 0 then
					s.TimePosition = 0
				end
				atual[nome] = alvo
				TweenService:Create(s, TweenInfo.new(0.9), { Volume = alvo }):Play()
			end
		end
		task.wait(0.5)
	end
end
-- Rodinhas: cada carrinho range conforme a distância que rodou (vale para física, CFrame ou replicado).
local function rodinhas()
	local carros: { [Instance]: { pos: Vector3, rodou: number } } = {}
	local function entrou(i: Instance)
		task.defer(function()
			if i:GetAttribute("Tipo") == "Carrinho" and i:IsA("Model") and i:IsDescendantOf(workspace) then
				carros[i] = { pos = i:GetPivot().Position, rodou = 0 }
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal("Interativo"):Connect(entrou)
	CollectionService:GetInstanceRemovedSignal("Interativo"):Connect(function(i)
		carros[i] = nil
	end)
	for _, i in CollectionService:GetTagged("Interativo") do
		entrou(i)
	end
	while true do
		task.wait(0.12)
		for carro, e in carros do
			local pos = (carro :: Model):GetPivot().Position
			local d = (pos - e.pos).Magnitude
			e.pos = pos
			if d < 8 then -- salto maior que isso é teleporte
				e.rodou += d
				if e.rodou >= PASSO_RODA then
					e.rodou = 0
					M.tocar("rangido", pos, { pitch = 0.85 + math.min(d, 4) * 0.12, volume = 0.6 + math.min(d, 4) * 0.25 })
				end
			end
		end
	end
end
-- Originais vêm da rede: baixa antes para o primeiro bipe não chegar atrasado.
local function aquecer()
	local lista = {}
	for nome, def in Sons do
		local endereco, original = fonte(def)
		if endereco and original then
			table.insert(lista, criar(nome, def, endereco))
		end
	end
	if #lista > 0 then
		ContentProvider:PreloadAsync(lista)
	end
end
function M.iniciar()
	task.spawn(aquecer)
	task.spawn(trilha)
	task.spawn(rodinhas)
	-- Avisos trazem o próprio som; REPETE evita eco se a interface também pedir.
	Rede.remoto("Aviso").OnClientEvent:Connect(function(a)
		if type(a) == "table" and type(a.som) == "string" then
			M.tocar(a.som)
		end
	end)
end
return M
