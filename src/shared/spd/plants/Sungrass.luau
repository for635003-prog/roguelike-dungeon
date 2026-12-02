-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Sungrass.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Plant = J.Plant
local Sungrass = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass$Seed", Plant.Seed)
Sungrass.Seed = Seed

local Buff = J.Buff
local Health = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass$Health", Buff)
Sungrass.Health = Health

function Sungrass:init()
	Plant.init(self)
	self.image = 3
	self.seedClass = Seed
end

function Sungrass:activate(ch: any)
	if ch ~= nil then
		if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
			Buff.affect(ch, J.Healing):setHeal(ch.HT, 0, 1)
		else
			Buff.affect(ch, Health):boost(ch.HT)
		end
	end

	if J.Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.get(self.pos):start(J.ShaftParticle.FACTORY, 0.2, 3)
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_SUNGRASS or 0

	self.plantClass = Sungrass

	self.bones = true
end

-- ---------------- Health ----------------

local STEP = 1

function Health:init()
	Buff.init(self)

	self.pos = 0
	self.partialHeal = 0
	self.level = 0

	self.type = Buff.buffType.POSITIVE
	self.announced = true
end

function Health:act(): boolean
	local target = self.target
	if target.pos ~= self.pos then
		self:detach()
	end

	--for the hero, full heal takes ~50/93/111/120 turns at levels 1/10/20/30
	self.partialHeal = f32(self.partialHeal + f32((40 + target.HT) / 150))

	if self.partialHeal > 1 then
		local healThisTurn = Jm.toInt(self.partialHeal)
		self.partialHeal = f32(self.partialHeal - healThisTurn)
		self.level -= healThisTurn

		if target.HP < target.HT then
			target.HP += healThisTurn
			target.sprite:showStatusWithIcon(
				J.CharSprite.POSITIVE,
				string.format("%d", healThisTurn),
				J.FloatingText.HEALING
			)

			if target.HP >= target.HT then
				target.HP = target.HT
				if Class.isA(target, J.Hero) then
					target.resting = false
				end
			end
		end
	end

	if self.level <= 0 then
		self:detach()
		if Class.isA(target, J.Hero) then
			target.resting = false
		end
	end
	self:spend(STEP)
	return true
end

function Health:boost(amount: number)
	if self.target ~= nil then
		self.level += amount
		self.pos = self.target.pos
	end
end

function Health:icon(): number
	return J.BuffIndicator.HERB_HEALING
end

function Health:iconFadePercent(): number
	return math.max(0, f32((self.target.HT - self.level) / self.target.HT))
end

function Health:iconTextDisplay(): string
	return string.format("%d", self.level)
end

function Health:desc(): string
	return J.Messages.get(self, "desc", self.level)
end

local POS = "pos"
local PARTIAL = "partial_heal"
local LEVEL = "level"

function Health:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(POS, self.pos)
	bundle:put(PARTIAL, self.partialHeal)
	bundle:put(LEVEL, self.level)
end

function Health:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.pos = bundle:getInt(POS)
	self.partialHeal = bundle:getFloat(PARTIAL)
	self.level = bundle:getInt(LEVEL)
end

return Sungrass
