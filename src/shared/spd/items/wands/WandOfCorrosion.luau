-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfCorrosion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(Blob) adds the gas as an actor (and its sprite when a scene is up): without
-- GameScene, Actor.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Wand = J.Wand
local WandOfCorrosion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfCorrosion", Wand)

function WandOfCorrosion:init()
	Wand.init(self)
	self._image = J.ItemSpriteSheet.WAND_CORROSION

	local Ballistica = J.Ballistica
	self._collisionProperties = bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID)
end

function WandOfCorrosion:onZap(bolt: any)
	local Actor = J.Actor
	local gas = J.Blob.seed(bolt.collisionPos, 50 + 10 * self:buffedLvl(), J.CorrosiveGas)
	local Speck = J.Speck
	J.CellEmitter.get(bolt.collisionPos):burst(Speck.factory(Speck.CORROSION), 10)
	gas:setStrength(2 + self:buffedLvl(), Class.of(self))
	J.GameScene.add(gas)
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)

	local DwarfKing = J.DwarfKing
	for _, i in J.PathFinder.NEIGHBOURS9 do
		local ch = Actor.findChar(bolt.collisionPos + i)
		if ch ~= nil then
			self:wandProc(ch, self:chargesPerCast())

			if i == 0 and Class.isA(ch, DwarfKing) then
				J.Statistics.qualifiedForBossChallengeBadge = false
			end
		end
	end

	if Actor.findChar(bolt.collisionPos) == nil then
		J.Dungeon.level:pressCell(bolt.collisionPos)
	end
end

function WandOfCorrosion:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(
		curUser.sprite.parent,
		MagicMissile.CORROSION,
		curUser.sprite,
		bolt.collisionPos,
		callback
	)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfCorrosion:onHit(_staff: any, attacker: any, defender: any, _damage: number)
	local level = math.max(0, self:buffedLvl())

	-- lvl 0 - 33%
	-- lvl 1 - 50%
	-- lvl 2 - 60%
	local procChance = f32(f32(f32(level + 1) / f32(level + 3)) * Wand.procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local Ooze = J.Ooze
		J.Buff.affect(defender, Ooze):set(f32(Ooze.DURATION * powerMulti))
		J.CellEmitter.center(defender.pos):burst(J.CorrosionParticle.SPLASH, 5)
	end
end

function WandOfCorrosion:staffFx(particle: any)
	particle:color(J.ColorMath.random(0xAAAAAA, 0xFF8800))
	particle.am = f32(0.6)
	particle:setLifespan(1)
	particle.acc:set(0, 20)
	particle:setSize(f32(0.5), 3)
	particle:shuffleXY(1)
end

function WandOfCorrosion:statsDesc(): string
	if self.levelKnown then
		return J.Messages.get(self, "stats_desc", 2 + self:buffedLvl())
	else
		return J.Messages.get(self, "stats_desc", 2)
	end
end

function WandOfCorrosion:upgradeStat1(level: number): string?
	return tostring(level + 2)
end

function WandOfCorrosion:upgradeStat2(level: number): string?
	return J.Messages.decimalFormat("#.##x", f32(1 + f32(f32(0.2) * level)))
end

return WandOfCorrosion
