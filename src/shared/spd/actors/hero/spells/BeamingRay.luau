-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/BeamingRay.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedClericSpell = J.TargetedClericSpell
local BeamingRay =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BeamingRay", TargetedClericSpell)

local FlavourBuff = J.FlavourBuff
local BeamingRayBoost =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BeamingRay$BeamingRayBoost", FlavourBuff)
BeamingRay.BeamingRayBoost = BeamingRayBoost
BeamingRayBoost.DURATION = 10

BeamingRay.INSTANCE = Class.make(BeamingRay)

function BeamingRay:icon(): number
	return J.HeroIcon.BEAMING_RAY
end

function BeamingRay:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local points = Dungeon.hero:pointsInTalent(J.Talent.BEAMING_RAY)
	return Messages.get(self, "desc", 4 * points, 30 + 5 * points)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function BeamingRay:targetingFlags(): number
	return J.Ballistica.STOP_TARGET
end

function BeamingRay:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.BEAMING_RAY)
		and (J.PowerOfMany.getPoweredAlly() ~= nil or J.Stasis.getStasisAlly() ~= nil)
end

function BeamingRay:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Stasis = J.Stasis
	local level = Dungeon.level

	local ally = J.PowerOfMany.getPoweredAlly()

	if ally == nil then
		ally = Stasis.getStasisAlly()
		if ally == nil then
			return
		end
		ally.pos = Dungeon.hero.pos --calculate distances using hero pos for stasis allies
	end

	local telePos = target

	if not level:insideMap(telePos) then
		J.GLog.w(J.Messages.get(self, "no_space"))
		return
	end

	if level.solid[telePos] or not level.heroFOV[telePos] or Actor.findChar(telePos) ~= nil then
		telePos = -1
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if
				Actor.findChar(target + i) == nil
				and level.heroFOV[target + i]
				and (level.passable[target + i] or (ally.flying and level.avoid[target + i]))
			then
				if
					telePos == -1
					or level:trueDistance(telePos, ally.pos) > level:trueDistance(target + i, ally.pos)
				then
					telePos = target + i
				end
			end
		end
	end

	if telePos == -1 then
		J.GLog.w(J.Messages.get(self, "no_space"))
		return
	end

	local range = 4 * hero:pointsInTalent(J.Talent.BEAMING_RAY)
	if Char.hasProp(ally, Char.Property.IMMOVABLE) then
		range = range // 2
	end

	if level:distance(ally.pos, telePos) > range then
		J.GLog.w(J.Messages.get(self, "out_of_range"))
		return
	end

	local chTarget = nil
	if Actor.findChar(target) ~= nil and Actor.findChar(target).alignment == Char.Alignment.ENEMY then
		chTarget = Actor.findChar(target)
		if hero.subClass == J.HeroSubClass.PRIEST then
			J.Buff.affect(chTarget, J.GuidingLight.Illuminated)
		end
	end

	local Sample = J.Sample
	if ally == Stasis.getStasisAlly() then
		ally.pos = telePos
		J.GameScene.add(ally)
		hero:buff(Stasis.StasisBuff):detach()
		hero.sprite.parent:add(
			Class.make(J.Beam.SunRay, hero.sprite:center(), J.DungeonTilemap.raisedTileCenterToWorld(telePos))
		)
		Sample.INSTANCE:play(J.Assets.Sounds.RAY)
		if ally:buff(J.LifeLink) ~= nil then
			J.Buff.prolong(Dungeon.hero, J.LifeLink, ally:buff(J.LifeLink):cooldown()).object = ally:id()
		end
	else
		hero.sprite.parent:add(
			Class.make(J.Beam.SunRay, ally.sprite:center(), J.DungeonTilemap.raisedTileCenterToWorld(telePos))
		)
		Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	end

	hero.sprite:zap(telePos)
	J.ScrollOfTeleportation.appear(ally, telePos)

	if chTarget == nil then
		for _, ch in Actor.chars() do
			if ch.alignment == Char.Alignment.ENEMY and level:distance(ch.pos, telePos) <= 4 then
				if
					chTarget == nil
					or level:trueDistance(chTarget.pos, ally.pos) < level:trueDistance(ch.pos, ally.pos)
				then
					chTarget = ch
				end
			end
		end
	end

	if chTarget ~= nil then
		if Class.isA(ally, J.DirectableAlly) then
			ally:targetChar(chTarget)
		elseif Class.isA(ally, J.Mob) then
			ally:aggro(chTarget)
		end
		FlavourBuff.prolong(ally, BeamingRayBoost, BeamingRayBoost.DURATION).object = chTarget:id()
	else
		if Class.isA(ally, J.DirectableAlly) then
			ally:clearDefensingPos()
		end
		--just the buff with no target
		FlavourBuff.prolong(ally, BeamingRayBoost, BeamingRayBoost.DURATION)
	end

	hero:spendAndNext(J.Actor.TICK)

	Dungeon.observe()
	J.GameScene.updateFog()

	self:onSpellCast(tome, hero)
end

-- ---------- BeamingRayBoost ----------

function BeamingRayBoost:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.object = 0
end

local OBJECT = "object"

function BeamingRayBoost:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(OBJECT, self.object)
end

function BeamingRayBoost:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
end

function BeamingRayBoost:icon(): number
	return J.BuffIndicator.HOLY_WEAPON
end

function BeamingRayBoost:iconFadePercent(): number
	return math.max(0, f32(f32(BeamingRayBoost.DURATION - self:visualcooldown()) / BeamingRayBoost.DURATION))
end

return BeamingRay
