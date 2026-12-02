-- The foundation helpers added for the stage-1 packages (#17): Java exceptions, -0, null in %d,
-- inner classes, boxed longs, DeviceCompat.
local L = require("../lib/load")
local J = L.shared("J")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

return {
	["exceptions are thrown and caught by Java class name"] = function()
		local Jm = J.Jm
		local ok, err = pcall(function()
			Jm.throw("IOException", "no such save")
		end)
		check(not ok and string.find(tostring(err), "IOException: no such save", 1, true) ~= nil, "message")
		check(Jm.catches(err, "IOException"), "caught by its class")
		check(Jm.catches(err, "JSONException", "IOException"), "caught among several")
		check(not Jm.catches(err, "JSONException"), "not caught by another class")
		check(Jm.catches(err), "catch (Exception e) takes anything")
		local _, plain = pcall(function()
			local t: any = nil
			return t.x
		end)
		check(not Jm.catches(plain, "IOException"), "a Luau error is no Java exception")
	end,
	["integer maths has no -0 and %d prints null"] = function()
		local Jm = J.Jm
		local q = Jm.idiv(-1, 2)
		check(q == 0 and 1 / q > 0, "idiv(-1, 2) is +0")
		check(Jm.format("%d", nil) == "null", "%d of null")
		check(Jm.format("%d|%s", 3, nil) == "3|null", "%s of null")
	end,
	["inner classes are marked and longs box"] = function()
		local Class, Long = J.Class, J.Long
		local Outer = Class.new("spec.Outer")
		Outer.Inner = Class.inner(Class.new("spec.Outer$Inner"))
		check(Outer.Inner.__isInner == true and Outer.__isInner == nil, "marked")
		local hi, lo = Long.parse("-5764607523034234880")
		local v = Long.box(hi, lo)
		check(Long.isBox(v) and Long.toString(Long.unbox(v)) == "-5764607523034234880", "box round trip")
		check(Long.equals(v, Long.box(hi, lo)) and not Long.isBox(5), "equality")
		check(table.isfrozen(v), "immutable")
	end,
	["DeviceCompat answers as the desktop build without a platform"] = function()
		local DeviceCompat = J.DeviceCompat
		if not J.has("Game") then
			rawset(J, "Game", { platform = nil, version = "" })
		end
		local Game = J.Game
		local saved = Game.platform
		Game.platform = nil
		check(DeviceCompat.isDesktop() and not DeviceCompat.isAndroid(), "desktop by default")
		Game.platform = {
			isAndroid = function()
				return true
			end,
			isDesktop = function()
				return false
			end,
		}
		check(DeviceCompat.isAndroid() and not DeviceCompat.isDesktop(), "asks the platform")
		check(not DeviceCompat.hasHardKeyboard(), "no keyboard on a phone")
		Game.platform = saved
		Game.version = "4.0.3-INDEV"
		check(DeviceCompat.isDebug(), "INDEV is debug")
		Game.version = ""
	end,
	["J.opt stands in for unported classes, nested classes and their constants"] = function()
		local Class = J.Class
		local Hero = J.opt("NoSuchHeroYet")
		check(J.isStandIn(Hero) and not Class.isA({}, Hero), "an unported class is a stand-in")
		check(
			Hero.STR_BONUS ~= nil and Hero.STR_BONUS ~= Hero.OTHER and J.isStandIn(Hero.STR_BONUS),
			"its constants are stand-ins that differ"
		)
		check(J.opt("NoSuchHeroYet$Doom") ~= J.opt("NoSuchHeroYet"), "a nested class of an unported class")
		check(Hero.instance == nil and Hero.depth == nil, "a static field of an unported class reads nil")
		check(J.opt("ArrayList") == J.ArrayList, "a ported class is itself")
		check(J.opt("HashMap$Linked") == J.HashMap.Linked, "a nested class by Outer$Inner")
		check(J.opt("java/ArrayList") == J.ArrayList and J.has("java/ArrayList"), "a class by path")
		local v = J.view("NoSuchSceneYet")
		check(v.updateMap(5) == v and v.INSTANCE:play("x") == v, "a view stand-in takes any call")
	end,
	["boxed longs are values: interned, and HashMap keys by value"] = function()
		local Class, Long = J.Class, J.Long
		local a = Long.box(Long.parse("-8123456789012345677"))
		local b = Long.box(Long.parse("-8123456789012345677"))
		check(a == b, "equal values are the same box")
		local m = Class.make(J.HashMap)
		m:put(a, 1)
		check(m:get(b) == 1 and m:containsKey(b), "found by value")
		-- Long.hashCode orders the keys: (int)(v ^ v >>> 32)
		check(Long.hashCode(Long.box(1, 0)) == 1 and Long.hashCode(Long.box(0, 7)) == 7, "Long.hashCode")
		local r = J.Random
		r.pushGenerator(a)
		local x = r.Int(1000000)
		r.popGenerator()
		r.pushGenerator(Long.unbox(a))
		check(r.Int(1000000) == x, "pushGenerator takes a box as its halves")
		r.popGenerator()
	end,
	["HashMap and HashSet hold null"] = function()
		local Class = J.Class
		local s = Class.make(J.HashSet)
		s:add(5)
		s:add(nil)
		s:add(3)
		check(s:contains(nil) and s:size() == 3, "null is an element")
		local items = {}
		local n = 0
		for _, x in s do
			n += 1
			items[n] = if x == nil then "null" else tostring(x)
		end
		-- null hashes to 0: bucket 0 comes first, as in Java
		check(n == 3 and table.concat(items, ",") == "null,3,5", "order " .. table.concat(items, ","))
		check(s:remove(nil) and not s:contains(nil) and s:size() == 2, "and removed")
		local m = Class.make(J.HashMap)
		m:put(nil, "x")
		check(m:get(nil) == "x" and m:keySet():get(0) == nil and m:keySet():size() == 1, "a null key")
	end,
	["a superclass's static initializer may name its subclasses"] = function()
		-- tests/fixtures/clinit: Base.__clinit lists Sub, and Sub is asked for first
		local Sub = J.get("Dev/ClinitSub")
		check(Sub.super.SUBCLASSES[1] == Sub, "the list holds the subclass")
		check(J.get("Dev/ClinitBase").SUBCLASSES[1] == Sub, "and the base sees it")
	end,
	["Reflection makes registered classes and refuses no class"] = function()
		local Reflection = J.Reflection
		check(J.Class.of(Reflection.newInstance(J.ArrayList)) == J.ArrayList, "newInstance")
		check(Reflection.forName("java.util.ArrayList") == J.ArrayList, "forName")
		local ok = pcall(Reflection.newInstanceUnhandled, nil)
		check(not ok, "no class cannot be made")
		check(Reflection.forName("com.shatteredpixel.NoSuchClass") == nil, "a name no class has")
		check(
			not Reflection.isMemberClass(J.ArrayList) and Reflection.isMemberClass(J.HashMap.Linked) == false,
			"member classes by $"
		)
	end,
}
