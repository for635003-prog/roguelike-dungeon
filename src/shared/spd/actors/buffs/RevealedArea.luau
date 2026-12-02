-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/RevealedArea.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local RevealedArea = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.RevealedArea", FlavourBuff)

function RevealedArea:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.pos, self.depth, self.branch = 0, 0, 0
end

function RevealedArea:detach()
	J.GameScene.updateFog(self.pos, 2)
	FlavourBuff.detach(self)
end

function RevealedArea:icon(): number
	return J.BuffIndicator.MIND_VISION
end

function RevealedArea:tintIcon(icon: any)
	icon:hardlight(0, 1, 1)
end

function RevealedArea:iconFadePercent(): number
	local max = f32(5 * J.Dungeon.hero:pointsInTalent(J.Talent.SEER_SHOT))
	return math.max(0, f32(f32(max - self:visualcooldown()) / max))
end

function RevealedArea:desc(): string
	return J.Messages.get(self, "desc", Jm.toInt(self:visualcooldown()))
end

local BRANCH = "branch"
local DEPTH = "depth"
local POS = "pos"

function RevealedArea:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(DEPTH, self.depth)
	bundle:put(BRANCH, self.branch)
	bundle:put(POS, self.pos)
end

function RevealedArea:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.depth = bundle:getInt(DEPTH)
	self.branch = bundle:getInt(BRANCH)
	self.pos = bundle:getInt(POS)
end

return RevealedArea
