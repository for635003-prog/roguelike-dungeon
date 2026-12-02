-- The class loader of the port (docs/PORTING.md §3). `J.Name` loads, on first use, the module whose
-- file name is `Name` anywhere under src/shared, runs its static initializer (`__clinit`) once,
-- and caches it as a plain field, so later lookups cost one table read. Ported code reaches every
-- class through J instead of `require`, which is what keeps the original's mutual references from
-- becoming require cycles.

local Class = require(script.Parent.Class)

local J: any = {}

-- file name -> module, or false when two modules share the name (reach those with J.get)
local index: { [string]: any } = nil :: any
-- "spd/actors/buffs/Corrosion" -> module
local byPath: { [string]: any } = {}

-- the baked asset folder (src/shared/Assets): data modules, not classes. Only that folder is
-- skipped, so a class named Assets elsewhere (spd/Assets.luau) is found.
local function skipped(prefix: string, name: string): boolean
	return prefix == "" and name == "Assets"
end

local function isInstance(x: any): boolean
	return typeof(x) == "Instance"
end

local function scan(node: any, prefix: string)
	if isInstance(node) then
		for _, child in node:GetChildren() do
			if skipped(prefix, child.Name) then
				continue
			end
			if child:IsA("ModuleScript") then
				local name = child.Name
				byPath[prefix .. name] = child
				index[name] = if index[name] == nil then child else false
				-- a ModuleScript can hold children too (Rojo's init.luau folders)
				scan(child, prefix .. name .. "/")
			elseif child:IsA("Folder") then
				scan(child, prefix .. child.Name .. "/")
			end
		end
	else
		-- Lune: the test loader's tree of plain tables (tests/lib/load.luau)
		for name, child in node do
			if
				name == "Parent"
				or type(child) ~= "table"
				or rawget(child, "__path") == nil
				or skipped(prefix, name)
			then
				continue
			end
			if rawget(child, "__file") then
				byPath[prefix .. name] = child
				index[name] = if index[name] == nil then child else false
			else
				scan(child, prefix .. name .. "/")
			end
		end
	end
end

local function ensureIndex()
	if index then
		return
	end
	index = {}
	scan(script.Parent, "")
end

local loading: { [any]: boolean } = {}

-- Static initializers (`__clinit`) run as soon as their module has loaded, as Java initializes a
-- superclass before the subclass that loads it (SPDAction's statics use GameAction's). Java's
-- class literals load nothing, so a superclass's initializer may name subclasses that are still
-- loading (StandardRoom's room tables, asked for through SewerPipeRoom): when an initializer stops
-- on such a class, it runs again, from the start, after the outermost load has finished.
local depth = 0
local queue: { any } = {}
local flushing = false
local CYCLE = "is needed while it is still loading"

-- Runs v's initializer. Returns false when it stopped on a class that is still loading (it is
-- then put back, to run again).
local function runClinit(v: any): boolean
	local clinit = rawget(v, "__clinit")
	if not clinit then
		return true
	end
	v.__clinit = nil
	local ok, err = pcall(clinit)
	if ok then
		return true
	end
	if depth > 0 and string.find(tostring(err), CYCLE, 1, true) then
		v.__clinit = clinit
		return false
	end
	error(err, 0)
end

local function flush()
	if flushing then
		return
	end
	flushing = true
	local ok, err = pcall(function()
		local i = 1
		while i <= #queue do
			local v = queue[i]
			i += 1
			runClinit(v)
		end
	end)
	table.clear(queue)
	flushing = false
	if not ok then
		error(err, 0)
	end
end

local function load(mod: any, key: string): any
	if loading[mod] then
		error("J: " .. key .. " " .. CYCLE .. " (a top-level reference that is not the superclass)", 3)
	end
	loading[mod] = true
	depth += 1
	local ok, v = pcall(require, mod)
	depth -= 1
	loading[mod] = nil
	if not ok then
		-- a module that failed to load may be asked for again; its error is the one that matters
		error(v, 0)
	end
	if type(v) == "table" and not runClinit(v) and not table.find(queue, v) then
		table.insert(queue, v)
	end
	if depth == 0 then
		flush()
		rawset(J, key, v)
	end
	return v
end

-- A module by its path under src/shared without the extension, for names that are not unique.
function J.get(path: string): any
	ensureIndex()
	local cached = rawget(J, path)
	if cached ~= nil then
		return cached
	end
	local mod = byPath[path]
	if mod == nil then
		error("J: no module at " .. path, 2)
	end
	return load(mod, path)
end

-- Whether a class exists (for code that runs before a package it can use is ported).
function J.has(name: string): boolean
	ensureIndex()
	if rawget(J, name) ~= nil then
		return true
	end
	if string.find(name, "/", 1, true) then
		return byPath[name] ~= nil
	end
	return index[name] ~= nil and index[name] ~= false
end

-- ---- classes that may not be ported yet (docs/PORTING.md section 3) ----

-- A stand-in for an unported class: no object is an instance of it; a constant or nested class
-- read from it (a capitalised name) is a stand-in too, so comparisons with it are false, and any
-- other field reads nil.
local placeholders: { [string]: any } = {}
local placeholderMeta = {}
placeholderMeta.__index = function(p: any, k: any): any
	-- a nested class or a constant (Java names them with a capital: Type, CHEST, NONE) is a
	-- stand-in too; a static field (instance, depth) reads nil, as an unset field of a class that
	-- is not there yet would
	if type(k) ~= "string" or not string.find(k, "^%u") then
		return nil
	end
	local child = placeholders[p.__fullName .. "." .. k]
	if child == nil then
		child = setmetatable({
			__name = k,
			__fullName = p.__fullName .. "." .. k,
			__unported = true,
			__interfaces = {},
		}, placeholderMeta)
		placeholders[child.__fullName] = child
	end
	return child
end
local function placeholder(name: string): any
	local full = "unported." .. name
	local p = placeholders[full]
	if p == nil then
		-- not made by Class.new: it must not take the real class's name in the registry
		p = setmetatable({ __name = name, __fullName = full, __unported = true, __interfaces = {} }, placeholderMeta)
		placeholders[full] = p
	end
	return p
end

-- The class itself once it exists; until then a stand-in. `name` is a simple name ("Hero"), a
-- nested class ("Talent$WarriorFoodImmunity"), or a path for names that are not unique
-- ("spd/actors/buffs/Corrosion"). Ported code keeps the original's checks (`buff(Bless.class)`,
-- `instanceof Hero`) through it; they start to work when the class lands. Never make objects of it.
function J.opt(name: string): any
	local outer, inner = string.match(name, "^([^%$]+)%$(.+)$")
	if outer then
		local o = J.opt(outer)
		if rawget(o, "__unported") then
			return placeholder(name)
		end
		local cur = o
		for part in string.gmatch(inner, "[^%$]+") do
			cur = cur[part]
			if cur == nil then
				return placeholder(name)
			end
		end
		return cur
	end
	if J.has(name) then
		if string.find(name, "/", 1, true) then
			return J.get(name)
		end
		return J[name]
	end
	return placeholder(name)
