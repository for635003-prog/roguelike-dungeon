-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Dewdrop.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Item = J.Item
local Dewdrop = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Dewdrop", Item)

function Dewdrop:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.DEWDROP or 0

	self.stackable = true
	self.dropsDownHeap = true
end

function Dewdrop:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end

	local flask = hero.belongings:getItem(J.Waterskin)
	J.Catalog.setSeen(Class.of(self))
	J.Statistics.itemTypesDiscovered:add(Class.of(self))

	if flask ~= nil and not flask:isFull() then
		flask:collectDew(self)
		J.GameScene.pickUp(self, pos)
	else
		local terr = J.Dungeon.level.map[pos]
		local Terrain = J.Terrain
		if
			not Dewdrop.consumeDew(
				1,
				hero,
				terr == Terrain.ENTRANCE
					or terr == Terrain.ENTRANCE_SP
					or terr == Terrain.EXIT
					or terr == Terrain.UNLOCKED_EXIT
			)
		then
			return false
		else
			J.Catalog.countUse(Class.of(self))
		end
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.DEWDROP)
	hero:spendAndNext(self:pickupDelay())

	return true
end

function Dewdrop.consumeDew(quantity: number, hero: any, force: boolean): boolean
	--20 drops for a full heal
	local effect = Jm.round(f32(f32(hero.HT * f32(0.05)) * quantity))

	local heal = math.min(hero.HT - hero.HP, effect)

	local shield = 0
	local Talent = J.Talent
	local Barrier = J.Barrier
	if hero:hasTalent(Talent.SHIELDING_DEW) then
		--When vial is present, this allocates exactly as much of the effect as is needed
		-- to get to 100% HP, and the rest is then given as shielding (without the vial boost)
		if quantity > 1 and heal < effect and J.VialOfBlood.delayBurstHealing() then
			heal = Jm.round(f32(heal / J.VialOfBlood.totalHealMultiplier()))
		end

		shield = effect - heal

		local maxShield = Jm.round(f32(f32(hero.HT * f32(0.2)) * hero:pointsInTalent(Talent.SHIELDING_DEW)))
		local curShield = 0
		if hero:buff(Barrier) ~= nil then
			curShield = hero:buff(Barrier):shielding()
		end
		shield = math.min(shield, maxShield - curShield)
	end

	if heal > 0 or shield > 0 then
		local CharSprite = J.CharSprite
		local FloatingText = J.FloatingText
		if heal > 0 and quantity > 1 and J.VialOfBlood.delayBurstHealing() then
			local healing = J.Buff.affect(hero, J.Healing)
			healing:setHeal(heal, 0, J.VialOfBlood.maxHealPerTurn(), true)
		else
			hero.HP += heal
			if heal > 0 then
				hero.sprite:showStatusWithIcon(CharSprite.POSITIVE, string.format("%d", heal), FloatingText.HEALING)
			end
		end

		if shield > 0 then
			J.Buff.affect(hero, J.Barrier):incShield(shield)
			hero.sprite:showStatusWithIcon(CharSprite.POSITIVE, string.format("%d", shield), FloatingText.SHIELDING)
		end
	elseif not force then
		J.GLog.i(J.Messages.get(Dewdrop, "already_full"))
		return false
	end

	return true
end

function Dewdrop:isUpgradable(): boolean
	return false
end

function Dewdrop:isIdentified(): boolean
	return true
end

--max of one dew in a stack

function Dewdrop:merge(other: any): any
	if self:isSimilar(other) then
		self._quantity = 1
		other._quantity = 0
	end
	return self
end

function Dewdrop:quantity(value: number?): any
	if value == nil then
		return Item.quantity(self)
	end
	self._quantity = math.min(value, 1)
	return self
end

return Dewdrop
