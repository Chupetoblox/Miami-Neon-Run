--!strict
--[[
	Posiciones de los patrulleros en 7 bytes cada uno:
	u16 id (14 bits) + tipo (2 bits), i16 x, i16 z, u8 orientación.
	Se parte en paquetes porque UnreliableRemoteEvent admite menos de 1 KB.
]]

export type Entry = { id: number, kind: string, x: number, z: number, heading: number }

local Snapshot = {}

local KINDS = { "patrol", "interceptor", "blocker", "swat" }
local KIND_INDEX: { [string]: number } = {}
for index, name in KINDS do
	KIND_INDEX[name] = index - 1
end

local ENTRY_BYTES = 7
local SCALE = 32
Snapshot.perPacket = 120

local function write(target: buffer, offset: number, entry: Entry)
	buffer.writeu16(target, offset, entry.id % 16384 + KIND_INDEX[entry.kind] * 16384)
	buffer.writei16(
		target,
		offset + 2,
		math.clamp(math.floor(entry.x * SCALE + 0.5), -32768, 32767)
	)
	buffer.writei16(
		target,
		offset + 4,
		math.clamp(math.floor(entry.z * SCALE + 0.5), -32768, 32767)
	)
	local turn = (entry.heading % (math.pi * 2)) / (math.pi * 2)
	buffer.writeu8(target, offset + 6, math.floor(turn * 256 + 0.5) % 256)
end

function Snapshot.encode(entries: { Entry }): { buffer }
	local packets = {}
	local first = 1
	while first <= #entries do
		local last = math.min(first + Snapshot.perPacket - 1, #entries)
		local packet = buffer.create((last - first + 1) * ENTRY_BYTES)
		for index = first, last do
			write(packet, (index - first) * ENTRY_BYTES, entries[index])
		end
		table.insert(packets, packet)
		first = last + 1
	end
	return packets
end

function Snapshot.decode(packet: buffer): { Entry }
	local entries = {}
	for offset = 0, buffer.len(packet) - ENTRY_BYTES, ENTRY_BYTES do
		local head = buffer.readu16(packet, offset)
		table.insert(entries, {
			id = head % 16384,
			kind = KINDS[head // 16384 + 1],
			x = buffer.readi16(packet, offset + 2) / SCALE,
			z = buffer.readi16(packet, offset + 4) / SCALE,
			heading = buffer.readu8(packet, offset + 6) / 256 * math.pi * 2,
		})
	end
	return entries
end

return Snapshot
