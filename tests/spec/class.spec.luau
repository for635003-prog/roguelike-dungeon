-- Java-style classes: init order, isA through inheritance and interfaces, the name registry.
local L = require("../lib/load")
local Class = L.shared("Class")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

return {
	["init runs super first and isA follows inheritance"] = function()
		local Char = Class.new("com.example.actors.SpecChar")
		function Char:init()
			self.order = { "char" }
			self.HP = 10
		end
		local Mob = Class.new("com.example.actors.mobs.SpecMob", Char)
		function Mob:init()
			Char.init(self)
			table.insert(self.order, "mob")
		end
		local Rat = Class.new("com.example.actors.mobs.SpecRat", Mob)
		function Rat:init()
			Mob.init(self)
			table.insert(self.order, "rat")
			self.HP = 8
		end
		local r = Class.make(Rat)
		check(table.concat(r.order, ",") == "char,mob,rat", "init order " .. table.concat(r.order, ","))
		check(r.HP == 8, "field set by the subclass")
		check(Class.isA(r, Char) and Class.isA(r, Mob) and Class.isA(r, Rat), "isA up the chain")
		check(not Class.isA(Class.make(Mob), Rat), "a superclass object is not a subclass")
		check(Class.of(r) == Rat, "Class.of")
		check(Class.byName("SpecRat") == Rat, "registry")
		check(Class.byName("com.example.actors.mobs.SpecRat") == Rat, "registry by qualified name")
	end,
	["interfaces tag classes and give default methods"] = function()
		local Hero = Class.interface("com.example.SpecHero")
		function Hero.greet(_self)
			return "hi"
		end
		local A = Class.new("com.example.SpecA")
		Class.implements(A, Hero)
		local B = Class.new("com.example.SpecB", A)
		check(Class.isA(Class.make(B), Hero), "an interface is inherited")
		check(Class.make(B):greet() == "hi", "default method")
		check(Class.extends(B, A) and Class.extends(B, Hero), "Class.extends")
	end,
}
