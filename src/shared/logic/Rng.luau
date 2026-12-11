--!strict
-- Generador determinista (Park-Miller): da la misma secuencia en server, cliente y tests.

export type Rng = {
	number: () -> number,
	range: (minimum: number, maximum: number) -> number,
	int: (minimum: number, maximum: number) -> number,
}

local MODULUS = 2147483647
local MULTIPLIER = 16807

local function new(seed: number): Rng
	local state = math.floor(math.abs(seed)) % (MODULUS - 1) + 1

	local function number(): number
		state = (state * MULTIPLIER) % MODULUS
		return (state - 1) / (MODULUS - 1)
	end

	local function range(minimum: number, maximum: number): number
		return minimum + number() * (maximum - minimum)
	end

	local function int(minimum: number, maximum: number): number
		return minimum + math.floor(number() * (maximum - minimum + 1))
	end

	-- Las primeras salidas de semillas chicas están correlacionadas.
	for _ = 1, 3 do
		number()
	end

	return { number = number, range = range, int = int }
end

return { new = new }
