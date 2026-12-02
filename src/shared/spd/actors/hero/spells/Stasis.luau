-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Stasis.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local Stasis = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Stasis", ClericSpell)

local FlavourBuff = J.FlavourBuff
local StasisBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Stasis$StasisBuff", FlavourBuff)
Stasis.StasisBuff = StasisBuff

Stasis.INSTANCE = Class.make(Stasis)

function Stasis:icon(): number
	return J.HeroIcon.STASIS
end

function Stasis:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	return Messages.get(self, "desc", 30 + 30 * Dungeon.hero:pointsInTalent(J.Talent.STASIS))
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function Stasis:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.STASIS)
		and (J.PowerOfMany.getPoweredAlly() ~= nil or hero:buff(StasisBuff) ~= nil)
end

function Stasis:chargeUse(hero: any): number
	if hero:buff(StasisBuff) ~= nil then
		return 0
	end
	return 2
end

function Stasis:onCast(tome: any, hero: any)
	self:onSpellCast(tome, hero)

	if hero:buff(StasisBuff) ~= nil then
		hero.sprite:operate(hero.pos)
		hero:buff(StasisBuff):act()
		return
	end

	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local Actor = J.Actor
	local MagicMissile = J.MagicMissile

	local ally = J.PowerOfMany.getPoweredAlly()
	hero.sprite:zap(ally.pos)
	MagicMissile.boltFromChar(hero.sprite.parent, MagicMissile.LIGHT_MISSILE, ally.sprite, hero.pos, nil)

	local buffs = ally:buffs()
	Actor.remove(ally)
	ally.sprite:killAndErase()
	ally.sprite = nil
	Dungeon.level.mobs:remove(ally)
	for _, b in buffs do
		if b.type == Buff.buffType.POSITIVE or b.revivePersists then
			ally:add(b)
		end
	end
	ally:clearTime()

	Buff.prolong(hero, StasisBuff, 30 + 30 * hero:pointsInTalent(J.Talent.STASIS)).stasisAlly = ally

	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	local LifeLink = J.LifeLink
	if hero:buff(LifeLink) ~= nil and hero:buff(LifeLink).object == ally:id() then
		hero:buff(LifeLink):detach()
	end

	hero:spendAndNext(Actor.TICK)
	Dungeon.observe()
	J.GameScene.updateFog()
end

function Stasis.getStasisAlly(): any
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Dungeon.hero:buff(StasisBuff) ~= nil then
		return Dungeon.hero:buff(StasisBuff).stasisAlly
	end
	return nil
end

-- ---------- StasisBuff ----------

function StasisBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.stasisAlly = nil
end

function StasisBuff:icon(): number
	return J.BuffIndicator.MANY_POWER
end

function StasisBuff:iconFadePercent(): number
	local duration = 30 + 30 * J.Dungeon.hero:pointsInTalent(J.Talent.STASIS)
	return math.max(0, f32(f32(duration - self:visualcooldown()) / duration))
end

function StasisBuff:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc", Messages.titleCase(self.stasisAlly:name()), self:dispTurns())
end

function StasisBuff:act(): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local Random = J.Random
	local stasisAlly = self.stasisAlly

	local spawnPoints = Class.make(J.ArrayList)
	for i = 0, PathFinder.NEIGHBOURS8.length - 1 do
		local p = self.target.pos + PathFinder.NEIGHBOURS8[i]
		if
			Actor.findChar(p) == nil
			and (Dungeon.level.passable[p] or (stasisAlly.flying and Dungeon.level.avoid[p]))
		then
			spawnPoints:add(p)
		end
	end

	if spawnPoints:isEmpty() then
		spawnPoints:add(self.target.pos + PathFinder.NEIGHBOURS8[Random.Int(8)])
	end

	stasisAlly.pos = Random.element(spawnPoints)
	J.GameScene.add(stasisAlly)

	if Class.isA(stasisAlly, J.DirectableAlly) then
		stasisAlly:clearDefensingPos()
	end

	local LifeLink = J.LifeLink
	if stasisAlly:buff(LifeLink) ~= nil then
		J.Buff.prolong(Dungeon.hero, LifeLink, stasisAlly:buff(LifeLink):cooldown()).object = stasisAlly:id()
	end

	J.ScrollOfTeleportation.appear(stasisAlly, stasisAlly.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	return FlavourBuff.act(self)
end

local ALLY = "ally"

function StasisBuff:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(ALLY, self.stasisAlly)
end

function StasisBuff:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.stasisAlly = bundle:get(ALLY)
end

return Stasis
