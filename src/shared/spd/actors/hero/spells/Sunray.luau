-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Sunray.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedClericSpell = J.TargetedClericSpell
local Sunray = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Sunray", TargetedClericSpell)

local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local SunRayUsedTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Sunray$SunRayUsedTracker", Buff)
Sunray.SunRayUsedTracker = SunRayUsedTracker
local SunRayRecentlyBlindedTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Sunray$SunRayRecentlyBlindedTracker",
	FlavourBuff
)
Sunray.SunRayRecentlyBlindedTracker = SunRayRecentlyBlindedTracker

Sunray.INSTANCE = Class.make(Sunray)

function Sunray:icon(): number
	return J.HeroIcon.SUNRAY
end

function Sunray:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local two = Dungeon.hero:pointsInTalent(J.Talent.SUNRAY) == 2
	local min = if two then 6 else 4
	local max = if two then 12 else 8
	local dur = if two then 6 else 4
	return Messages.get(self, "desc", min, max, dur)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function Sunray:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.SUNRAY)
end

function Sunray:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Actor = J.Actor
	local Char = J.Char
	local Talent = J.Talent
	local aim = Class.make(J.Ballistica, hero.pos, target, self:targetingFlags())

	if Actor.findChar(aim.collisionPos) == hero then
		J.GLog.i(J.Messages.get(J.Wand, "self_target"))
		return
	end

	if Actor.findChar(aim.collisionPos) ~= nil then
		J.QuickSlotButton.target(Actor.findChar(aim.collisionPos))
	else
		J.QuickSlotButton.target(Actor.findChar(target))
	end

	hero:busy()
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	hero.sprite:zap(target)

	hero.sprite.parent:add(
		Class.make(J.Beam.SunRay, hero.sprite:center(), J.DungeonTilemap.raisedTileCenterToWorld(aim.collisionPos))
	)
	Sample.INSTANCE:play(J.Assets.Sounds.RAY)

	local ch = Actor.findChar(aim.collisionPos)
	if ch ~= nil then
		ch.sprite:burst(0xFFFFFF44, 5)

		if Char.hasProp(ch, Char.Property.UNDEAD) or Char.hasProp(ch, Char.Property.DEMONIC) then
			if hero:pointsInTalent(Talent.SUNRAY) == 2 then
				ch:damage(12, self)
			else
				ch:damage(8, self)
			end
		else
			if hero:pointsInTalent(Talent.SUNRAY) == 2 then
				ch:damage(J.Hero.heroDamageIntRange(6, 12), self)
			else
				ch:damage(J.Hero.heroDamageIntRange(4, 8), self)
			end
		end

		if ch:isAlive() then
			local dur = f32(2 + f32(2 * hero:pointsInTalent(Talent.SUNRAY)))
			if ch:buff(J.Blindness) ~= nil and ch:buff(SunRayRecentlyBlindedTracker) ~= nil then
				Buff.prolong(ch, J.Paralysis, dur)
				ch:buff(SunRayRecentlyBlindedTracker):detach()
			elseif ch:buff(SunRayUsedTracker) == nil then
				Buff.prolong(ch, J.Blindness, dur)
				Buff.prolong(ch, SunRayRecentlyBlindedTracker, dur)
				Buff.affect(ch, SunRayUsedTracker)
			end
			if hero.subClass == J.HeroSubClass.PRIEST then
				Buff.affect(ch, J.GuidingLight.Illuminated)
			end
		end
	end

	hero:spend(1)
	hero:next()

	self:onSpellCast(tome, hero)
end

return Sunray
