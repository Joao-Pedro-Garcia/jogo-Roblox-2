-- O que o jogador carrega viaja num atributo de texto: "" | "caixa:arroz:6" | "item:leite" | "esfregao" | "galinha"
export type Carga = { tipo: string, produto: string?, qtd: number? }
local M = {}
function M.texto(c: Carga?): string
	if not c then
		return ""
	end
	if c.tipo == "caixa" then
		return `caixa:{c.produto}:{c.qtd}`
	elseif c.tipo == "item" then
		return `item:{c.produto}`
	end
	return c.tipo
end
function M.ler(s: any): Carga?
	if type(s) ~= "string" or s == "" then
		return nil
	end
	local p = string.split(s, ":")
	return { tipo = p[1], produto = p[2], qtd = tonumber(p[3]) }
end
return M
