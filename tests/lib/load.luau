-- Loads the game's modules in Lune as Roblox would: each module gets a `script` whose Parent chain
-- walks the folders on disk, so `require(script.Parent.Grid)` works the same here as in the place.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local TASK = require("@lune/task")
local roblox = require("@lune/roblox")
local COLOR3 = roblox.Color3
local FAKE_GAME

local cache: { [string]: any } = {}
local nodeOf: { [string]: any } = {}
local load

-- The folders under src as plain tables, built up front (Lune's file calls may not run inside a
-- metamethod).
local function build(path: string, parent)
	local n = { __path = path, __file = false, Parent = parent, Name = string.match(path, "([^/]+)$") }
	nodeOf[path] = n
	for _, entry in fs.readDir(path) do
		local p = path .. "/" .. entry
		if fs.isDir(p) then
			n[entry] = build(p, n)
		elseif string.sub(entry, -5) == ".luau" then
			local name = string.sub(entry, 1, -6)
			-- sources are read now: J loads modules inside a metamethod, where Lune cannot read files;
			-- the languages under src/lang (19 MB) are read when required, never through J
			local lazy = string.sub(p, 1, 9) == "src/lang/"
			local f =
				{ __path = p, __file = true, Parent = n, Name = name, __src = if lazy then nil else fs.readFile(p) }
			nodeOf[p] = f
			n[name] = f
		end
	end
	return n
end
local srcRoot = build("src", nil)
local function node(path: string, _isFile: boolean)
	return nodeOf[path] or error("no node " .. path)
end
local _ = srcRoot

load = function(path: string)
	if cache[path] ~= nil then
		return cache[path]
	end
	local n = nodeOf[path]
	local src = if n and rawget(n, "__src") then rawget(n, "__src") else fs.readFile(path)
	local chunk = luau.load(src, {
		debugName = path,
		environment = {
			game = FAKE_GAME,
			task = TASK,
			Color3 = COLOR3,
			script = node(path, true),
			require = function(target)
				if type(target) == "table" and rawget(target, "__path") then
					local p = rawget(target, "__path")
					if not rawget(target, "__file") then
						p ..= "/init.luau"
					end
					return load(p)
				end
				return require(target)
			end,
		},
	})
	local result = chunk()
	cache[path] = result
	return result
end

-- ReplicatedStorage:WaitForChild("Shared") is the shared folder on disk.
FAKE_GAME = {
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return {
				WaitForChild = function(_, child)
					assert(child == "Shared", "only Shared is mapped")
					return node("src/shared", false)
				end,
			}
		end
		return {}
	end,
}

return {
	shared = function(name: string)
		return load("src/shared/" .. name .. ".luau")
	end,
	client = function(name: string)
		return load("src/client/" .. name .. ".luau")
	end,
	server = function(name: string)
		return load("src/server/" .. name .. ".luau")
	end,
	-- a language's bundles (src/lang/<code>), as Messages.addFiles takes them
	lang = function(code: string): { [string]: { { [string]: string } } }
		local index = load("src/lang/" .. code .. "/files.luau")
		local out = {}
		for path, names in index do
			local parts = {}
			for i, name in names do
				parts[i] = load("src/lang/" .. code .. "/" .. name .. ".luau")
			end
			out[path] = parts
		end
		return out
	end,
	langs = function(): { string }
		local out = {}
		for _, entry in fs.readDir("src/lang") do
			if fs.isDir("src/lang/" .. entry) then
				table.insert(out, entry)
			end
		end
		table.sort(out)
		return out
	end,
}
