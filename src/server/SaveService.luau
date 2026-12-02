-- The server's side of the saves (issue #111; docs/DECISIONS.md A1). The client keeps the game's
-- files in memory (src/client/Platform/SaveStore.luau) and sends every change here; this keeps a
-- copy per player and writes it to a DataStore, one key per player per file group
-- (src/shared/Platform/SaveFormat.luau): at once when the game saved a game.dat (the
-- InterlevelScene and pause saves), otherwise at least every AUTOSAVE seconds while something
-- changed, and when the player leaves or the server shuts down (init.server.luau calls release and
-- closeAll).
--
-- Nothing from the client is trusted blindly: a path must be one the game writes, a piece at most
-- SaveFormat.PIECE, a file at most MAX_FILE, a group at most MAX_GROUP; anything else is refused.
-- A group that could not be read is never written in that session, so a DataStore outage cannot
-- wipe a save. DataStore calls are retried RETRIES times with a doubling wait.
--
-- Runs in Lune with a fake DataStore (tests/spec/saves.spec.luau): the store, codec, wait, clock
-- and log are given to new(). A store is any object with GetAsync(key), SetAsync(key, value,
-- userIds) and RemoveAsync(key); without one the copies stay in memory (Studio without API access).
--
-- A group's record, in the key "p<userId>/<group>":
--   { v = 1, codec = "raw" | <codec name>, gen = <generation>, n = <chunks>, len = <text length>,
--     data = <first chunk> }
-- and its other chunks in "p<userId>/<group>/<gen>/<i>" for i = 2..n.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local SaveFormat = require(
	if typeof(Shared) == "Instance"
		then Shared:WaitForChild("Platform"):WaitForChild("SaveFormat")
		else Shared.Platform.SaveFormat
) :: any

local SaveService = {}
SaveService.__index = SaveService

SaveService.RETRIES = 5
-- the DataStore allows one write to a key every 6 seconds
SaveService.COOLDOWN = 6
SaveService.AUTOSAVE = 60
-- files a client may be sending at once
SaveService.MAX_INCOMING = 16

-- ---------- a DataStore in memory ----------

local MemoryDataStore = {}
MemoryDataStore.__index = MemoryDataStore
SaveService.MemoryDataStore = MemoryDataStore

function MemoryDataStore.new(): any
	return setmetatable({ values = {} }, MemoryDataStore)
end

function MemoryDataStore:GetAsync(key: string): any
	return self.values[key]
end

function MemoryDataStore:SetAsync(key: string, value: any, _userIds: any?)
	self.values[key] = value
end

function MemoryDataStore:RemoveAsync(key: string)
	self.values[key] = nil
end

-- ---------- the service ----------

-- new({ store?, codec?, wait?, clock?, log?, retries? })
function SaveService.new(opts: any): any
	local self = setmetatable({}, SaveService)
	self.persistent = opts.store ~= nil
	self.store = opts.store or MemoryDataStore.new()
	self.codec = opts.codec
	self.wait = opts.wait or function(_s: number) end
	self.clock = opts.clock or os.clock
	self.log = opts.log or print
	self.retries = opts.retries or SaveService.RETRIES
	self.sessions = {} :: { [number]: any }
	-- releases still writing, per player: a load of the same player waits for them
	self.releasing = {} :: { [number]: number }
	if not self.persistent then
		self.log("[saves] no DataStore: saves are kept in memory and lost when the server closes")
	end
	return self
end

-- Opens the DataStore through getStore(), or returns nil when there is none to use: Studio without
-- API access (the probe read is refused), or a place that cannot reach DataStores at all.
function SaveService.openStore(getStore: () -> any, log: (string) -> ()): any
	local ok, store = pcall(getStore)
	if not ok then
		log("[saves] DataStores unavailable (" .. tostring(store) .. ")")
		return nil
	end
	local probed, err = pcall(function()
		return store:GetAsync("probe")
	end)
	if not probed then
		local text = tostring(err)
		if string.find(text, "403", 1, true) or string.find(text, "Studio", 1, true) then
			log("[saves] no API access in Studio (" .. text .. ")")
			return nil
		end
		-- anything else may pass: the store is used and its calls retried
		log("[saves] the DataStore probe failed, using it anyway: " .. text)
	end
	return store
