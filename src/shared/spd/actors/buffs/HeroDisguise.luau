-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/HeroDisguise.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Random.oneOf(HeroClass.values()) is Random.element of the array: the same single draw.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local HeroDisguise = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.HeroDisguise", FlavourBuff)

HeroDisguise.DURATION = 1000

function HeroDisguise:init()
	FlavourBuff.init(self)
	self.announced = true

	self.cls = nil
end

function HeroDisguise:getDisguise(): any
	return self.cls
end

function HeroDisguise:icon(): number
	return J.BuffIndicator.DISGUISE
end

function HeroDisguise:iconFadePercent(): number
	return math.max(0, f32(f32(HeroDisguise.DURATION - self:visualcooldown()) / HeroDisguise.DURATION))
end

function HeroDisguise:fx(on: boolean)
	local target = self.target
	if Class.isA(target, J.Hero) and Class.isA(target.sprite, J.HeroSprite) then
		if self.cls == nil then
			repeat
				self.cls = J.Random.element(J.HeroClass.values())
			until self.cls ~= target.heroClass
		end

		if on then
			target.sprite:disguise(self.cls)
		else
			target.sprite:disguise(target.heroClass)
		end
		J.GameScene.updateAvatar()
	end
end

local CLASS = "class"

function HeroDisguise:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(CLASS, self.cls)
end

function HeroDisguise:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	local HeroClass = J.HeroClass
	self.cls = bundle:getEnum(CLASS, HeroClass)
end

return HeroDisguise
