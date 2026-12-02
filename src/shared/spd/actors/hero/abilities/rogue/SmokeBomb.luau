-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/rogue/SmokeBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its simple name is shared with the bomb items/bombs/SmokeBomb: reach this one as
-- J.get("spd/actors/hero/abilities/rogue/SmokeBomb"). The nested NinjaLog and NinjaLogSprite are
-- fields of it.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local SmokeBomb =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.SmokeBomb", ArmorAbility)

local NPC = J.NPC
local NinjaLog =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.SmokeBomb$NinjaLog", NPC)
SmokeBomb.NinjaLog = NinjaLog

local MobSprite = J.MobSprite
local NinjaLogSprite = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.SmokeBomb$NinjaLogSprite",
	MobSprite
)
SmokeBomb.NinjaLogSprite = NinjaLogSprite

function SmokeBomb:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 50
end

function SmokeBomb:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function SmokeBomb:useTargeting(): boolean
	return false
end

function SmokeBomb:chargeUse(hero: any): number
	local Talent = J.Talent
	if not hero:hasTalent(Talent.SHADOW_STEP) or hero.invisible <= 0 then
		return ArmorAbility.chargeUse(self, hero)
	else
		--reduced charge use by 16%/30%/41%/50%
		return f32(ArmorAbility.chargeUse(self, hero) * 0.84 ^ hero:pointsInTalent(Talent.SHADOW_STEP))
	end
end

function SmokeBomb:activate(armor: any, hero: any, target: number?)
	if target ~= nil then
		local Dungeon = J.Dungeon
		local Actor = J.Actor
		local Char = J.Char
		local Buff = J.Buff
		local Talent = J.Talent
		local PathFinder = J.PathFinder
		local Speck = J.Speck

		if target ~= hero.pos and hero.rooted then
			J.PixelScene.shake(1, 1)
			return
		end

		PathFinder.buildDistanceMap(hero.pos, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil), 6)

		if
			PathFinder.distance[target] == Jm.INT_MAX
			or not Dungeon.level.heroFOV[target]
			or (target ~= hero.pos and Actor.findChar(target) ~= nil)
		then
			J.GLog.w(J.Messages.get(self, "fov"))
			return
		end

		armor.charge = f32(armor.charge - self:chargeUse(hero))
		J.Item.updateQuickslot()

		local shadowStepping = hero.invisible > 0 and hero:hasTalent(Talent.SHADOW_STEP)

		if not shadowStepping then
			for _, mob in Dungeon.level.mobs:toArray() do
				if Dungeon.level:adjacent(mob.pos, hero.pos) and mob.alignment ~= Char.Alignment.ALLY then
					Buff.prolong(mob, J.Blindness, f32(J.Blindness.DURATION / 2))
					if mob.state == mob.HUNTING then
						mob.state = mob.WANDERING
					end
					mob.sprite:emitter():burst(Speck.factory(Speck.LIGHT), 4)
				end
			end

			if hero:hasTalent(Talent.BODY_REPLACEMENT) then
				for _, ch in Actor.chars() do
					if Class.isA(ch, NinjaLog) then
						ch:die(nil)
					end
				end

				local n = Class.make(NinjaLog)
				n.pos = hero.pos
				J.GameScene.add(n)
				Dungeon.level:occupyCell(n)
			end

			if hero:hasTalent(Talent.HASTY_RETREAT) then
				--effectively 1/2/3/4 turns
				local duration = f32(f32(0.67) + hero:pointsInTalent(Talent.HASTY_RETREAT))
				Buff.affect(hero, J.Haste, duration)
				Buff.affect(hero, J.Invisibility, duration)
			end
		end

		J.CellEmitter.get(hero.pos):burst(Speck.factory(Speck.WOOL), 10)
		J.ScrollOfTeleportation.appear(hero, target)
		J.Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
		Dungeon.level:occupyCell(hero)
		Dungeon.observe()
		J.GameScene.updateFog()

		if not shadowStepping then
			hero:spendAndNext(Actor.TICK)
		else
			hero:next()
		end
	end
end

function SmokeBomb:icon(): number
	return J.HeroIcon.SMOKE_BOMB
end

function SmokeBomb:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.HASTY_RETREAT, Talent.BODY_REPLACEMENT, Talent.SHADOW_STEP, Talent.HEROIC_ENERGY)
end

-- ---------- NinjaLog ----------

function NinjaLog:init()
	NPC.init(self)
	local Char = J.Char
	local Dungeon = J.Dungeon

	self.spriteClass = NinjaLogSprite
	self._defenseSkill = 0

	self._properties:add(Char.Property.INORGANIC) --wood is organic, but this is accurate for game logic

	self.alignment = Char.Alignment.ALLY

	self.HT = 20
	if Dungeon.hero ~= nil then
		self.HT *= Dungeon.hero:pointsInTalent(J.Talent.BODY_REPLACEMENT)
	end
	self.HP = self.HT

	self.immunities:add(J.Dread)
	self.immunities:add(J.Terror)
	self.immunities:add(J.Amok)
	self.immunities:add(J.Charm)
	self.immunities:add(J.Sleep)
	self.immunities:add(J.AllyBuff)
end

function NinjaLog:drRoll(): number
	local dr = NPC.drRoll(self)

	local points = J.Dungeon.hero:pointsInTalent(J.Talent.BODY_REPLACEMENT)
	dr += J.Random.NormalIntRange(points, 3 * points)

	return dr
end

-- ---------- NinjaLogSprite ----------

function NinjaLogSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.NINJA_LOG)

	local frames = Class.make(J.TextureFilm, self._texture, 11, 12)

	local Animation = J.MovieClip.Animation
	self._idle = Class.make(Animation, 0, true)
	self._idle:frames(frames, 0)

	self.run = self._idle:clone()
	self._attack = self._idle:clone()
	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 1, 2, 3, 4)

	self:play(self._idle)
end

function NinjaLogSprite:showAlert()
	--do nothing
end

function NinjaLogSprite:blood(): number
	return 0xFF966400
end

return SmokeBomb
