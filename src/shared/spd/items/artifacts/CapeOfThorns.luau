-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/CapeOfThorns.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Thorns is a non-static inner class of the cape (Artifact.ArtifactBuff).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Artifact = J.Artifact
local CapeOfThorns = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.CapeOfThorns", Artifact)

function CapeOfThorns:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_CAPE

	self.levelCap = 10

	self._charge = 0
	self.chargeCap = 100
	self.cooldown = 0

	self._defaultAction = "NONE" --so it can be quickslotted
end

function CapeOfThorns:passiveBuff(): any
	return Class.make(CapeOfThorns.Thorns, self)
end

function CapeOfThorns:charge(target: any, amount: number)
	if self.cooldown == 0 then
		self._charge += Jm.round(Jm.f32(4 * amount))
		J.Item.updateQuickslot()
	end
	if self._charge >= self.chargeCap then
		target:buff(CapeOfThorns.Thorns):proc(0, nil, nil)
	end
end

function CapeOfThorns:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")
	if self:isEquipped(J.Dungeon.hero) then
		desc ..= "\n\n"
		if self.cooldown == 0 then
			desc ..= Messages.get(self, "desc_inactive")
		else
			desc ..= Messages.get(self, "desc_active")
		end
	end

	return desc
end

-- ---------- Thorns ----------

local ArtifactBuff = Artifact.ArtifactBuff
local Thorns =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.CapeOfThorns$Thorns", ArtifactBuff))
CapeOfThorns.Thorns = Thorns

function Thorns:act(): boolean
	local cape = self._artifact
	if cape.cooldown > 0 then
		cape.cooldown -= 1
		if cape.cooldown == 0 then
			J.GLog.w(J.Messages.get(self, "inert"))
		end
		J.Item.updateQuickslot()
	end
	self:spend(J.Actor.TICK)
	return true
end

function Thorns:proc(damage: number, attacker: any, defender: any): number
	local cape = self._artifact
	local GLog = J.GLog
	local Messages = J.Messages
	if cape.cooldown == 0 then
		-- an int += double: the sum is cast back to int
		cape._charge = Jm.toInt(cape._charge + damage * (0.5 + cape:level() * 0.05))
		if cape._charge >= cape.chargeCap then
			cape._charge = 0
			cape.cooldown = 10 + cape:level()
			GLog.p(Messages.get(self, "radiating"))
		end
	end

	if cape.cooldown ~= 0 then
		local deflected = J.Random.NormalIntRange(0, damage)
		damage -= deflected

		if attacker ~= nil and J.Dungeon.level:adjacent(attacker.pos, defender.pos) then
			attacker:damage(deflected, self)
		end

		cape.exp += deflected

		if cape.exp >= (cape:level() + 1) * 5 and cape:level() < cape.levelCap then
			cape.exp -= (cape:level() + 1) * 5
			cape:upgrade()
			J.Catalog.countUse(CapeOfThorns)
			GLog.p(Messages.get(self, "levelup"))
		end
	end
	J.Item.updateQuickslot()
	return damage
end

function Thorns:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self._artifact.cooldown))
end

function Thorns:icon(): number
	local BuffIndicator = J.BuffIndicator
	if self._artifact.cooldown == 0 then
		return BuffIndicator.NONE
	else
		return BuffIndicator.THORNS
	end
end

function Thorns:detach()
	self._artifact.cooldown = 0
	self._artifact._charge = 0
	ArtifactBuff.detach(self)
end

return CapeOfThorns