end

-- A view class (a scene, a sound player, an emitter) called from game logic: the class itself
-- once it is ported; until then a stand-in that takes any call and does nothing. Only for calls
-- whose results the logic does not use: a value read from the stand-in is the stand-in, and a field
-- set on it (a sprite turning off an emitter the stand-in scene handed it) is dropped, so one
-- caller's write never shows through to another.
local viewProxy: any = nil
viewProxy = setmetatable({}, {
	__index = function(): any
		return viewProxy
	end,
	__newindex = function() end,
	__call = function(): any
		return viewProxy
	end,
})
function J.view(name: string): any
	if J.has(name) then
		return J.opt(name)
	end
	return viewProxy
end

-- Whether a value is a stand-in of J.opt or J.view.
function J.isStandIn(v: any): boolean
	return v == viewProxy or (type(v) == "table" and rawget(v, "__unported") == true)
end

setmetatable(J, {
	__index = function(_, name: string)
		ensureIndex()
		local mod = index[name]
		if mod == nil then
			error("J: no class " .. tostring(name), 2)
		elseif mod == false then
			error("J: more than one module is called " .. name .. "; use J.get(path)", 2)
		end
		return load(mod, name)
	end,
})

-- Saves name classes that may not be loaded yet. A simple name two modules share (the buff and the
-- armor curse Corrosion) is found by the path of the Java name: "com.shatteredpixel.
-- shatteredpixeldungeon.items.armor.curses.Corrosion" is "spd/items/armor/curses/Corrosion".
Class.loader = function(name: string, fullName: string?)
	ensureIndex()
	if rawget(J, name) == nil and index[name] then
		local _ = J[name]
	elseif index[name] == false and fullName ~= nil then
		local path = string.gsub(fullName, "^com%.shatteredpixel%.shatteredpixeldungeon%.", "spd.")
		path = string.gsub(path, "^com%.watabou%.", "watabou.")
		path = string.gsub(string.match(path, "^[^%$]+") :: string, "%.", "/")
		if byPath[path] ~= nil then
			J.get(path)
		end
	end
end

return J
