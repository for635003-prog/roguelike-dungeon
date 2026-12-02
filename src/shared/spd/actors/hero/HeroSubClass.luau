-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/HeroSubClass.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `icon` shares its name with the method icon(), so it is `_icon` (docs/PORTING.md
-- section 3). It holds the name of the HeroIcon constant, looked up when icon() is asked for: the
-- enum loads before the interface package that defines the icons (section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)

local HeroSubClass = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass", {
	{ "NONE", "NONE" },

	{ "BERSERKER", "BERSERKER" },
	{ "GLADIATOR", "GLADIATOR" },

	{ "BATTLEMAGE", "BATTLEMAGE" },
	{ "WARLOCK", "WARLOCK" },

	{ "ASSASSIN", "ASSASSIN" },
	{ "FREERUNNER", "FREERUNNER" },

	{ "SNIPER", "SNIPER" },
	{ "WARDEN", "WARDEN" },

	{ "CHAMPION", "CHAMPION" },
	{ "MONK", "MONK" },

	{ "PRIEST", "PRIEST" },
	{ "PALADIN", "PALADIN" },
}, function(self: any, icon: string)
	self._icon = icon
end)

function HeroSubClass:title(): string
	return J.Messages.get(self, self:name())
end

function HeroSubClass:shortDesc(): string
	return J.Messages.get(self, self:name() .. "_short_desc")
end

function HeroSubClass:desc(): string
	local Messages = J.Messages
	--Include the staff effect description in the battlemage's desc if possible
	if self == HeroSubClass.BATTLEMAGE then
		local desc = Messages.get(self, self:name() .. "_desc")
		if J.Class.isA(J.Game.scene(), J.GameScene) then
			local staff = J.Dungeon.hero.belongings:getItem(J.MagesStaff)
			if staff ~= nil and staff:wandClass() ~= nil then
				desc ..= "\n\n" .. Messages.get(staff:wandClass(), "bmage_desc")
				desc = (string.gsub(desc, "_", ""))
			end
		end
		return desc
	else
		return Messages.get(self, self:name() .. "_desc")
	end
end

function HeroSubClass:icon(): number
	return J.HeroIcon[self._icon]
end

return HeroSubClass
