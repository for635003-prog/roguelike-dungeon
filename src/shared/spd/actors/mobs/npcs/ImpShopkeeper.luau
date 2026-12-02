-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/ImpShopkeeper.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Shopkeeper = J.Shopkeeper
local ImpShopkeeper = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.ImpShopkeeper", Shopkeeper)

function ImpShopkeeper:init()
	Shopkeeper.init(self)
	self.spriteClass = J.ImpSprite

	self.seenBefore = false
end

function ImpShopkeeper:act(): boolean
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	if not self.seenBefore and Dungeon.level.heroFOV[self.pos] then
		if Dungeon.hero:buff(J.AscensionChallenge) == nil then
			self:yell(Messages.get(self, "greetings", Messages.titleCase(Dungeon.hero:name())))
		else
			self:yell(Messages.get(self, "greetings_ascent", Messages.titleCase(Dungeon.hero:name())))
		end
		self.seenBefore = true
	end

	return Shopkeeper.act(self)
end

return ImpShopkeeper
