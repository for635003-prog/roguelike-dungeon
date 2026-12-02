-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Charm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Charm = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Charm", FlavourBuff)

Charm.DURATION = 10

function Charm:init()
	FlavourBuff.init(self)
	self.object = 0
	self.ignoreHeroAllies = false

	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true

	self.ignoreNextHit = false
end

local OBJECT = "object"
local IGNORE_ALLIES = "ignore_allies"

function Charm:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(OBJECT, self.object)
	bundle:put(IGNORE_ALLIES, self.ignoreHeroAllies)
end

function Charm:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
	self.ignoreHeroAllies = bundle:getBoolean(IGNORE_ALLIES)
end

function Charm:icon(): number
	return J.BuffIndicator.HEART
end

function Charm:iconFadePercent(): number
	return math.max(0, f32(f32(Charm.DURATION - self:visualcooldown()) / Charm.DURATION))
end

function Charm:recover(src: any)
	local Char = J.Char
	if self.ignoreHeroAllies and Class.isA(src, Char) then
		if src ~= J.Dungeon.hero and src.alignment == Char.Alignment.ALLY then
			return
		end
	end

	if self.ignoreNextHit then
		self.ignoreNextHit = false
		return
	end
	self:spend(-5)
	if self:cooldown() <= 0 then
		self:detach()
	end
end

return Charm