end

-- runs fn up to `retries` times; returns ok and fn's result
function SaveService:retry(what: string, fn: () -> any): (boolean, any)
	local delay = 1
	for attempt = 1, self.retries do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		self.log(string.format("[saves] %s failed (try %d of %d): %s", what, attempt, self.retries, tostring(result)))
		if attempt < self.retries then
			self.wait(delay)
			delay *= 2
		end
	end
	return false, nil
end

local function mainKey(userId: number, group: string): string
	return "p" .. userId .. "/" .. group
end

local function chunkKey(userId: number, group: string, gen: number, i: number): string
	return "p" .. userId .. "/" .. group .. "/" .. gen .. "/" .. i
end

local function validRecord(r: any): boolean
	return type(r) == "table"
		and r.v == 1
		and type(r.codec) == "string"
		and type(r.gen) == "number"
		and type(r.n) == "number"
		and r.n >= 1
		and r.n == math.floor(r.n)
		and type(r.len) == "number"
		and type(r.data) == "string"
end

-- Reads one group. Returns its files, generation and chunk count, or nil when it could not be read.
function SaveService:readGroup(userId: number, group: string): (any, number, number)
	local store = self.store
	local ok, record = self:retry("reading " .. mainKey(userId, group), function()
		return store:GetAsync(mainKey(userId, group))
	end)
	if not ok then
		return nil, 0, 0
	end
	if record == nil then
		return {}, 0, 0
	end
	if not validRecord(record) then
		self.log("[saves] " .. mainKey(userId, group) .. " is not a save record")
		return nil, 0, 0
	end
	local parts = { record.data }
	for i = 2, record.n do
		local key = chunkKey(userId, group, record.gen, i)
		local got, chunk = self:retry("reading " .. key, function()
			return store:GetAsync(key)
		end)
		if not got or type(chunk) ~= "string" then
			self.log("[saves] chunk " .. key .. " is missing")
			return nil, 0, 0
		end
		parts[i] = chunk
	end
	local text = table.concat(parts)
	if #text ~= record.len then
		self.log(
			"[saves] " .. mainKey(userId, group) .. " has " .. #text .. " characters, its record says " .. record.len
		)
		return nil, 0, 0
	end
	local decoded, files = pcall(SaveFormat.decode, text, record.codec, self.codec)
	if not decoded then
		self.log("[saves] " .. mainKey(userId, group) .. " cannot be decoded: " .. tostring(files))
		return nil, 0, 0
	end
	return files, record.gen, record.n
end

-- Loads a player's groups (PlayerAdded). Requests wait for it.
function SaveService:load(userId: number)
	local session = {
		userId = userId,
		loaded = false,
		files = {},
		gen = {},
		chunks = {},
		broken = {},
		dirty = {},
		since = {},
		lastWrite = {},
		commit = false,
		writing = false,
		incoming = {},
	}
	self.sessions[userId] = session
	-- a player who left and came back to this server: what the release still writes is read
	while self.releasing[userId] ~= nil do
		self.wait(0.1)
	end
	for _, group in SaveFormat.groups() do
		local files, gen, n = self:readGroup(userId, group)
		if files == nil then
			-- never written over in this session: what is stored stays as it is
			session.broken[group] = true
			session.files[group] = {}
			self.log("[saves] " .. mainKey(userId, group) .. " could not be read: it will not be saved this session")
		else
			session.files[group] = files
			session.gen[group] = gen
			session.chunks[group] = n
		end
	end
	session.loaded = true
end

