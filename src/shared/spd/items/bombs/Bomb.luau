-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/Bomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested ConjuredBomb, Fuse and DoubleBomb are fields of Bomb. EnhanceBomb's static maps are
-- made on first use: `EnhanceBomb.validIngredients()` and a local bombCosts() (docs/PORTING.md
-- section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Bomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Bomb", Item)

--FIXME using a static variable for this is kinda gross, should be a better way
local lightingFuse = false

local AC_LIGHTTHROW = "LIGHTTHROW"

function Bomb:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.BOMB or 0

	self._defaultAction = AC_LIGHTTHROW
	self.usesTargeting = true

	self.stackable = true

	self.fuse = nil
end

function Bomb:isSimilar(item: any): boolean
	return Item.isSimilar(self, item) and self.fuse == item.fuse
end

function Bomb:explodesDestructively(): boolean
	return true
end

function Bomb:explosionRange(): number
	return 1
end

function Bomb:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(AC_LIGHTTHROW)
	return actions
end

function Bomb:execute(hero: any, action: string?)
	if action == AC_LIGHTTHROW then
		lightingFuse = true
		action = Item.AC_THROW
	else
		lightingFuse = false
	end

	Item.execute(self, hero, action)
end

function Bomb:createFuse(): any
	return Class.make(Bomb.Fuse)
end

function Bomb:onThrow(cell: number)
	if not J.Dungeon.level.pit[cell] and lightingFuse then
		self.fuse = self:createFuse():ignite(self)
		J.Actor.addDelayed(self.fuse, 2)
	end
	Item.onThrow(self, cell)
end

-- doPickUp(hero) picks up at the hero's cell
function Bomb:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if self.fuse ~= nil then
		J.GLog.w(J.Messages.get(self, "snuff_fuse"))
		self.fuse:snuff()
		self.fuse = nil
	end
	return Item.doPickUp(self, hero, pos)
end

function Bomb:explode(cell: number)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	--We're blowing up, so no need for a fuse anymore.
	if self.fuse ~= nil then
		self.fuse:snuff()
		self.fuse = nil
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)

	if self:explodesDestructively() then
		local affectedCells = Class.make(J.ArrayList)
		local affectedChars = Class.make(J.ArrayList)

		local CellEmitter = J.CellEmitter
		if Dungeon.level.heroFOV[cell] then
			CellEmitter.center(cell):burst(J.BlastParticle.FACTORY, 30)
		end

		local terrainAffected = false
		local BArray = J.BArray
		local PathFinder = J.PathFinder
		local explodable = J.JArray.new(Dungeon.level:length(), false)
		BArray.not_(Dungeon.level.solid, explodable)
		BArray.or_(Dungeon.level.flamable, explodable, explodable)
		PathFinder.buildDistanceMap(cell, explodable, self:explosionRange())
		for i = 0, PathFinder.distance.length - 1 do
			if PathFinder.distance[i] ~= J.Jm.INT_MAX then
				affectedCells:add(i)
				local ch = Actor.findChar(i)
				if ch ~= nil then
					affectedChars:add(ch)
				end
			end
		end

		for _, i in affectedCells do
			if Dungeon.level.heroFOV[i] then
				CellEmitter.get(i):burst(J.SmokeParticle.FACTORY, 4)
			end

			if Dungeon.level.flamable[i] then
				Dungeon.level:destroy(i)
				J.GameScene.updateMap(i)
				terrainAffected = true
			end

			--destroys items / triggers bombs caught in the blast.
			local heap = Dungeon.level.heaps:get(i)
			if heap ~= nil then
				heap:explode()
			end
		end

		local Random = J.Random
		for _, ch in affectedChars do
			--if they have already been killed by another bomb
			if not ch:isAlive() then
				continue
			end

			local dmg = Random.NormalIntRange(4 + Dungeon.scalingDepth(), 12 + 3 * Dungeon.scalingDepth())
			dmg -= ch:drRoll()

			if dmg > 0 then
				ch:damage(dmg, self)
			end

			if ch == Dungeon.hero and not ch:isAlive() then
				if Class.isA(self, Bomb.ConjuredBomb) then
					J.Badges.validateDeathFromFriendlyMagic()
				end
				J.GLog.n(J.Messages.get(self, "ondeath"))
				Dungeon.fail(self)
			end
		end

		if terrainAffected then
			Dungeon.observe()
		end
	end
end

function Bomb:isUpgradable(): boolean
	return false
end

function Bomb:isIdentified(): boolean
	return true
end

function Bomb:random(): any
	local r = J.Random.Int(4)
	if r == 0 then
		return Class.make(Bomb.DoubleBomb)
	else
		return self
	end
end

function Bomb:glowing(): any
	if self.fuse == nil then
		return nil
	end
	return Class.make(J.ItemSprite.Glowing, 0xFF0000, J.Jm.f32(0.6))
end

function Bomb:value(): number
	return 15 * self._quantity
end

function Bomb:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local depth = if Dungeon.hero == nil then 1 else Dungeon.scalingDepth()
	local desc = Messages.get(self, "desc", 4 + depth, 12 + 3 * depth)
	if self.fuse == nil then
		return desc .. "\n\n" .. Messages.get(self, "desc_fuse")
	else
		return desc .. "\n\n" .. Messages.get(self, "desc_burning")
	end
end

local FUSE = "fuse"

function Bomb:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(FUSE, self.fuse)
end

function Bomb:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	if bundle:contains(FUSE) then
		self.fuse = bundle:get(FUSE):ignite(self)
		J.Actor.add(self.fuse)
	end
end

