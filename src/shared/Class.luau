-- Java-style classes for the port (docs/PORTING.md §3). Every Java class becomes a Luau class
-- made here: single inheritance through metatables, an `init` method in place of the constructor
-- and the field initializers (a subclass's init calls its super's first, as Java does), `isA` in
-- place of `instanceof`, interfaces as tags, and a registry by the original's class name so a save
-- (Bundle) can make an object of a class it names and Messages can find a class's text.

local Class = {}

export type Class = { [any]: any }

-- every class by its Java qualified name, and by its simple name while that is unique
local byFull: { [string]: Class } = {}
local bySimple: { [string]: Class | false } = {}

-- Called with a class name that is not registered yet (J loads the module that defines it).
Class.loader = nil :: ((string, string?) -> ())?

local function simpleOf(fullName: string): string
	return string.match(fullName, "([^%.%$]+)$") or fullName
end
Class.simpleOf = simpleOf

-- every class registered under each simple name, to decide whether the simple name is unique
local simpleLists: { [string]: { Class } } = {}

local function updateSimple(simple: string)
	local list = simpleLists[simple]
	if list == nil or #list == 0 then
		bySimple[simple] = nil
	elseif #list == 1 then
		bySimple[simple] = list[1]
	else
		-- two classes share a simple name: only the qualified name finds them
		bySimple[simple] = false
	end
end

local function register(cls: Class, fullName: string)
	byFull[fullName] = cls
	local simple = simpleOf(fullName)
	local list = simpleLists[simple]
	if list == nil then
		list = {}
		simpleLists[simple] = list
	end
	if not table.find(list, cls) then
		table.insert(list, cls)
	end
	updateSimple(simple)
end

-- Takes a class out of the registry (for specs: a fake made under a real class's name must not
-- be found by the specs that run after it).
function Class.forget(cls: Class)
	local fullName = cls.__fullName
	if byFull[fullName] == cls then
		byFull[fullName] = nil
	end
	local simple = simpleOf(fullName)
	local list = simpleLists[simple]
	if list then
		local i = table.find(list, cls)
		if i then
			table.remove(list, i)
		end
	end
	updateSimple(simple)
end

local METAMETHODS = { "__iter", "__tostring", "__eq", "__lt", "__le", "__len", "__concat" }

-- Makes a class from its Java qualified name (`$` for nested classes), extending `super` if given.
function Class.new(fullName: string, super: Class?): Class
	local cls: any = {}
	cls.__index = cls
	cls.__name = simpleOf(fullName)
	cls.__fullName = fullName
	cls.super = super
	cls.__interfaces = if super then table.clone(super.__interfaces) else {}
	-- metamethods are read raw from an object's metatable, so a subclass needs its own copies
	if super then
		for _, mm in METAMETHODS do
			local f = rawget(super, mm)
			if f ~= nil then
				cls[mm] = f
			end
		end
	end
	setmetatable(cls, {
		__index = super,
		__tostring = function()
			return "class " .. fullName
		end,
	})
	register(cls, fullName)
	return cls
end

-- Creates an object of `cls` and runs its init (the Java constructor) with the arguments.
function Class.make(cls: Class, ...): any
	local obj = setmetatable({}, cls)
	if cls.init then
		obj:init(...)
	end
	return obj
end

-- `new Cls(...){ overrides }`, an anonymous subclass whose overrides the constructor calls (an
-- anonymous WndOptions' enabled or hasIcon): the methods are put on the object before its init
-- runs, so the constructor reaches them as Java's virtual calls reach the subclass's.
function Class.makeWith(cls: Class, methods: { [string]: any }, ...): any
	local obj = setmetatable(table.clone(methods), cls)
	if cls.init then
		obj:init(...)
	end
	return obj
end

-- `obj instanceof cls`: true for the class itself, its subclasses and classes tagged with the
-- interface `cls`.
function Class.isA(obj: any, cls: Class): boolean
	if type(obj) ~= "table" then
		return false
	end
	local c = getmetatable(obj)
	if type(c) ~= "table" then
		return false
	end
	if c.__interfaces and c.__interfaces[cls] then
		return true
	end
	while c do
		if c == cls then
			return true
		end
		c = c.super
	end
	return false
end

-- `cls.isAssignableFrom(sub)` for classes rather than objects.
function Class.extends(sub: Class?, cls: Class): boolean
	local c = sub
	if c and c.__interfaces and c.__interfaces[cls] then
		return true
	end
	while c do
		if c == cls then
			return true
		end
		c = c.super
	end
	return false
end

-- An interface: a tag a class carries (`class Foo implements Bar`), with optional default methods.
function Class.interface(fullName: string): Class
	local iface = { __name = simpleOf(fullName), __fullName = fullName, __isInterface = true }
	register(iface, fullName)
	return iface
end

-- `cls implements iface`: tags it, and copies default methods it does not define itself.
function Class.implements(cls: Class, iface: Class)
	cls.__interfaces[iface] = true
	for k, v in iface do
		if type(v) == "function" and rawget(cls, k) == nil then
			cls[k] = v
		end
	end
end

-- The class of an object (`obj.getClass()`).
function Class.of(obj: any): Class?
	if type(obj) ~= "table" then
		return nil
	end
	local c = getmetatable(obj)
	return if type(c) == "table" and c.__fullName then c else nil
end

-- `cls.getName()`: the Java qualified name.
function Class.name(cls: Class): string
	return cls.__fullName
end

-- `cls.getSimpleName()`.
function Class.simpleName(cls: Class): string
	return cls.__name
end

-- The class registered under a Java name (qualified, or simple when unique), loading its module
-- if needed; nil if there is none.
function Class.byName(name: string): Class?
	local cls = byFull[name] or bySimple[name]
	if cls then
		return cls
	end
	local loader = Class.loader
	if loader then
		-- a nested class lives in its outer class's module
		-- (the full name finds a module whose simple name another module shares)
		local outer = string.match(name, "([^%.%$]+)%$") or simpleOf(name)
		loader(outer, name)
		local found = byFull[name] or bySimple[name]
		return if found then found else nil
	end
	return nil
end

-- Marks a non-static inner class (one that holds its outer instance in Java). Bundle skips such
-- objects on store, as the original's Bundle does, and they are never revived by name.
function Class.inner(cls: Class): Class
	cls.__isInner = true
	return cls
end

-- `cls.newInstance()` through reflection.
function Class.instantiate(cls: Class): any
	return Class.make(cls)
end

return Class
