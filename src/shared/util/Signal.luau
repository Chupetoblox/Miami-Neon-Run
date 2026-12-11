--!strict
-- Señal mínima tipada para comunicar módulos del mismo lado (sin red).

export type Signal<T> = {
	connect: (listener: (value: T) -> ()) -> () -> (),
	fire: (value: T) -> (),
}

local function new<T>(): Signal<T>
	local listeners: { [number]: (value: T) -> () } = {}
	local nextId = 0

	local function connect(listener: (value: T) -> ()): () -> ()
		nextId += 1
		local id = nextId
		listeners[id] = listener
		return function()
			listeners[id] = nil
		end
	end

	local function fire(value: T)
		-- Copia para tolerar desconexiones durante el disparo.
		for _, listener in table.clone(listeners) do
			listener(value)
		end
	end

	return { connect = connect, fire = fire }
end

return { new = new }
