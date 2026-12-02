-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Reflection.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- libGDX's ClassReflection becomes the Class registry: a class is found by its Java name and made
-- with its no-argument init. A name nothing registers cannot be found: forName reports it and
-- returns nil, as the original does for a class it cannot find.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Reflection = {}

function Reflection.isMemberClass(cls: any): boolean
	return string.find(cls.__fullName or "", "$", 1, true) ~= nil
end

function Reflection.isStatic(cls: any): boolean
	return rawget(cls, "__isInner") ~= true
end

-- newInstanceUnhandled(cls): throws ReflectionException when the class cannot be made
function Reflection.newInstanceUnhandled(cls: any): any
	if cls == nil then
		Jm.throw("ReflectionException", "Class cannot be null")
	end
	return Class.make(cls)
end

function Reflection.newInstance(cls: any): any
	local ok, result = pcall(Reflection.newInstanceUnhandled, cls)
	if not ok then
		J.Game.reportException(result)
		return nil
	end
	return result
end

-- forNameUnhandled(name): throws ReflectionException for a name no class has
function Reflection.forNameUnhandled(name: string): any
	local cls = Class.byName(name)
	if cls == nil then
		Jm.throw("ReflectionException", "Class not found: " .. name)
	end
	return cls
end

function Reflection.forName(name: string): any
	local ok, result = pcall(Reflection.forNameUnhandled, name)
	if not ok then
		J.Game.reportException(result)
		return nil
	end
	return result
end

return Reflection
