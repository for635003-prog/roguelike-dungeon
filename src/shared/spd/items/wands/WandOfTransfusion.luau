-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfTransfusion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfTransfusion =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfTransfusion", DamageWand)

function WandOfTransfusion:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_TRANSFUSION

	self._collisionProperties = J.Ballistica.PROJECTILE

	self.freeCharge = false
end

function WandOfTransfusion:minAt(level: number): number
	return 3 + level
end

function WandOfTransfusion:maxAt(level: number): number
	return 6 + 2 * level
end

function WandOfTransfusion:onZap(beam: any)
	local Buff = J.Buff
	local Char = J.Char
	local curUser = J.Item.curUser
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	local Speck = J.Speck

	for _, c in beam:subPath(0, beam.dist) do
		J.CellEmitter.center(c):burst(J.BloodParticle.BURST, 1)
	end

	local cell = beam.collisionPos

	local ch = J.Actor.findChar(cell)

	if Class.isA(ch, J.Mob) then
		self:wandProc(ch, self:chargesPerCast())

		--this wand does different things depending on the target.

		--heals/shields an ally or a charmed enemy while damaging self
		if ch.alignment == Char.Alignment.ALLY or ch:buff(J.Charm) ~= nil then
			-- 5% of max hp
			local selfDmg = Jm.round(f32(curUser.HT * f32(0.05)))

			local healing = selfDmg + 3 * self:buffedLvl()
			local shielding = (ch.HP + healing) - ch.HT
			if shielding > 0 then
				healing -= shielding
				Buff.affect(ch, J.Barrier):setShield(shielding)
			else
				shielding = 0
			end

			ch.HP += healing

			ch.sprite:emitter():burst(Speck.factory(Speck.HEALING), 2 + self:buffedLvl() // 2)
			if healing > 0 then
				ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(healing), FloatingText.HEALING)
			end
			if shielding > 0 then
				ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(shielding), FloatingText.SHIELDING)
			end

			if not self.freeCharge then
				self:damageHero(selfDmg)
			else
				self.freeCharge = false
			end

		--for enemies...
		--(or for mimics which are hiding, special case)
		elseif ch.alignment == Char.Alignment.ENEMY or Class.isA(ch, J.Mimic) then
			--grant a self-shield, and...
			Buff.affect(curUser, J.Barrier):setShield(5 + self:buffedLvl())
			curUser.sprite:showStatusWithIcon(
				CharSprite.POSITIVE,
				tostring(5 + self:buffedLvl()),
				FloatingText.SHIELDING
			)

			--charms living enemies
			if not ch:properties():contains(Char.Property.UNDEAD) then
				local Charm = J.Charm
				local charm = Buff.affect(ch, Charm, f32(Charm.DURATION / 2))
				charm.object = curUser:id()
				charm.ignoreHeroAllies = true
				ch.sprite:centerEmitter():start(Speck.factory(Speck.HEART), f32(0.2), 3)

			--harms the undead
			else
				ch:damage(self:damageRoll(), self)
				ch.sprite:emitter():start(J.ShadowParticle.UP, f32(0.05), 10 + self:buffedLvl())
				J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
			end
		end
	end
end

--this wand costs health too
function WandOfTransfusion:damageHero(damage: number)
	local curUser = J.Item.curUser
	curUser:damage(damage, self)

	if not curUser:isAlive() then
		J.Badges.validateDeathFromFriendlyMagic()
		J.Dungeon.fail(self)
		J.GLog.n(J.Messages.get(self, "ondeath"))
	end
end

function WandOfTransfusion:onHit(_staff: any, attacker: any, defender: any, _damage: number)
	local Charm = J.Charm
	if defender:buff(Charm) ~= nil and defender:buff(Charm).object == attacker:id() then
		--grants a free use of the staff and shields self
		self.freeCharge = true
		local shieldToGive = Jm.round(f32((2 * (5 + self:buffedLvl())) * J.Wand.procChanceMultiplier(attacker)))
		J.Buff.affect(attacker, J.Barrier):setShield(shieldToGive)
		attacker.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shieldToGive), J.FloatingText.SHIELDING)
		J.GLog.p(J.Messages.get(self, "charged"))
		attacker.sprite:emitter():burst(J.BloodParticle.BURST, 20)
	end
end

function WandOfTransfusion:fx(beam: any, callback: () -> ())
	local curUser = J.Item.curUser
	local ray = Class.make(
		J.Beam.HealthRay,
		curUser.sprite:center(),
		J.DungeonTilemap.raisedTileCenterToWorld(beam.collisionPos)
	)
	curUser.sprite.parent:add(ray)
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	callback()
end

function WandOfTransfusion:staffFx(particle: any)
	particle:color(0xCC0000)
	particle.am = f32(0.6)
	particle:setLifespan(1)
	particle.speed:polar(J.Random.Float(J.PointF.PI2), 2)
	particle:setSize(1, 2)
	particle:radiateXY(f32(0.5))
end

local function selfDamage(): number
	local hero = J.Dungeon.hero
	return if hero ~= nil then Jm.round(f32(hero.HT * f32(0.05))) else 1
end

function WandOfTransfusion:statsDesc(): string
	local selfDMG = selfDamage()
	if self.levelKnown then
		return J.Messages.get(
			self,
			"stats_desc",
			selfDMG,
			selfDMG + 3 * self:buffedLvl(),
			5 + self:buffedLvl(),
			self:min(),
			self:max()
		)
	else
		return J.Messages.get(self, "stats_desc", selfDMG, selfDMG, 5, self:min(0), self:max(0))
	end
end

function WandOfTransfusion:upgradeStat1(level: number): string?
	return tostring(selfDamage() + 3 * level)
end

function WandOfTransfusion:upgradeStat2(level: number): string?
	return tostring(5 + level)
end

function WandOfTransfusion:upgradeStat3(level: number): string?
	return DamageWand.upgradeStat1(self, level) --damage
end

local FREECHARGE = "freecharge"

function WandOfTransfusion:restoreFromBundle(bundle: any)
	DamageWand.restoreFromBundle(self, bundle)
	self.freeCharge = bundle:getBoolean(FREECHARGE)
end

function WandOfTransfusion:storeInBundle(bundle: any)
	DamageWand.storeInBundle(self, bundle)
	bundle:put(FREECHARGE, self.freeCharge)
end

return WandOfTransfusion