-- Writes one group. Returns whether it was written.
function SaveService:writeGroup(session: any, group: string): boolean
	if session.broken[group] then
		session.dirty[group] = nil
		return false
	end
	local userId = session.userId
	local store = self.store
	local text, codecName = SaveFormat.encode(session.files[group], self.codec)
	local chunks = SaveFormat.split(text)
	local oldGen, oldN = session.gen[group] or 0, session.chunks[group] or 0
	local gen = oldGen + 1
	-- the dirty mark goes first: a change that comes in while this writes is written next time
	session.dirty[group] = nil
	session.since[group] = nil
	for i = 2, #chunks do
		local key = chunkKey(userId, group, gen, i)
		local ok = self:retry("writing " .. key, function()
			store:SetAsync(key, chunks[i], { userId })
		end)
		if not ok then
			session.dirty[group] = true
			session.since[group] = self.clock()
			return false
		end
	end
	local record = { v = 1, codec = codecName, gen = gen, n = #chunks, len = #text, data = chunks[1] }
	local ok = self:retry("writing " .. mainKey(userId, group), function()
		store:SetAsync(mainKey(userId, group), record, { userId })
	end)
	session.lastWrite[group] = self.clock()
	if not ok then
		session.dirty[group] = true
		session.since[group] = self.clock()
		return false
	end
	session.gen[group] = gen
	session.chunks[group] = #chunks
	-- the old generation's chunks are no longer read
	for i = 2, oldN do
		local key = chunkKey(userId, group, oldGen, i)
		pcall(function()
			store:RemoveAsync(key)
		end)
	end
	return true
end

-- Writes what is due: every dirty group when `all` (leaving), else the groups a commit asked for or
-- that changed AUTOSAVE seconds ago, each once its key's COOLDOWN has passed.
function SaveService:flush(session: any, all: boolean)
	if session.writing or not session.loaded then
		return
	end
	session.writing = true
	local now = self.clock()
	local commit = session.commit
	session.commit = false
	local ok, err = pcall(function()
		for _, group in SaveFormat.groups() do
			if not session.dirty[group] then
				continue
			end
			local due = all or commit or now - (session.since[group] or now) >= SaveService.AUTOSAVE
			if not due then
				continue
			end
			local wait = SaveService.COOLDOWN - (now - (session.lastWrite[group] or -math.huge))
			if wait > 0 then
				if not all then
					-- a commit that has to wait is kept for the next tick
					session.commit = session.commit or commit
					continue
				end
				self.wait(wait)
			end
			if not self:writeGroup(session, group) and commit then
				-- a save the game asked for is tried again on the next tick
				session.commit = true
			end
		end
	end)
	session.writing = false
	if not ok then
		self.log("[saves] writing failed: " .. tostring(err))
	end
end

-- Called every second or so (init.server.luau): writes what is due for every player.
function SaveService:tick()
	for _, session in self.sessions do
		self:flush(session, false)
	end
end

-- PlayerRemoving: writes everything that changed, then forgets the player. It yields (a write in
-- progress, the cooldown, retries); a load of the same player in that time waits for it, and the
-- session it made is kept.
function SaveService:release(userId: number)
	local session = self.sessions[userId]
	if session == nil then
		return
	end
	self.releasing[userId] = (self.releasing[userId] or 0) + 1
	local ok, err = pcall(function()
		while session.writing do
			self.wait(0.1)
		end
		self:flush(session, true)
	end)
	if self.sessions[userId] == session then
		self.sessions[userId] = nil
	end
	local left = self.releasing[userId] - 1
	self.releasing[userId] = if left > 0 then left else nil
	if not ok then
		self.log("[saves] releasing " .. userId .. " failed: " .. tostring(err))
	end
end

-- BindToClose: writes everything for every player still here (init.server.luau runs these side by
-- side, as the server gives BindToClose 30 seconds).
function SaveService:closeAll(spawn: ((() -> ()) -> ())?)
	local run = spawn or function(f: () -> ())
		f()
	end
	for userId in self.sessions do
		run(function()
			self:release(userId)
		end)
	end
	-- and the releases of players who left just before
	while next(self.releasing) ~= nil do
		self.wait(0.1)
	end
end

-- ---------- requests from the client ----------

local function refuse(why: string): any
	return { ok = false, err = why }
end

-- handle(userId, request): a request of the save remote (src/client/Platform/SaveStore.luau):
--   { op = "list" }                         -> { ok, persistent, files = { [path] = size } }
--   { op = "read", path, from, count }      -> { ok, data }: count bytes from byte `from` (1-based)
--   { op = "put", path, data, part, last, commit? }
--       data is a piece of the file (string, at most PIECE), part counts from 1, last ends the file;
--       data = false deletes the file. commit asks for the groups to be written now.
--   { op = "flush" }                        -> asks for the dirty groups to be written now
function SaveService:handle(userId: number, request: any): any
	if type(request) ~= "table" then
		return refuse("bad request")
	end
	-- a request may come before PlayerAdded made the session: it waits up to ten seconds for it
	local session = self.sessions[userId]
	local tries = 0
	while (session == nil and tries < 100) or (session ~= nil and not session.loaded) do
		self.wait(0.1)
		tries += 1
		session = self.sessions[userId]
	end
	if session == nil then
		return refuse("no session")
	end
	local op = request.op
	if op == "list" then
		local sizes = {}
		for _, files in session.files do
			for path, data in files do
				sizes[path] = #data
			end
		end
		return { ok = true, persistent = self.persistent, files = sizes }
	elseif op == "read" then
		local group = SaveFormat.groupOf(request.path)
		local from, count = request.from, request.count
		if group == nil or type(from) ~= "number" or type(count) ~= "number" or count > SaveFormat.PIECE then
			return refuse("bad read")
		end
		local data = session.files[group][request.path]
		if data == nil then
			return refuse("no such file")
		end
		return { ok = true, data = string.sub(data, from, from + count - 1) }
	elseif op == "put" then
		return self:put(session, request)
	elseif op == "flush" then
		session.commit = true
		return { ok = true }
	end
	return refuse("unknown op")
end

function SaveService:put(session: any, request: any): any
	local path, data, part = request.path, request.data, request.part
	local group = SaveFormat.groupOf(path)
	if group == nil then
		return refuse("bad path")
	end
	if type(part) ~= "number" or part < 1 or part ~= math.floor(part) or type(request.last) ~= "boolean" then
		return refuse("bad part")
	end
	local files = session.files[group]
	if data == false then
		if part ~= 1 or not request.last then
			return refuse("bad delete")
		end
		session.incoming[path] = nil
		files[path] = nil
	else
		if type(data) ~= "string" or #data > SaveFormat.PIECE then
			return refuse("bad piece")
		end
		local pieces = session.incoming[path]
		if part == 1 then
			local count = 0
			for _ in session.incoming do
				count += 1
			end
			if pieces == nil and count >= SaveService.MAX_INCOMING then
				return refuse("too many files at once")
			end
			pieces = { size = 0 }
			session.incoming[path] = pieces
		elseif pieces == nil or #pieces ~= part - 1 then
			session.incoming[path] = nil
			return refuse("piece out of order")
		end
		pieces.size += #data
		if pieces.size > SaveFormat.MAX_FILE then
			session.incoming[path] = nil
			return refuse("file too large")
		end
		table.insert(pieces, data)
		if not request.last then
			return { ok = true }
		end
		session.incoming[path] = nil
		local old = files[path]
		files[path] = table.concat(pieces)
		if SaveFormat.size(files) > SaveFormat.MAX_GROUP then
			files[path] = old
			return refuse("group too large")
		end
	end
	if not session.dirty[group] then
		session.dirty[group] = true
		session.since[group] = self.clock()
	end
	if request.commit == true then
		session.commit = true
	end
	return { ok = true }
end

return SaveService
