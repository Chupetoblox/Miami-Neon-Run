--!strict
-- Validadores de argumentos que llegan desde el cliente.

local Guard = {}

-- Devuelve el string solo si es corto y no vacío.
function Guard.shortString(value: unknown, maxLength: number): string?
	if type(value) ~= "string" or #value == 0 or #value > maxLength then
		return nil
	end
	return value
end

-- Entero finito dentro del rango (descarta NaN e infinito).
function Guard.integer(value: unknown, minimum: number, maximum: number): number?
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 then
		return nil
	end
	if value < minimum or value > maximum then
		return nil
	end
	return value
end

return Guard
