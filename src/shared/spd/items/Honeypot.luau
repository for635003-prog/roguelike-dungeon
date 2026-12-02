-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Honeypot.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(bee) puts the bee on the level while no scene is up (docs/PORTING.md section 9).
-- ShatteredPot's two private findBees overloads are the locals findBeesAt(pot, pos) and
-- findBeesHeldBy(pot, holder).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Honeypot = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Honeypot", Item)

Honeypot.AC_SHATTER = "SHATTER"

-- GameScene.add(Mob): the level's mobs while no scene is up
local function addMob(mob: any)
	J.GameScene.add(mob)
end

function Honeypot:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.HONEYPOT or 0

	self._defaultAction = Item.AC_THROW
	self.usesTargeting = true

	self.stackable = true
end

function Honeypot:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Honeypot.AC_SHATTER)
	return actions
end

function Honeypot:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Honeypot.AC_SHATTER then
		hero.sprite:zap(hero.pos)

		self:detach(hero.belongings.backpack)
		J.Catalog.countUse(Class.of(self))

		local item = self:shatter(hero, hero.pos)
		if not item:collect() then
			J.Dungeon.level:drop(item, hero.pos)
			if Class.isA(item, Honeypot.ShatteredPot) then
				item:dropPot(hero, hero.pos)
			end
		end

		hero:next()
	end
end

function Honeypot:onThrow(cell: number)
	local Dungeon = J.Dungeon
	if Dungeon.level.pit[cell] then
		Item.onThrow(self, cell)
	else
		J.Catalog.countUse(Class.of(self))
		Dungeon.level:drop(self:shatter(nil, cell), cell)
	end
end

function Honeypot:shatter(owner: any, pos: number): any
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Sample = J.Sample

	if Dungeon.level.heroFOV[pos] then
		Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
		J.Splash.at(pos, 0xffd500, 5)
	end

	local newPos = pos
	if Actor.findChar(pos) ~= nil then
		local candidates = Class.make(J.ArrayList)

		for _, n in J.PathFinder.NEIGHBOURS4 do
			local c = pos + n
			if not Dungeon.level.solid[c] and Actor.findChar(c) == nil then
				candidates:add(c)
			end
		end

		newPos = if candidates:size() > 0 then J.Random.element(candidates) else -1
	end

	if newPos ~= -1 then
		local bee = Class.make(J.Bee)
		bee:spawn(Dungeon.scalingDepth())
		bee:setPotInfo(pos, owner)
		bee.HP = bee.HT
		bee.pos = newPos

		addMob(bee)
		if newPos ~= pos then
			Actor.add(Class.make(J.Pushing, bee, pos, newPos))
		end

		if bee.sprite ~= nil then
			bee.sprite:alpha(0)
			bee.sprite.parent:add(Class.make(J.AlphaTweener, bee.sprite, 1, J.Jm.f32(0.15)))
		end

		Sample.INSTANCE:play(J.Assets.Sounds.BEE)
		return Class.make(Honeypot.ShatteredPot)
	else
		return self
	end
end

function Honeypot:isUpgradable(): boolean
	return false
end

function Honeypot:isIdentified(): boolean
	return true
end

function Honeypot:value(): number
	return 30 * self._quantity
end

-- ---------- ShatteredPot ----------

--The bee's broken 'home', all this item does is let its bee know where it is, and who owns it (if anyone).
local ShatteredPot = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Honeypot$ShatteredPot", Item)
Honeypot.ShatteredPot = ShatteredPot

function ShatteredPot:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.SHATTPOT or 0
	self.stackable = true
end

local findBeesAt, findBeesHeldBy, updateBee

function ShatteredPot:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if Item.doPickUp(self, hero, pos) then
		self:pickupPot(hero)
		return true
	else
		return false
	end
end

function ShatteredPot:doDrop(hero: any)
	Item.doDrop(self, hero)
	self:dropPot(hero, hero.pos)
end

function ShatteredPot:onThrow(cell: number)
	Item.onThrow(self, cell)
	self:dropPot(Item.curUser, cell)
end

function ShatteredPot:pickupPot(holder: any)
	for _, bee in findBeesAt(self, holder.pos) do
		updateBee(bee, -1, holder)
	end
end

function ShatteredPot:dropPot(holder: any, dropPos: number)
	for _, bee in findBeesHeldBy(self, holder) do
		updateBee(bee, dropPos, nil)
	end
end

function ShatteredPot:movePot(oldpos: number, movePos: number)
	for _, bee in findBeesAt(self, oldpos) do
		updateBee(bee, movePos, nil)
	end
end

function ShatteredPot:destroyPot(potPos: number)
	for _, bee in findBeesAt(self, potPos) do
		updateBee(bee, -1, nil)
	end
end

updateBee = function(bee: any, cell: number, holder: any)
	if bee ~= nil and bee.alignment == J.Char.Alignment.ENEMY then
		bee:setPotInfo(cell, holder)
	end
end

--returns up to quantity bees which match the current pot Pos
findBeesAt = function(pot: any, potPos: number): any
	local bees = Class.make(J.ArrayList)
	for _, c in J.Actor.chars() do
		if Class.isA(c, J.Bee) and c:potPos() == potPos then
			bees:add(c)
			if bees:size() >= pot._quantity then
				break
			end
		end
	end

	return bees
end

--returns up to quantity bees which match the current pot holder
findBeesHeldBy = function(pot: any, potHolder: any): any
	local bees = Class.make(J.ArrayList)
	for _, c in J.Actor.chars() do
		if Class.isA(c, J.Bee) and c:potHolderID() == potHolder:id() then
			bees:add(c)
			if bees:size() >= pot._quantity then
				break
			end
		end
	end

	return bees
end

function ShatteredPot:isUpgradable(): boolean
	return false
end

function ShatteredPot:isIdentified(): boolean
	return true
end

function ShatteredPot:value(): number
	return 5 * self._quantity
end

return Honeypot
