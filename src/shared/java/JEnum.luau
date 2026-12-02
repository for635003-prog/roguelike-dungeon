-- Java enums (docs/PORTING.md §3), named JEnum so it never hides Roblox's Enum. An enum is a
-- class whose constants are its instances, made in declaration order:
--
--   local SizeCategory = JEnum.new("...StandardRoom$SizeCategory", {
--   	{ "NORMAL", 4, 10, 1 },
--   	{ "LARGE", 10, 14, 2 },
--   }, function(self, min, max, val)    -- the enum's constructor, optional
--   	self.minDim, self.maxDim, self.roomValue = min, max, val
--   end)
--   SizeCategory.NORMAL:ordinal()      -- 0
--   SizeCategory.valueOf("LARGE")
--   for _, c in SizeCategory.values() do ... end
--
-- An entry may be a bare name when the constructor takes nothing. A constant with its own body
-- gets its overriding methods assigned on it after the call. Constants compare with ==; order
-- with compareTo, as Java's do. Saves keep them by name().

local Class = require(script.Parent.Parent.Class)
local JArray = require(script.Parent.JArray)

local JEnum = {}

function JEnum.new(fullName: string, entries: { any }, init: ((any, ...any) -> ())?): any
	local E = Class.new(fullName)
	local list = {}
	local byName = {}

	function E:name(): string
		return self._name
	end
	function E:ordinal(): number
		return self._ordinal
	end
	function E:compareTo(other: any): number
		return self._ordinal - other._ordinal
	end
	function E:toString(): string
		return self._name
	end
	function E:equals(other: any): boolean
		return self == other
	end
	E.__tostring = function(self)
		return self._name
	end

	for i, entry in entries do
		local name, args
		if type(entry) == "string" then
			name, args = entry, {}
		else
			name = entry[1]
			args = table.move(entry, 2, #entry, 1, {})
		end
		local c = setmetatable({ _name = name, _ordinal = i - 1 }, E)
		if init then
			init(c, table.unpack(args))
		end
		list[i] = c
		byName[name] = c
		E[name] = c
	end

	-- values(): a new array each call, as Java's is
	function E.values(): any
		return JArray.from(list)
	end
	-- valueOf(name): the constant, or an error as Java throws
	function E.valueOf(name: string): any
		local c = byName[name]
		if c == nil then
			error("IllegalArgumentException: No enum constant " .. fullName .. "." .. tostring(name), 2)
		end
		return c
	end
	-- the constant or nil, without throwing (for saves that may name a removed constant)
	function E.byName(name: string): any
		return byName[name]
	end
	E.__isEnum = true
	return E
end

return JEnum
