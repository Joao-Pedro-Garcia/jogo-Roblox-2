-- Tabela de sons. `reserva` já vem dentro do cliente Roblox; com `id` vazio, é ela que toca.
-- Para usar o som original: envie assets/audio/<arquivo> no painel do Roblox e cole o número do asset em `id`.
-- `pitch` só vale para a reserva (afinada para lembrar o som certo); o original toca no tom natural.
-- grupo: "Efeitos" (padrão), "Ambiente" ou "Musica". alcance: distância em que o som posicional some.
export type Som = {
	id: string,
	reserva: string?,
	volume: number,
	pitch: number,
	arquivo: string?,
	grupo: string?,
	alcance: number?,
	loop: boolean?,
}
local R = "rbxasset://sounds/"
local PING, PASSO, ESTRONDO, FESTA = R .. "electronicpingshort.wav", R .. "action_jump_land.mp3", R .. "collide.wav", R .. "victory.wav"
local M: { [string]: Som } = {
	-- caixa registradora
	bip = { id = "", reserva = PING, volume = 0.3, pitch = 1.6, arquivo = "bipe.ogg", alcance = 60 },
	bipErro = { id = "", reserva = PING, volume = 0.4, pitch = 0.5, arquivo = "erro.ogg", alcance = 60 },
	erro = { id = "", reserva = PING, volume = 0.35, pitch = 0.5, arquivo = "erro.ogg" },
	gaveta = { id = "", reserva = R .. "SWITCH3.wav", volume = 0.5, pitch = 0.9, arquivo = "gaveta.ogg", alcance = 70 },
	moeda = { id = "", reserva = PING, volume = 0.16, pitch = 2.4, arquivo = "moeda.ogg", alcance = 60 },
	-- mãos e prateleiras
	pegar = { id = "", reserva = PASSO, volume = 0.35, pitch = 1.7, arquivo = "ploc.ogg", alcance = 50 },
	largar = { id = "", reserva = PASSO, volume = 0.45, pitch = 1.05, arquivo = "pancada.ogg", alcance = 60 },
	repor = { id = "", reserva = PASSO, volume = 0.35, pitch = 2.1, arquivo = "ploc.ogg", alcance = 50 },
	arremesso = { id = "", reserva = R .. "action_jump.mp3", volume = 0.5, pitch = 0.8, arquivo = "arremesso.ogg", alcance = 70 },
	esfregar = { id = "", reserva = R .. "action_swim.mp3", volume = 0.25, pitch = 2.2, arquivo = "esfregar.ogg", alcance = 45 },
	ploc = { id = "", reserva = R .. "Kerplunk.wav", volume = 0.35, pitch = 1.6, arquivo = "ploc.ogg", alcance = 60 },
	-- trapalhadas
	cesta = { id = "", reserva = FESTA, volume = 0.5, pitch = 1.5, arquivo = "cesta.ogg", alcance = 140 },
	tombo = { id = "", reserva = R .. "uuhhh.mp3", volume = 0.5, pitch = 1.1, arquivo = "tombo.ogg", alcance = 80 },
	pancada = { id = "", reserva = R .. "hit.wav", volume = 0.6, pitch = 0.8, arquivo = "pancada.ogg", alcance = 80 },
	batida = { id = "", reserva = ESTRONDO, volume = 0.35, pitch = 1.6, arquivo = "pancada.ogg", alcance = 90 },
	vidro = { id = "", reserva = R .. "flashbulb.wav", volume = 0.6, pitch = 0.9, arquivo = "vidro.ogg", alcance = 90 },
	faisca = { id = "", reserva = R .. "flashbulb.wav", volume = 0.35, pitch = 1.9, alcance = 60 },
	agua = { id = "", reserva = R .. "impact_water.mp3", volume = 0.4, pitch = 1.3, alcance = 60 },
	galinha = { id = "", reserva = R .. "short spring sound.wav", volume = 0.35, pitch = 2.2, arquivo = "galinha.ogg", alcance = 80 },
	raiva = { id = "", reserva = R .. "uuhhh.mp3", volume = 0.22, pitch = 0.65, alcance = 60 },
	coracao = { id = "", reserva = PING, volume = 0.12, pitch = 2.7, alcance = 50 },
	melanciaBate = { id = "", reserva = ESTRONDO, volume = 0.7, pitch = 0.65, arquivo = "pancada.ogg", alcance = 160 },
	melanciaQuebra = { id = "", reserva = R .. "splat.wav", volume = 0.9, pitch = 0.6, arquivo = "melancia.ogg", alcance = 160 },
	-- loja
	telefone = { id = "", reserva = PING, volume = 0.4, pitch = 2.2, arquivo = "telefone.ogg", alcance = 110 },
	porta = { id = "", reserva = PING, volume = 0.14, pitch = 1.1, arquivo = "porta.ogg", alcance = 60, grupo = "Ambiente" },
	buzina = { id = "", reserva = R .. "bass.wav", volume = 0.8, pitch = 1.2, arquivo = "buzina.ogg", alcance = 200 },
	alarme = { id = "", reserva = PING, volume = 0.45, pitch = 0.8, arquivo = "sirene.ogg", alcance = 160 },
	forno = { id = "", reserva = PING, volume = 0.45, pitch = 1.9, arquivo = "forno.ogg", alcance = 100 },
	apagao = { id = "", reserva = R .. "bass.wav", volume = 0.7, pitch = 0.6, arquivo = "apagao.ogg" },
	energia = { id = "", reserva = R .. "SWITCH3.wav", volume = 0.7, pitch = 0.7, arquivo = "energia.ogg" },
	rangido = { id = "", reserva = R .. "short spring sound.wav", volume = 0.07, pitch = 2.6, arquivo = "rangido.ogg", alcance = 45, grupo = "Ambiente" },
	-- comemorações e menus
	conquista = { id = "", reserva = FESTA, volume = 0.5, pitch = 1, arquivo = "conquista.ogg" },
	nivel = { id = "", reserva = FESTA, volume = 0.6, pitch = 0.85, arquivo = "conquista.ogg" },
	estrela = { id = "", reserva = FESTA, volume = 0.4, pitch = 1.7, arquivo = "estrela.ogg" },
	compra = { id = "", reserva = R .. "SWITCH3.wav", volume = 0.5, pitch = 1.1, arquivo = "gaveta.ogg" },
	clique = { id = "", reserva = R .. "clickfast.wav", volume = 0.3, pitch = 1.2, arquivo = "ploc.ogg" },
	abrir = { id = "", reserva = R .. "unsheath.wav", volume = 0.2, pitch = 1.5, arquivo = "arremesso.ogg" },
	contagem = { id = "", reserva = R .. "clickfast.wav", volume = 0.5, pitch = 0.8, arquivo = "ploc.ogg" },
	-- sem reserva: só tocam depois do envio
	ambiente = { id = "", volume = 0.12, pitch = 1, arquivo = "ambiente.ogg", grupo = "Ambiente", loop = true },
	musica = { id = "", volume = 0.32, pitch = 1, arquivo = "musica.ogg", grupo = "Musica", loop = true },
	musicaRapida = { id = "", volume = 0.36, pitch = 1, arquivo = "musica_rapida.ogg", grupo = "Musica", loop = true },
}
return M
