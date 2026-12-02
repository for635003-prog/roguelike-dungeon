-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/WaterOfHealth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local WellWater = J.WellWater
local WaterOfHealth = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.WaterOfHealth", WellWater)

-- VialOfBlood.delayBurstHealing()
local function delayBurstHealing(): boolean
	return J.VialOfBlood.delayBurstHealing()
end

function WaterOfHealth:affectHero(hero: any): boolean
	if not hero:isAlive() then
		return false
	end

	local Speck = J.Speck
	local CellEmitter = J.CellEmitter

	J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)

	J.PotionOfHealing.cure(hero)
	hero.belongings:uncurseEquipped()
	local Hunger = J.Hunger
	hero:buff(Hunger):satisfy(Hunger.STARVING)

	if delayBurstHealing() then
		local healing = J.Buff.affect(hero, J.Healing)
		healing:setHeal(hero.HT, 0, J.VialOfBlood.maxHealPerTurn(), true)
	else
		hero.HP = hero.HT
		hero.sprite:emitter():start(Speck.factory(Speck.HEALING), 0.4, 4)
		hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, string.format("%d", hero.HT), J.FloatingText.HEALING)
	end

	CellEmitter.get(hero.pos):start(J.ShaftParticle.FACTORY, 0.2, 3)

	J.Dungeon.hero:interrupt()

	J.GLog.p(J.Messages.get(self, "procced"))

	return true
end

function WaterOfHealth:affectItem(item: any, pos: number): any
	local Speck = J.Speck
	local CellEmitter = J.CellEmitter
	local Sample = J.Sample
	local Assets = J.Assets

	if Class.isA(item, J.Waterskin) and not item:isFull() then
		item:fill()
		CellEmitter.get(pos):start(Speck.factory(Speck.HEALING), 0.4, 4)
		Sample.INSTANCE:play(Assets.Sounds.DRINK)
		return item
	elseif Class.isA(item, J.Ankh) and not item:isBlessed() then
		item:bless()
		CellEmitter.get(pos):start(Speck.factory(Speck.LIGHT), 0.2, 3)
		Sample.INSTANCE:play(Assets.Sounds.DRINK)
		return item
	elseif J.ScrollOfRemoveCurse.uncursable(item) then
		if J.ScrollOfRemoveCurse.uncurse(nil, item) then
			CellEmitter.get(pos):start(J.ShadowParticle.UP, 0.05, 10)
		end
		Sample.INSTANCE:play(Assets.Sounds.DRINK)
		return item
	end
	return nil
end

function WaterOfHealth:landmark(): any
	return J.Notes.Landmark.WELL_OF_HEALTH
end

function WaterOfHealth:use(emitter: any)
	WellWater.use(self, emitter)
	local Speck = J.Speck
	emitter:start(Speck.factory(Speck.HEALING), 0.5, 0)
end

function WaterOfHealth:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return WaterOfHealth
