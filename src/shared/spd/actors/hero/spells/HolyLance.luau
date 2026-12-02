-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/HolyLance.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedClericSpell = J.TargetedClericSpell
local HolyLance =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyLance", TargetedClericSpell)

local Item = J.Item
local HolyLanceVFX =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyLance$HolyLanceVFX", Item)
HolyLance.HolyLanceVFX = HolyLanceVFX

local FlavourBuff = J.FlavourBuff
local LanceCooldown =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyLance$LanceCooldown", FlavourBuff)
HolyLance.LanceCooldown = LanceCooldown

HolyLance.INSTANCE = Class.make(HolyLance)

function HolyLance:icon(): number
	return J.HeroIcon.HOLY_LANCE
end

-- Math.round(27.5f + 27.5f*points)
local function maxDmg(points: number): number
	return Jm.round(f32(27.5 + f32(27.5 * points)))
end

function HolyLance:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local points = Dungeon.hero:pointsInTalent(J.Talent.HOLY_LANCE)
	local min = 15 + 15 * points
	local max = maxDmg(points)
	return Messages.get(self, "desc", min, max)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function HolyLance:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.HOLY_LANCE)
		and hero:buff(LanceCooldown) == nil
end

function HolyLance:chargeUse(_hero: any): number
	return 3
end

function HolyLance:targetingFlags(): number
	return J.Ballistica.PROJECTILE
end

function HolyLance:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Actor = J.Actor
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

	hero.sprite:zap(target)
	hero:busy()

	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.ZAP)

	local MissileSprite = J.MissileSprite
	local enemy = Actor.findChar(aim.collisionPos)
	if enemy ~= nil then
		hero.sprite.parent:recycle(MissileSprite):reset(hero.sprite, enemy.sprite, Class.make(HolyLanceVFX), function()
			local Dungeon = J.Dungeon
			local Char = J.Char
			local Random = J.Random
			local points = Dungeon.hero:pointsInTalent(J.Talent.HOLY_LANCE)
			local min = 15 + 15 * points
			local max = maxDmg(points)
			if Char.hasProp(enemy, Char.Property.UNDEAD) or Char.hasProp(enemy, Char.Property.DEMONIC) then
				min = max
			end
			enemy:damage(J.Hero.heroDamageIntRange(min, max), self)
			Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, Random.Float(f32(0.8), 1))
			Sample.INSTANCE:play(J.Assets.Sounds.HIT_STAB, 1, Random.Float(f32(0.8), 1))

			if enemy:isActive() then
				J.Buff.affect(enemy, J.GuidingLight.Illuminated)
			end

			enemy.sprite:burst(0xFFFFFFFF, 10)
			hero:spendAndNext(1)
			self:onSpellCast(tome, hero)
			FlavourBuff.affect(hero, LanceCooldown, 30)
		end)
	else
		hero.sprite.parent:recycle(MissileSprite):reset(hero.sprite, target, Class.make(HolyLanceVFX), function()
			J.Splash.at(target, 0xFFFFFFFF, 10)
			J.Dungeon.level:pressCell(aim.collisionPos)
			hero:spendAndNext(1)
			self:onSpellCast(tome, hero)
			FlavourBuff.affect(hero, LanceCooldown, 30)
		end)
	end
end

-- ---------- HolyLanceVFX ----------

function HolyLanceVFX:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.THROWING_SPIKE
end

function HolyLanceVFX:glowing(): any
	return Class.make(J.ItemSprite.Glowing, 0xFFFFFF, 0.1)
end

function HolyLanceVFX:emitter(): any
	local emitter = Class.make(J.Emitter)
	emitter:pos(5, 5, 0, 0)
	emitter.fillTarget = false
	emitter:pour(J.SparkParticle.FACTORY, 0.025)
	return emitter
end

-- ---------- LanceCooldown ----------

function LanceCooldown:icon(): number
	return J.BuffIndicator.TIME
end

function LanceCooldown:tintIcon(icon: any)
	icon:hardlight(f32(0.67), f32(0.67), 0)
end

function LanceCooldown:iconFadePercent(): number
	return math.max(0, f32(self:visualcooldown() / 30))
end

return HolyLance