--used to track the death from friendly magic badge, if an explosion was conjured by magic
local ConjuredBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Bomb$ConjuredBomb", Bomb)
Bomb.ConjuredBomb = ConjuredBomb

-- ---------- Fuse ----------

local Actor = J.Actor
local Fuse = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Bomb$Fuse", Actor)
Bomb.Fuse = Fuse

function Fuse:init()
	Actor.init(self)
	self._actPriority = Actor.BLOB_PRIO + 1 --after hero, before other actors

	self.bomb = nil
end

function Fuse:ignite(bomb: any): any
	self.bomb = bomb
	return self
end

function Fuse:act(): boolean
	--something caused our bomb to explode early, or be defused. Do nothing.
	if self.bomb.fuse ~= self then
		self:snuff()
		return true
	end

	--look for our bomb, remove it from its heap, and blow it up.
	for _, heap in J.Dungeon.level.heaps:valueList() do
		if heap.items:contains(self.bomb) then
			self:trigger(heap)
			return true
		end
	end

	--can't find our bomb, something must have removed it, do nothing.
	self.bomb.fuse = nil
	self:snuff()
	return true
end

function Fuse:trigger(heap: any)
	heap:remove(self.bomb)
	J.Catalog.countUse(Class.of(self.bomb))
	self.bomb:explode(heap.pos)
	self:snuff()
end

function Fuse:freeze(): boolean
	self.bomb.fuse = nil
	self:snuff()
	return true
end

function Fuse:snuff()
	Actor.remove(self)
end

-- ---------- DoubleBomb ----------

local DoubleBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Bomb$DoubleBomb", Bomb)
Bomb.DoubleBomb = DoubleBomb

function DoubleBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.DBL_BOMB or 0
	self.stackable = false
end

function DoubleBomb:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	local bomb = Class.make(Bomb)
	bomb:quantity(2)
	if bomb:doPickUp(hero, pos) then
		--isaaaaac.... (don't bother doing this when not in english)
		if J.SPDSettings.language() == J.Languages.ENGLISH then
			hero.sprite:showStatus(J.CharSprite.NEUTRAL, "1+1 free!")
		end
		return true
	end
	return false
end

-- ---------- EnhanceBomb ----------

local EnhanceBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Bomb$EnhanceBomb", J.Recipe)
Bomb.EnhanceBomb = EnhanceBomb

local validIngredients: any = nil
-- the static LinkedHashMap `validIngredients`: ingredient class to bomb class
function EnhanceBomb.validIngredients(): any
	if validIngredients == nil then
		local map = Class.make(J.LinkedHashMap)
		map:put(J.PotionOfFrost, J.FrostBomb)
		map:put(J.ScrollOfMirrorImage, J.WoollyBomb)

		map:put(J.PotionOfLiquidFlame, J.Firebomb)
		map:put(J.ScrollOfRage, J.Noisemaker)

		map:put(J.PotionOfInvisibility, J.get("spd/items/bombs/SmokeBomb"))
		map:put(J.ScrollOfRecharging, J.FlashBangBomb)

		map:put(J.PotionOfHealing, J.RegrowthBomb)
		map:put(J.ScrollOfRemoveCurse, J.HolyBomb)

		map:put(J.GooBlob, J.ArcaneBomb)
		map:put(J.MetalShard, J.ShrapnelBomb)
		validIngredients = map
	end
	return validIngredients
end

local costs: any = nil
-- the private static HashMap `bombCosts`
local function bombCosts(): any
	if costs == nil then
		local map = Class.make(J.HashMap)
		map:put(J.FrostBomb, 0)
		map:put(J.WoollyBomb, 0)

		map:put(J.Firebomb, 1)
		map:put(J.Noisemaker, 1)

		map:put(J.get("spd/items/bombs/SmokeBomb"), 2)
		map:put(J.FlashBangBomb, 2)

		map:put(J.RegrowthBomb, 3)
		map:put(J.HolyBomb, 3)

		map:put(J.ArcaneBomb, 6)
		map:put(J.ShrapnelBomb, 6)
		costs = map
	end
	return costs
end

function EnhanceBomb:testIngredients(ingredients: any): boolean
	local bomb = false
	local ingredient = false

	for _, i in ingredients do
		if not i:isIdentified() then
			return false
		end
		if Class.of(i) == Bomb then
			bomb = true
		elseif EnhanceBomb.validIngredients():containsKey(Class.of(i)) then
			ingredient = true
		end
	end

	return bomb and ingredient
end

function EnhanceBomb:cost(ingredients: any): number
	for _, i in ingredients do
		if EnhanceBomb.validIngredients():containsKey(Class.of(i)) then
			return bombCosts():get(EnhanceBomb.validIngredients():get(Class.of(i)))
		end
	end
	return 0
end

function EnhanceBomb:brew(ingredients: any): any
	local result = nil

	for _, i in ingredients do
		i:quantity(i:quantity() - 1)
		if EnhanceBomb.validIngredients():containsKey(Class.of(i)) then
			result = J.Item.newInstance(EnhanceBomb.validIngredients():get(Class.of(i)))
		end
	end

	if Class.isA(result, J.ArcaneBomb) then
		J.Catalog.countUse(J.GooBlob)
	elseif Class.isA(result, J.ShrapnelBomb) then
		J.Catalog.countUse(J.MetalShard)
	end

	return result
end

function EnhanceBomb:sampleOutput(ingredients: any): any
	for _, i in ingredients do
		if EnhanceBomb.validIngredients():containsKey(Class.of(i)) then
			return J.Item.newInstance(EnhanceBomb.validIngredients():get(Class.of(i)))
		end
	end
	return nil
end

return Bomb
