-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/LifeLink.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local LifeLink = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LifeLink", FlavourBuff)

local OBJECT = "object"

function LifeLink:init()
	FlavourBuff.init(self)
	self.object = 0
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true
end

function LifeLink:detach()
	FlavourBuff.detach(self)
	local ch = J.Actor.findById(self.object)
	if not self.target:isActive() and ch ~= nil then
		for _, l in ch:buffs(LifeLink) do
			if l.object == self.target:id() then
				l:detach()
			end
		end
	end
end

function LifeLink:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(OBJECT, self.object)
end

function LifeLink:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
end

function LifeLink:icon(): number
	return J.BuffIndicator.HERB_HEALING
end

function LifeLink:tintIcon(icon: any)
	icon:hardlight(1, 0, 1)
end

function LifeLink:iconFadePercent(): number
	local points = J.Dungeon.hero:pointsInTalent(J.Talent.LIFE_LINK)
	local duration = Jm.round(f32(f32(6.67) + f32(f32(3.33) * points)))
	return math.max(0, f32(f32(duration - self:visualcooldown()) / duration))
end

return LifeLink
