-- Tabela compartilhada: Contexto.Economia, Contexto.Rodada, ... preenchida por Main antes de iniciar().
-- Evita dependência circular entre serviços. Acesse sempre dentro de funções, nunca no topo do módulo.
return {} :: { [string]: any }
