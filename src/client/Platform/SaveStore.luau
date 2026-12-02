-- The file store FileUtils writes the game's files to on Roblox (issue #111; docs/DECISIONS.md A1).
-- The original reads and writes files synchronously, so the client keeps every file in memory (a
-- FileUtils.MemoryStore, which has libGDX's semantics) and mirrors the changes to the server
-- (src/server/SaveService.luau), which keeps them in a DataStore:
--
-- - load() reads the player's files from the server before the game starts (it blocks).
-- - Every write, delete or rename marks the path; push() sends the marked files to the server, in
--   pieces of SaveFormat.PIECE, one request each, in the order they changed. The client calls it
--   after each frame from a thread of its own (it waits on the network), so the game never does.
-- - A write of a game.dat (Dungeon.saveGame: the InterlevelScene saves, the pauses and the
--   autosave, Lifecycle.luau) asks the server to write to the DataStore at once ("commit"); the
--   rest is written by the server's own schedule and when the player leaves.
--
-- A path the server would refuse (SaveFormat.groupOf is nil) stays on the client only. Without a
-- server (`remote` nil, or load() failing) the store is memory only, and says so in the log.
-- `remote(request)` sends one request and returns the response (RemoteFunction:InvokeServer on
-- Roblox; a function in the specs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local J: any = require(if typeof(Shared) == "Instance" then Shared:WaitForChild("J") else Shared.J)
local SaveFormat = require(
	if typeof(Shared) == "Instance"
		then Shared:WaitForChild("Platform"):WaitForChild("SaveFormat")
		else Shared.Platform.SaveFormat
) :: any

local SaveStore = {}
SaveStore.__index = SaveStore

-- new(remote?, log?)
function SaveStore.new(remote: ((any) -> any)?, log: ((string) -> ())?): any
	local self = setmetatable({}, SaveStore)
	self.inner = J.FileUtils.MemoryStore.new()
	self.remote = remote
	self.log = log or print
	self.persistent = false
	-- the paths changed since the last push, in order, and whether a game.dat was among them
	self.changed = {} :: { string }
	self.marked = {} :: { [string]: boolean }
	self.commit = false
	self.pushing = false
	-- game.dat files written so far: Lifecycle (the autosave) counts the game's own saves by it
	self.gameSaves = 0
	return self
end

-- Reads every file the server keeps for this player. Returns whether it could.
function SaveStore:load(): boolean
	local remote = self.remote
	if remote == nil then
		self.log("[saves] no save server: files are kept in memory only")
		return false
	end
	local ok, err = pcall(function()
		local list = remote({ op = "list" })
		if type(list) ~= "table" or not list.ok then
			error("list refused: " .. tostring(list and list.err))
		end
		local paths = {}
		for path in list.files do
			table.insert(paths, path)
		end
		table.sort(paths)
		for _, path in paths do
			local size = list.files[path]
			local parts = {}
			local from = 1
			while from <= size do
				local count = math.min(SaveFormat.PIECE, size - from + 1)
				local r = remote({ op = "read", path = path, from = from, count = count })
				if type(r) ~= "table" or not r.ok or type(r.data) ~= "string" or #r.data ~= count then
					error("reading " .. path .. " failed: " .. tostring(r and r.err))
				end
				table.insert(parts, r.data)
				from += count
			end
			self.inner:write(path, table.concat(parts))
		end
		self.persistent = list.persistent == true
	end)
	if not ok then
		self.log("[saves] loading failed, files are kept in memory only: " .. tostring(err))
		self.remote = nil
		self.inner = J.FileUtils.MemoryStore.new()
		return false
	end
	if not self.persistent then
		self.log("[saves] the server keeps files in memory only (no DataStore)")
	end
	return true
end

function SaveStore:mark(path: string)
	if SaveFormat.groupOf(path) == nil then
		return
	end
	if not self.marked[path] then
		self.marked[path] = true
		table.insert(self.changed, path)
	end
	if string.match(path, "^game%d+/game%.dat$") then
		self.commit = true
		self.gameSaves += 1
	end
end

-- ---------- the store FileUtils uses (FileUtils.MemoryStore's methods) ----------

function SaveStore:exists(path: string): boolean
	return self.inner:exists(path)
end

function SaveStore:isDirectory(path: string): boolean
	return self.inner:isDirectory(path)
end

function SaveStore:read(path: string): string?
	return self.inner:read(path)
end

function SaveStore:write(path: string, data: string)
	self.inner:write(path, data)
	self:mark(path)
end

function SaveStore:delete(path: string): boolean
	local isFile = self.inner:exists(path) and not self.inner:isDirectory(path)
	local done = self.inner:delete(path)
	if done and isFile then
		self:mark(path)
	end
	return done
end

function SaveStore:list(path: string): { string }
	return self.inner:list(path)
end

function SaveStore:rename(from: string, to: string): boolean
	local done = self.inner:rename(from, to)
	if done then
		self:mark(from)
		self:mark(to)
	end
	return done
end

function SaveStore:lastModified(path: string): number
	return self.inner:lastModified(path)
end

-- ---------- pushing ----------

function SaveStore:isDirty(): boolean
	return #self.changed > 0
end

-- Sends the changed files to the server. Returns whether everything was sent; what was not stays
-- marked and goes with the next push.
function SaveStore:push(): boolean
	local remote = self.remote
	if remote == nil or self.pushing or #self.changed == 0 then
		return remote ~= nil
	end
	self.pushing = true
	local changed, commit = self.changed, self.commit
	self.changed, self.marked, self.commit = {}, {}, false
	local sent = 0
	local ok, err = pcall(function()
		for k, path in changed do
			local data = self.inner:read(path)
			local last = k == #changed
			if data == nil then
				local r =
					remote({ op = "put", path = path, data = false, part = 1, last = true, commit = last and commit })
				if type(r) ~= "table" or not r.ok then
					error("deleting " .. path .. ": " .. tostring(r and r.err))
				end
			else
				local part, from = 1, 1
				repeat
					local piece = string.sub(data, from, from + SaveFormat.PIECE - 1)
					from += SaveFormat.PIECE
					local final = from > #data
					local r = remote({
						op = "put",
						path = path,
						data = piece,
						part = part,
						last = final,
						commit = final and last and commit,
					})
					if type(r) ~= "table" or not r.ok then
						error("sending " .. path .. ": " .. tostring(r and r.err))
					end
					part += 1
				until final
			end
			sent = k
		end
	end)
	self.pushing = false
	if not ok then
		self.log("[saves] " .. tostring(err))
		-- what was not sent goes again, before anything changed since
		local again, marked = {}, {}
		for k = sent + 1, #changed do
			table.insert(again, changed[k])
			marked[changed[k]] = true
		end
		for _, path in self.changed do
			if not marked[path] then
				table.insert(again, path)
				marked[path] = true
			end
		end
		self.changed, self.marked = again, marked
		self.commit = self.commit or commit
		return false
	end
	return true
end

return SaveStore
