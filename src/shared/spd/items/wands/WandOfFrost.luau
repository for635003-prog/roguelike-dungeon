-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfFrost.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous FlavourBuff of onHit is a FlavourBuff with its act assigned on the instance
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfFrost = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfFrost", DamageWand)

function WandOfFrost:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_FROST
end

function WandOfFrost:minAt(lvl: number): number
	return 2 + lvl
end

function WandOfFrost:maxAt(lvl: number): number
	return 8 + 5 * lvl
end

function WandOfFrost:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Buff = J.Buff
	local Random = J.Random

	local heap = level.heaps:get(bolt.collisionPos)
	if heap ~= nil then
		heap:freeze()
	end

	local fire = level.blobs:get(J.Fire)
	if fire ~= nil and fire.volume > 0 then
		fire:clear(bolt.collisionPos)
	end

	local EternalFire = J.MagicalFireRoom.EternalFire
	local eternalFire = if EternalFire ~= nil then level.blobs:get(EternalFire) else nil
	if eternalFire ~= nil and eternalFire.volume > 0 then
		eternalFire:clear(bolt.collisionPos)
		--bolt ends 1 tile short of fire, so check next tile too
		if bolt.path:size() > bolt.dist + 1 then
			eternalFire:clear(bolt.path:get(bolt.dist + 1))
		end
	end

	local ch = J.Actor.findChar(bolt.collisionPos)
	if ch ~= nil then
		local damage = self:damageRoll()

		if ch:buff(J.Frost) ~= nil then
			return --do nothing, can't affect a frozen target
		end
		local Chill = J.Chill
		if ch:buff(Chill) ~= nil then
			--6.67% less damage per turn of chill remaining, to a max of 10 turns (50% dmg)
			local chillturns = math.min(10, ch:buff(Chill):cooldown())
			damage = Jm.toInt(Jm.round(damage * f32(0.9333) ^ chillturns))
		else
			ch.sprite:burst(0xFF99CCFF, self:buffedLvl() // 2 + 2)
		end

		self:wandProc(ch, self:chargesPerCast())
		ch:damage(damage, self)
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, f32(f32(1.1) * Random.Float(f32(0.87), f32(1.15))))

		if ch:isAlive() then
			if level.water[ch.pos] then
				Buff.affect(ch, Chill, 4 + self:buffedLvl())
			else
				Buff.affect(ch, Chill, 2 + self:buffedLvl())
			end
		end
	else
		level:pressCell(bolt.collisionPos)
	end
end

function WandOfFrost:upgradeStat2(level: number): string?
	return tostring(2 + level)
end

function WandOfFrost:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(curUser.sprite.parent, MagicMissile.FROST, curUser.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfFrost:onHit(_staff: any, attacker: any, defender: any, _damage: number)
	local chill = defender:buff(J.Chill)

	if chill ~= nil then
		--1/9 at 2 turns of chill, scaling to 9/9 at 10 turns
		local procChance = f32((Jm.toInt(math.floor(chill:cooldown())) - 1) / f32(9))
		procChance = f32(procChance * J.Wand.procChanceMultiplier(attacker))

		if J.Random.Float() < procChance then
			local powerMulti = math.max(1, procChance)

			--need to delay this through an actor so that the freezing isn't broken by taking damage from the staff hit.
			local FlavourBuff = J.FlavourBuff
			local b = Class.make(FlavourBuff)
			b._actPriority = J.Actor.VFX_PRIO
			b.act = function(this: any): boolean
				local Frost = J.Frost
				J.Buff.affect(this.target, Frost, Jm.round(f32(Frost.DURATION * powerMulti)))
				return FlavourBuff.act(this)
			end
			b:attachTo(defender)
		end
	end
end

function WandOfFrost:staffFx(particle: any)
	local Random = J.Random
	particle:color(0x88CCFF)
	particle.am = f32(0.6)
	particle:setLifespan(2)
	local angle = Random.Float(J.PointF.PI2)
	particle.speed:polar(angle, 2)
	particle.acc:set(0, 1)
	particle:setSize(0, f32(1.5))
	particle:radiateXY(Random.Float(1))
end

return WandOfFrost
