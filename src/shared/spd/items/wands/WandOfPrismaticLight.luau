-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfPrismaticLight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfPrismaticLight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfPrismaticLight", DamageWand)

function WandOfPrismaticLight:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_PRISMATIC_LIGHT

	self._collisionProperties = J.Ballistica.MAGIC_BOLT
end

function WandOfPrismaticLight:minAt(lvl: number): number
	return 1 + lvl
end

function WandOfPrismaticLight:maxAt(lvl: number): number
	return 5 + 3 * lvl
end

function WandOfPrismaticLight:onZap(beam: any)
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local curUser = J.Item.curUser
	self:affectMap(beam)

	if Dungeon.level.viewDistance < 6 then
		if Dungeon.isChallenged(J.Challenges.DARKNESS) then
			Buff.prolong(curUser, J.Light, 2 + self:buffedLvl())
		else
			Buff.prolong(curUser, J.Light, 10 + self:buffedLvl() * 5)
		end
	end

	local ch = J.Actor.findChar(beam.collisionPos)
	if ch ~= nil then
		self:wandProc(ch, self:chargesPerCast())
		self:affectTarget(ch)
	end
end

function WandOfPrismaticLight:affectTarget(ch: any)
	local dmg = self:damageRoll()
	local Property = J.Char.Property

	--three in (5+lvl) chance of failing
	if J.Random.Int(5 + self:buffedLvl()) >= 3 then
		J.Buff.prolong(ch, J.Blindness, f32(2 + f32(self:buffedLvl() * f32(0.333))))
		local Speck = J.Speck
		ch.sprite:emitter():burst(Speck.factory(Speck.LIGHT), 6)
	end

	if ch:properties():contains(Property.DEMONIC) or ch:properties():contains(Property.UNDEAD) then
		ch.sprite:emitter():start(J.ShadowParticle.UP, f32(0.05), 10 + self:buffedLvl())
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)

		ch:damage(Jm.round(f32(dmg * f32(1.333))), self)
	else
		ch.sprite:centerEmitter():burst(J.RainbowParticle.BURST, 10 + self:buffedLvl())

		ch:damage(dmg, self)
	end
end

function WandOfPrismaticLight:affectMap(beam: any)
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Terrain = J.Terrain
	local GameScene = J.GameScene
	local noticed = false
	for _, c in beam:subPath(0, beam.dist) do
		if not level:insideMap(c) then
			continue
		end
		for _, n in J.PathFinder.NEIGHBOURS9 do
			local cell = c + n

			if level.discoverable[cell] then
				level.mapped[cell] = true
			end

			local terr = level.map[cell]
			if bit32.band(Terrain.flags[terr], Terrain.SECRET) ~= 0 then
				level:discover(cell)

				GameScene.discoverTile(cell, terr)
				J.ScrollOfMagicMapping.discover(cell)

				noticed = true
			end
		end

		J.CellEmitter.center(c):burst(J.RainbowParticle.BURST, J.Random.IntRange(1, 2))
	end
	if noticed then
		J.Sample.INSTANCE:play(J.Assets.Sounds.SECRET)
	end

	GameScene.updateFog()
end

function WandOfPrismaticLight:upgradeStat2(level: number): string?
	return J.Messages.decimalFormat("#", f32(100 * f32(1 - f32(3 / f32(5 + level))))) .. "%"
end

function WandOfPrismaticLight:upgradeStat3(level: number): string?
	if J.Dungeon.isChallenged(J.Challenges.DARKNESS) then
		return tostring(2 + level)
	else
		return tostring(10 + 5 * level)
	end
end

function WandOfPrismaticLight:fx(beam: any, callback: () -> ())
	local curUser = J.Item.curUser
	local ray = Class.make(
		J.Beam.LightRay,
		curUser.sprite:center(),
		J.DungeonTilemap.raisedTileCenterToWorld(beam.collisionPos)
	)
	curUser.sprite.parent:add(ray)
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	callback()
end

function WandOfPrismaticLight:onHit(staff: any, attacker: any, defender: any, _damage: number)
	--cripples enemy
	J.Buff.prolong(defender, J.Cripple, Jm.round(f32((1 + staff:buffedLvl()) * J.Wand.procChanceMultiplier(attacker))))
end

function WandOfPrismaticLight:staffFx(particle: any)
	local Random = J.Random
	particle:color(Random.Int(0x1000000))
	particle.am = f32(0.5)
	particle:setLifespan(1)
	particle.speed:polar(Random.Float(J.PointF.PI2), 2)
	particle:setSize(1, 2)
	particle:radiateXY(f32(0.5))
end

return WandOfPrismaticLight
