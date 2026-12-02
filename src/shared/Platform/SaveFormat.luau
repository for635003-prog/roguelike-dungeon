-- How the game's files are kept on Roblox (issue #111; docs/DECISIONS.md A1: the game runs on the
-- client, the server keeps saves). Not a port of the original: the original writes files on the
-- device (FileUtils over libGDX); here the client keeps them in memory and the server stores them
-- in a DataStore. This module is what both sides agree on, and runs in Lune.
--
-- Files are grouped, one DataStore key per player per group, so one save writes one key:
--   settings   settings.xml (SPDSettings, libGDX's preferences file)
--   global     badges.dat, bones.dat, rankings.dat, keybinds.dat, journal.dat, hall.dat
--   gameN      everything under gameN/ (game.dat, depthD.dat, depthD-branchB.dat), N = 1..MAX_SLOTS
-- Any other path is refused, on both sides; ".spdtmp" (FileUtils' temp file) is allowed after
-- every name.
--
-- A group is stored as one string: its files packed (pack), optionally compressed by the server,
-- in base64 (so it is ASCII, and any cut is a valid DataStore string), split into chunks under
-- the DataStore's 4 MB value limit. The first chunk sits in the group's key with the record's
-- fields; the others in keys named after a generation number, so a write that fails half-way
-- never mixes old and new chunks (see src/server/SaveService.luau).

local SaveFormat = {}

-- GamesInProgress.MAX_SLOTS: HeroClass.values().length in v4.0.3
SaveFormat.MAX_SLOTS = 6

-- The DataStore's limit for a value is 4,194,304 characters; a chunk stays under 4,000,000 to leave
-- room for the record's other fields and the JSON around them.
SaveFormat.CHUNK = 4000000
-- No file of the original comes near this; a game folder holds 26 floors at most.
SaveFormat.MAX_FILE = 4 * 1024 * 1024
SaveFormat.MAX_GROUP = 24 * 1024 * 1024
-- The most a single request from the client carries (files are sent in pieces).
SaveFormat.PIECE = 128 * 1024

local GLOBAL: { [string]: boolean } = {
	["badges.dat"] = true,
	["bones.dat"] = true,
	["rankings.dat"] = true,
	["keybinds.dat"] = true,
	["journal.dat"] = true,
	["hall.dat"] = true,
}

-- The group a file belongs to, or nil when the path is not one the game writes.
function SaveFormat.groupOf(path: any): string?
	if type(path) ~= "string" or #path > 64 then
		return nil
	end
	local name = string.gsub(path, "%.spdtmp$", "")
	if name == "settings.xml" then
		return "settings"
	end
	if GLOBAL[name] then
		return "global"
	end
	local slot, file = string.match(name, "^game(%d+)/(.+)$")
	if slot == nil or string.sub(slot, 1, 1) == "0" then
		return nil
	end
	local n = tonumber(slot) :: number
	if n < 1 or n > SaveFormat.MAX_SLOTS then
		return nil
	end
	if
		file == "game.dat"
		or string.match(file, "^depth%d+%.dat$")
		or string.match(file, "^depth%d+%-branch%d+%.dat$")
	then
		return "game" .. n
	end
	return nil
end

-- Every group a player can have, in a fixed order.
function SaveFormat.groups(): { string }
	local list = { "settings", "global" }
	for i = 1, SaveFormat.MAX_SLOTS do
		table.insert(list, "game" .. i)
	end
	return list
end

-- ---------- packing ----------

local MAGIC = "RDS1\n"

-- pack(files): the files of a group as one string, by path in sorted order: for each,
-- "<path>\n<length>\n<bytes>"
function SaveFormat.pack(files: { [string]: string }): string
	local paths = {}
	for path in files do
		table.insert(paths, path)
	end
	table.sort(paths)
	local parts = { MAGIC }
	for _, path in paths do
		local data = files[path]
		table.insert(parts, path .. "\n" .. #data .. "\n")
		table.insert(parts, data)
	end
	return table.concat(parts)
end

-- unpack(s): the files pack() made; errors on anything else
function SaveFormat.unpack(s: string): { [string]: string }
	if string.sub(s, 1, #MAGIC) ~= MAGIC then
		error("SaveFormat: not a packed group", 2)
	end
	local files = {}
	local i = #MAGIC + 1
	while i <= #s do
		local path, len, rest = string.match(s, "^([^\n]+)\n(%d+)\n()", i)
		if path == nil then
			error("SaveFormat: broken packed group at " .. i, 2)
		end
		local n = tonumber(len) :: number
		local start = rest :: number
		if start + n - 1 > #s then
			error("SaveFormat: packed group cut short", 2)
		end
		files[path :: string] = string.sub(s, start, start + n - 1)
		i = start + n
	end
	return files
end

-- ---------- base64 ----------

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local ENC = buffer.create(64)
local DEC = buffer.create(256)
buffer.fill(DEC, 0, 255)
for i = 0, 63 do
	local c = string.byte(ALPHABET, i + 1)
	buffer.writeu8(ENC, i, c)
	buffer.writeu8(DEC, c, i)
end
local PAD = string.byte("=")

function SaveFormat.toBase64(s: string): string
	local src = buffer.fromstring(s)
	local n = #s
	local out = buffer.create(((n + 2) // 3) * 4)
	local o = 0
	local i = 0
	while i + 2 < n do
		local v = buffer.readu8(src, i) * 65536 + buffer.readu8(src, i + 1) * 256 + buffer.readu8(src, i + 2)
		buffer.writeu8(out, o, buffer.readu8(ENC, v // 262144))
		buffer.writeu8(out, o + 1, buffer.readu8(ENC, (v // 4096) % 64))
		buffer.writeu8(out, o + 2, buffer.readu8(ENC, (v // 64) % 64))
		buffer.writeu8(out, o + 3, buffer.readu8(ENC, v % 64))
		i += 3
		o += 4
	end
	local left = n - i
	if left > 0 then
		local v = buffer.readu8(src, i) * 65536 + (if left == 2 then buffer.readu8(src, i + 1) * 256 else 0)
		buffer.writeu8(out, o, buffer.readu8(ENC, v // 262144))
		buffer.writeu8(out, o + 1, buffer.readu8(ENC, (v // 4096) % 64))
		buffer.writeu8(out, o + 2, if left == 2 then buffer.readu8(ENC, (v // 64) % 64) else PAD)
		buffer.writeu8(out, o + 3, PAD)
	end
	return buffer.tostring(out)
end

function SaveFormat.fromBase64(s: string): string
	local n = #s
	if n % 4 ~= 0 then
		error("SaveFormat: base64 of a length that is not a multiple of 4", 2)
	end
	local src = buffer.fromstring(s)
	local pad = 0
	if n > 0 and buffer.readu8(src, n - 1) == PAD then
		pad += 1
		if buffer.readu8(src, n - 2) == PAD then
			pad += 1
		end
	end
	local out = buffer.create(n // 4 * 3 - pad)
	local o = 0
	for i = 0, n - 1, 4 do
		local v = 0
		for k = 0, 3 do
			local c = buffer.readu8(src, i + k)
			local d = if c == PAD and i + k >= n - pad then 0 else buffer.readu8(DEC, c)
			if d == 255 then
				error("SaveFormat: not base64", 2)
			end
			v = v * 64 + d
		end
		local bytes = if i + 4 >= n then 3 - pad else 3
		if bytes >= 1 then
			buffer.writeu8(out, o, v // 65536)
		end
		if bytes >= 2 then
			buffer.writeu8(out, o + 1, (v // 256) % 256)
		end
		if bytes >= 3 then
			buffer.writeu8(out, o + 2, v % 256)
		end
		o += bytes
	end
	return buffer.tostring(out)
end

-- ---------- a group as stored ----------

-- A codec compresses a packed group: { name: string, compress: (string) -> string,
-- decompress: (string) -> string }. The server uses Roblox's EncodingService when it has one;
-- without a codec (or when compressing fails) the group is stored as it is, as "raw".

-- encode(files, codec?): the group as base64 text, and the codec's name
function SaveFormat.encode(files: { [string]: string }, codec: any?): (string, string)
	local packed = SaveFormat.pack(files)
	if codec ~= nil then
		local ok, compressed = pcall(codec.compress, packed)
		if ok and type(compressed) == "string" then
			return SaveFormat.toBase64(compressed), codec.name
		end
	end
	return SaveFormat.toBase64(packed), "raw"
end

-- decode(text, codecName, codec?): the files encode() stored
function SaveFormat.decode(text: string, codecName: string, codec: any?): { [string]: string }
	local packed = SaveFormat.fromBase64(text)
	if codecName ~= "raw" then
		if codec == nil or codec.name ~= codecName then
			error("SaveFormat: stored with " .. tostring(codecName) .. ", which this server cannot read", 2)
		end
		packed = codec.decompress(packed)
	end
	return SaveFormat.unpack(packed)
end

-- split(text): the text in chunks of at most CHUNK characters (at least one, maybe empty)
function SaveFormat.split(text: string): { string }
	local chunks = {}
	local i = 1
	repeat
		table.insert(chunks, string.sub(text, i, i + SaveFormat.CHUNK - 1))
		i += SaveFormat.CHUNK
	until i > #text
	return chunks
end

-- The total size of a group's files.
function SaveFormat.size(files: { [string]: string }): number
	local n = 0
	for path, data in files do
		n += #path + #data
	end
	return n
end

return SaveFormat
