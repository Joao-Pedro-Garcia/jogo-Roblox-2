-- Sinal leve em Lua puro.
local Sinal = {}
Sinal.__index = Sinal
function Sinal.novo()
	return setmetatable({ _f = {} }, Sinal)
end
function Sinal:Connect(f)
	self._f[f] = true
	return function()
		self._f[f] = nil
	end
end
function Sinal:Fire(...)
	for f in table.clone(self._f) do
		task.spawn(f, ...)
	end
end
return Sinal
