-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfDisintegration.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfDisintegration =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfDisintegration", DamageWand)

function WandOfDisintegration:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_DISINTEGRATION

	self._collisionProperties = J.Ballistica.WONT_STOP
end

function WandOfDisintegration:minAt(lvl: number): number
	return 2 + lvl
end

function WandOfDisintegration:maxAt(lvl: number): number
	return 8 + 4 * lvl
end

function WandOfDisintegration:targetingPos(user: any, dst: number): number
	if not self.cursed or not self.cursedKnown then
		return dst
	else
		return DamageWand.targetingPos(self, user, dst)
	end
end

function WandOfDisintegration:distance(): number
	return self:buffedLvl() * 2 + 6
end

function WandOfDisintegration:onZap(beam: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Random = J.Random
	local level = Dungeon.level

	local terrainAffected = false

	local lvlBuffed = self:buffedLvl()

	local maxDistance = math.min(self:distance(), beam.dist)

	local chars = Class.make(J.ArrayList)

	local _web = level.blobs:get(J.Web)

	local Mob = J.Mob
	local CellEmitter = J.CellEmitter
	local PurpleParticle = J.PurpleParticle
	local terrainPassed, terrainBonus = 2, 0
	for _, c in beam:subPath(1, maxDistance) do
		local ch = Actor.findChar(c)
		if ch ~= nil then
			--we don't want to count passed terrain after the last enemy hit. That would be a lot of bonus levels.
			--terrainPassed starts at 2, equivalent of rounding up when /3 for integer arithmetic.
			terrainBonus += terrainPassed // 3
			terrainPassed = terrainPassed % 3

			-- selene: allow(empty_if)
			if Class.isA(ch, Mob) and ch.state == ch.PASSIVE and not (level.mapped[c] or level.visited[c]) then
				--avoid harming undiscovered passive chars
			else
				chars:add(ch)
			end
		end

		if level.solid[c] then
			terrainPassed += 1
		end

		if level.flamable[c] then
			level:destroy(c)
			J.GameScene.updateMap(c)
			terrainAffected = true
		end

		CellEmitter.center(c):burst(PurpleParticle.BURST, Random.IntRange(1, 2))
	end

	if terrainAffected then
		Dungeon.observe()
	end

	local lvl = lvlBuffed + (chars:size() - 1) + terrainBonus
	for _, ch in chars do
		self:wandProc(ch, self:chargesPerCast())
		ch:damage(self:damageRoll(lvl), self)
		ch.sprite:centerEmitter():burst(PurpleParticle.BURST, Random.IntRange(1, 2))
		ch.sprite:flash()
	end
end

function WandOfDisintegration:onHit(_staff: any, _attacker: any, _defender: any, _damage: number)
	--no direct effect, see magesStaff.reachfactor
end

function WandOfDisintegration:upgradeStat2(level: number): string?
	return tostring(6 + level * 2)
end

function WandOfDisintegration:fx(beam: any, callback: () -> ())
	local curUser = J.Item.curUser
	local cell = beam.path:get(math.min(beam.dist, self:distance()))
	local ray = Class.make(J.Beam.DeathRay, curUser.sprite:center(), J.DungeonTilemap.raisedTileCenterToWorld(cell))
	curUser.sprite.parent:add(ray)
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	callback()
end

function WandOfDisintegration:staffFx(particle: any)
	particle:color(0x220022)
	particle.am = f32(0.6)
	particle:setLifespan(1)
	particle.acc:set(10, -10)
	particle:setSize(f32(0.5), 3)
	particle:shuffleXY(1)
end

return WandOfDisintegration
