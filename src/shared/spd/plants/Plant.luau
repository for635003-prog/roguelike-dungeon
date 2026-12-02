-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Plant.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested Seed (an Item) and Seed.PlaceHolder live here as Plant.Seed and
-- Plant.Seed.PlaceHolder.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Plant = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Plant")
Class.implements(Plant, J.Bundlable)

function Plant:init()
	self.image = 0
	self.pos = 0

	self.seedClass = nil :: any
end

function Plant:trigger()
	local Dungeon = J.Dungeon
	local Hero = J.Hero
	local Talent = J.Talent

	local ch = J.Actor.findChar(self.pos)

	if Class.isA(ch, Hero) then
		ch:interrupt()
		if ch:hasTalent(Talent.BARKSKIN) then
			J.Barkskin.conditionallyAppend(ch, (ch.lvl * ch:pointsInTalent(Talent.BARKSKIN)) // 3, 1)
		end
	end

	if Dungeon.level.heroFOV[self.pos] and Dungeon.hero:hasTalent(Talent.NATURES_AID) then
		-- 3/5 turns based on talent points spent
		J.Barkskin.conditionallyAppend(Dungeon.hero, 2, 1 + 2 * Dungeon.hero:pointsInTalent(Talent.NATURES_AID))
	end

	self:wither()
	self:activate(ch)
	J.Bestiary.setSeen(Class.of(self))
	J.Bestiary.countEncounter(Class.of(self))
end

-- public abstract void activate(Char ch)
function Plant:activate(_ch: any)
	error("abstract method Plant.activate called on " .. tostring(Class.of(self)), 2)
end

function Plant:wither()
	local Dungeon = J.Dungeon
	Dungeon.level:uproot(self.pos)

	if Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.get(self.pos):burst(J.LeafParticle.GENERAL, 6)
	end

	local seedChance = 0
	local Lotus = J.WandOfRegrowth.Lotus
	for _, c in J.Actor.chars() do
		if Class.isA(c, Lotus) then
			local l = c
			if l:inRange(self.pos) then
				seedChance = math.max(seedChance, l:seedPreservation())
			end
		end
	end

	if J.Random.Float() < seedChance then
		if self.seedClass ~= nil and self.seedClass ~= J.Rotberry.Seed then
			Dungeon.level:drop(J.Reflection.newInstance(self.seedClass), self.pos).sprite:drop()
		end
	end
end

local POS = "pos"

function Plant:restoreFromBundle(bundle: any)
	self.pos = bundle:getInt(POS)
end

function Plant:storeInBundle(bundle: any)
	bundle:put(POS, self.pos)
end

function Plant:name(): string
	return J.Messages.get(self, "name")
end

function Plant:desc(): string
	local Dungeon = J.Dungeon
	local desc = J.Messages.get(self, "desc")
	if Dungeon.hero ~= nil and Dungeon.hero.subClass == J.HeroSubClass.WARDEN then
		desc ..= "\n\n" .. J.Messages.get(self, "warden_desc")
	end
	return desc
end

-- ---------------- Seed ----------------

local Item = J.Item
local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Plant$Seed", Item)
Plant.Seed = Seed

Seed.AC_PLANT = "PLANT"

local TIME_TO_PLANT = 1

function Seed:init()
	Item.init(self)
	self.stackable = true
	self._defaultAction = Item.AC_THROW

	self.plantClass = nil :: any
end

function Seed:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Seed.AC_PLANT)
	return actions
end

function Seed:onThrow(cell: number)
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local level = Dungeon.level
	if
		level.map[cell] == Terrain.ALCHEMY
		or level.pit[cell]
		or level.traps:get(cell) ~= nil
		or Dungeon.isChallenged(J.Challenges.NO_HERBALISM)
	then
		Item.onThrow(self, cell)
	else
		J.Catalog.countUse(Class.of(self))
		level:plant(self, cell)
		if Dungeon.hero.subClass == J.HeroSubClass.WARDEN then
			for _, i in J.PathFinder.NEIGHBOURS8 do
				local c = level.map[cell + i]
				if c == Terrain.EMPTY or c == Terrain.EMPTY_DECO or c == Terrain.EMBERS or c == Terrain.GRASS then
					J.Level.set(cell + i, Terrain.FURROWED_GRASS)
					J.GameScene.updateMap(cell + i)
					J.CellEmitter.get(cell + i):burst(J.LeafParticle.LEVEL_SPECIFIC, 4)
				end
			end
		end
	end
end

-- execute(hero, action); execute(hero) runs the default action (Item.execute)
function Seed:execute(hero: any, action: string?)
	if action == nil then
		Item.execute(self, hero)
		return
	end

	Item.execute(self, hero, action)

	if action == Seed.AC_PLANT then
		hero:busy()
		self:detach(hero.belongings.backpack):onThrow(hero.pos)
		hero:spend(TIME_TO_PLANT)

		hero.sprite:operate(hero.pos)
	end
end

function Seed:couch(pos: number, level: any): any
	if level ~= nil and level.heroFOV ~= nil and level.heroFOV[pos] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.PLANT)
	end
	local plant = J.Reflection.newInstance(self.plantClass)
	plant.pos = pos
	return plant
end

function Seed:isUpgradable(): boolean
	return false
end

function Seed:isIdentified(): boolean
	return true
end

function Seed:value(): number
	return 10 * self._quantity
end

function Seed:energyVal(): number
	return 2 * self._quantity
end

function Seed:desc(): string
	local Dungeon = J.Dungeon
	local desc = J.Messages.get(self.plantClass, "desc")
	if Dungeon.hero ~= nil and Dungeon.hero.subClass == J.HeroSubClass.WARDEN then
		desc ..= "\n\n" .. J.Messages.get(self.plantClass, "warden_desc")
	end
	return desc
end

function Seed:info(): string
	return J.Messages.get(Seed, "info", Item.info(self))
end

local PlaceHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Plant$Seed$PlaceHolder", Seed)
Seed.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_HOLDER or 0
end

function PlaceHolder:isSimilar(item: any): boolean
	return Class.isA(item, Seed)
end

function PlaceHolder:info(): string
	return ""
end

return Plant
