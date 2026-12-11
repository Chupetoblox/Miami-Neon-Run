--!strict
-- Aserciones mínimas para los specs que corren con Lune.

export type Suite = { [string]: () -> () }

local harness = {}

local function describe(value: unknown): string
	return if type(value) == "string" then `"{value}"` else tostring(value)
end

function harness.equal(actual: unknown, expected: unknown)
	if actual ~= expected then
		error(`expected {describe(expected)}, got {describe(actual)}`, 2)
	end
end

function harness.near(actual: number, expected: number)
	if math.abs(actual - expected) > 1e-6 then
		error(`expected about {expected}, got {actual}`, 2)
	end
end

function harness.truthy(value: unknown)
	if not value then
		error(`expected a truthy value, got {describe(value)}`, 2)
	end
end

return harness
