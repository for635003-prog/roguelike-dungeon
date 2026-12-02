-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfDragonsBreath.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The protected static identifiedByUse is PotionOfDragonsBreath.identifiedByUse. The private field
-- `targeter`, an anonymous CellSelector.Listener with two fields of its own, is made per potion as
-- the original's field initializer makes it. The confirm window is an anonymous WndOptions with
-- onSelect and onBackPressed assigned on the instance.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfDragonsBreath =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfDragonsBreath", ExoticPotion)

PotionOfDragonsBreath.identifiedByUse = false

local newTargeter

function PotionOfDragonsBreath:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_DRGBREATH

	self.targeter = newTargeter(self)
end

--need to override drink so that time isn't spent right away
function PotionOfDragonsBreath:drink(hero: any)
	if not self:isKnown() then
		self:identify()
		J.Item.curItem = self:detach(hero.belongings.backpack)
		PotionOfDragonsBreath.identifiedByUse = true
	else
		PotionOfDragonsBreath.identifiedByUse = false
	end

	J.GameScene.selectCell(self.targeter)
end

-- the breath itself: what the bolt's callback does once it lands
local function breathe(this: any, bolt: any, cone: any)
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local GameScene = J.GameScene
	local Blob, Fire = J.Blob, J.Fire
	local Buff = J.Buff
	local Item = J.Item

	local adjacentCells = Class.make(J.ArrayList)
	for _, cell in cone.cells do
		--ignore caster cell
		if cell == bolt.sourcePos then
			continue
		end

		--knock doors open
		if Dungeon.level.map[cell] == Terrain.DOOR then
			J.Level.set(cell, Terrain.OPEN_DOOR)
			GameScene.updateMap(cell)
		end

		--only ignite cells directly near caster if they are flammable
		if Dungeon.level:adjacent(bolt.sourcePos, cell) and not Dungeon.level.flamable[cell] then
			adjacentCells:add(cell)
		else
			GameScene.add(Blob.seed(cell, 5, Fire))
		end

		local ch = J.Actor.findChar(cell)
		if ch ~= nil then
			Buff.affect(ch, J.Burning):reignite(ch)
			Buff.prolong(ch, J.Cripple, 5)
		end
	end

	--ignite cells that share a side with an adjacent cell, are flammable, and are further from the source pos
	--This prevents short-range casts not igniting barricades or bookshelves
	for _, cell in adjacentCells do
		for _, i in J.PathFinder.NEIGHBOURS4 do
			if
				Dungeon.level:trueDistance(cell + i, bolt.sourcePos)
					> Dungeon.level:trueDistance(cell, bolt.sourcePos)
				and Dungeon.level.flamable[cell + i]
				and Blob.volumeAt(cell + i, Fire) == 0
			then
				GameScene.add(Blob.seed(cell + i, 5, Fire))
			end
		end
	end

	local curUser = Item.curUser
	curUser:spendAndNext(1)

	if not this.anonymous then
		J.Catalog.countUse(PotionOfDragonsBreath)
		if J.Random.Float() < this.talentChance then
			J.Talent.onPotionUsed(curUser, curUser.pos, this.talentFactor)
		end
	end
end

function newTargeter(this: any): any
	local Listener = J.CellSelector.Listener
	local t = Class.make(Listener)

	t.showingWindow = false
	t.potionAlreadyUsed = false

	t.onSelect = function(self: any, cell: number?)
		if self.showingWindow then
			return
		end
		if self.potionAlreadyUsed then
			self.potionAlreadyUsed = false
			return
		end

		local Item = J.Item
		local Messages = J.Messages
		if cell == nil and PotionOfDragonsBreath.identifiedByUse then
			self.showingWindow = true
			J.ShatteredPixelDungeon.runOnRenderThread(function()
				local wnd = Class.make(
					J.WndOptions,
					Class.make(J.ItemSprite, this),
					Messages.titleCase(this:name()),
					Messages.get(ExoticPotion, "warning"),
					Messages.get(ExoticPotion, "yes"),
					Messages.get(ExoticPotion, "no")
				)
				wnd.onSelect = function(_w: any, index: number)
					self.showingWindow = false
					if index == 0 then
						Item.curUser:spendAndNext(1)
						PotionOfDragonsBreath.identifiedByUse = false
					elseif index == 1 then
						J.GameScene.selectCell(this.targeter)
					end
				end
				wnd.onBackPressed = function(_w: any) end
				J.GameScene.show(wnd)
			end)
		elseif cell ~= nil then
			local curUser = Item.curUser
			if not PotionOfDragonsBreath.identifiedByUse then
				Item.curItem:detach(curUser.belongings.backpack)
			end
			self.potionAlreadyUsed = true
			PotionOfDragonsBreath.identifiedByUse = false
			curUser:busy()
			local Sample = J.Sample
			Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
			curUser.sprite:operate(curUser.pos, function()
				curUser = Item.curUser
				curUser.sprite:idle()
				curUser.sprite:zap(cell)
				Sample.INSTANCE:play(J.Assets.Sounds.BURNING)

				local Ballistica = J.Ballistica
				local bolt = Class.make(Ballistica, curUser.pos, cell, Ballistica.WONT_STOP)

				local maxDist = 6
				local dist = math.min(bolt.dist, maxDist)

				local cone = Class.make(
					J.ConeAOE,
					bolt,
					6,
					60,
					bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET, Ballistica.IGNORE_SOFT_SOLID)
				)

				local MagicMissile = J.MagicMissile
				--cast to cells at the tip, rather than all cells, better performance.
				for _, ray in cone.outerRays do
					curUser.sprite.parent
						:recycle(MagicMissile)
						:reset(MagicMissile.FIRE_CONE, curUser.sprite, ray.path:get(ray.dist), nil)
				end

				MagicMissile.boltFromChar(
					curUser.sprite.parent,
					MagicMissile.FIRE_CONE,
					curUser.sprite,
					bolt.path:get(dist // 2),
					function()
						breathe(this, bolt, cone)
					end
				)
			end)
		end
	end

	t.prompt = function(_self: any): string
		return J.Messages.get(PotionOfDragonsBreath, "prompt")
	end

	return t
end

return PotionOfDragonsBreath
