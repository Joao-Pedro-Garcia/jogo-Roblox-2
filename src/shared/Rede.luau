-- Declaração única dos remotes. O servidor cria, o cliente espera.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local M = {}
-- cliente → servidor: { rajada, por segundo }
M.entrada = {
	Interagir = { 8, 8 }, -- (alvo: Instance, acaoId: string)
	Soltar = { 4, 3 }, -- (direcao: Vector3 unitário, forca: 0..1) forca 0 = largar no chão
	Caixa = { 10, 8 }, -- (acao: "bipar"|"produto"|"troco"|"sair", valor)
	Carrinho = { 4, 3 }, -- ("soltar"|"turbo")
	Votar = { 4, 2 }, -- (modoId)
	Loja = { 5, 3 }, -- ("comprar"|"equipar"|"melhoria"|"titulo", id)
	Pronto = { 2, 0.2 }, -- cliente carregou
	Tombo = { 3, 1 }, -- (motivo) o cliente caiu; só estatística e derrubar carga
}
-- servidor → cliente
M.saida = {
	"Aviso", -- { texto, sub?, cor? ("bom"|"ruim"|"caos"|"info"), dur?, som? }
	"Efeito", -- (nome, pos: Vector3?, dados: table?)
	"Ganho", -- (valor, motivo, pos?)
	"Perfil", -- perfil público completo do próprio jogador
	"Tarefas", -- { tarefas = {{id,icone,texto,pos,urgente,prog?}}, metas = {{texto,atual,alvo,feito}} , pedido? = {itens={{produto,feito}},fim,absurdo} }
	"EstadoCaixa", -- estado do minijogo do caixa ou nil para fechar
	"Resumo", -- resumo do turno
	"Empurrao", -- (velocidade: Vector3, duracao) derruba o jogador local
}
if RunService:IsServer() then
	function M.criar()
		local pasta = Instance.new("Folder")
		pasta.Name = "Remotes"
		for nome in M.entrada do
			local r = Instance.new("RemoteEvent")
			r.Name = nome
			r.Parent = pasta
		end
		for _, nome in M.saida do
			local r = Instance.new("RemoteEvent")
			r.Name = nome
			r.Parent = pasta
		end
		pasta.Parent = RS
	end
end
function M.remoto(nome: string): RemoteEvent
	return RS:WaitForChild("Remotes"):WaitForChild(nome) :: RemoteEvent
end
return M
