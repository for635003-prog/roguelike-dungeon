-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Earthroot.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Armor's field `level` shares its name with the method level(int), so the field is `_level`
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Earthroot = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Earthroot", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Earthroot$Seed", Plant.Seed)
Earthroot.Seed = Seed

local Buff = J.Buff
local Armor = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Earthroot$Armor", Buff)
Earthroot.Armor = Armor

function Earthroot:init()
	Plant.init(self)
	self.image = 8
	self.seedClass = Seed
end

function Earthroot:activate(ch: any)
	local Dungeon = J.Dungeon

	if ch ~= nil then
		if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
			J.Barkskin.conditionallyAppend(Dungeon.hero, Dungeon.hero.lvl + 5, 5)
		else
			Buff.affect(ch, Armor):level(ch.HT)
		end
	end

	if Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.bottom(self.pos):start(J.EarthParticle.FACTORY, 0.05, 8)
		J.PixelScene.shake(1, 0.4)
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_EARTHROOT or 0

	self.plantClass = Earthroot

	self.bones = true
end

-- ---------------- Armor ----------------

local STEP = 1

function Armor:init()
	Buff.init(self)

	self.pos = 0
	self._level = 0

	self.type = Buff.buffType.POSITIVE
	self.announced = true
end

function Armor:act(): boolean
	if self.target.pos ~= self.pos then
		self:detach()
	end
	self:spend(STEP)
	return true
end

-- private static int blocking()
local function blocking(): number
	return (J.Dungeon.scalingDepth() + 5) // 2
end

function Armor:absorb(damage: number): number
	if self.pos ~= self.target.pos then
		self:detach()
		return damage
	end
	local block = math.min(damage, blocking())
	if self._level <= block then
		self:detach()
		return damage - block
	else
		self._level -= block
		return damage - block
	end
end

function Armor:level(value: number)
	if self.target ~= nil then
		if self._level < value then
			self._level = value
		end
		self.pos = self.target.pos
	end
end

function Armor:icon(): number
	return J.BuffIndicator.ARMOR
end

function Armor:iconFadePercent(): number
	return math.max(0, Jm.f32((self.target.HT - self._level) / self.target.HT))
end

function Armor:iconTextDisplay(): string
	return string.format("%d", self._level)
end

function Armor:desc(): string
	return J.Messages.get(self, "desc", blocking(), self._level)
end

local POS = "pos"
local LEVEL = "level"

function Armor:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(POS, self.pos)
	bundle:put(LEVEL, self._level)
end

function Armor:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.pos = bundle:getInt(POS)
	self._level = bundle:getInt(LEVEL)
end

return Earthroot
