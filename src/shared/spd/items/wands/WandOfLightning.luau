-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfLightning.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Lightning and its Arcs are made as the original makes them: every Arc's constructor draws two
-- Random.Float from the game's generator.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfLightning = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLightning", DamageWand)

function WandOfLightning:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_LIGHTNING

	self.affected = Class.make(J.ArrayList)

	self.arcs = Class.make(J.ArrayList)
end

function WandOfLightning:minAt(lvl: number): number
	return 5 + lvl
end

function WandOfLightning:maxAt(lvl: number): number
	return 10 + 5 * lvl
end

function WandOfLightning:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local curUser = J.Item.curUser
	local affected = self.affected
	local LightningCharge = WandOfLightning.LightningCharge

	for _, ch in affected:clone() do
		-- selene: allow(if_same_then_else)
		if ch ~= curUser and ch.alignment == curUser.alignment and ch.pos ~= bolt.collisionPos then
			affected:remove(ch)
		elseif ch:buff(LightningCharge) ~= nil then
			affected:remove(ch)
		end
	end

	--lightning deals less damage per-target, the more targets that are hit.
	local multiplier = f32(f32(0.4) + f32(f32(0.6) / affected:size()))
	--if the main target is in water, all affected take full damage
	if Dungeon.level.water[bolt.collisionPos] then
		multiplier = 1
	end

	local SparkParticle = J.SparkParticle
	for _, ch in affected do
		if ch == Dungeon.hero then
			J.PixelScene.shake(2, f32(0.3))
		end
		ch.sprite:centerEmitter():burst(SparkParticle.FACTORY, 3)
		ch.sprite:flash()

		self:wandProc(ch, self:chargesPerCast())
		if ch == curUser and ch:isAlive() then
			ch:damage(Jm.round(f32(f32(self:damageRoll() * multiplier) * f32(0.5))), self)
			if not curUser:isAlive() then
				J.Badges.validateDeathFromFriendlyMagic()
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(self, "ondeath"))
			end
		else
			ch:damage(Jm.round(f32(self:damageRoll() * multiplier)), self)
		end
	end
end

function WandOfLightning:onHit(_staff: any, attacker: any, _defender: any, _damage: number)
	-- lvl 0 - 25%
	-- lvl 1 - 40%
	-- lvl 2 - 50%
	local procChance =
		f32(f32(f32(self:buffedLvl() + 1) / f32(self:buffedLvl() + 4)) * J.Wand.procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local LightningCharge = WandOfLightning.LightningCharge
		J.FlavourBuff.prolong(attacker, LightningCharge, f32(powerMulti * LightningCharge.DURATION))
		attacker.sprite:centerEmitter():burst(J.SparkParticle.FACTORY, 10)
		attacker.sprite:flash()
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end
end

function WandOfLightning:arc(ch: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local curUser = J.Item.curUser

	local dist = if Dungeon.level.water[ch.pos] then 2 else 1

	if curUser:buff(WandOfLightning.LightningCharge) ~= nil then
		dist += 1
	end

	local hitThisArc = Class.make(J.ArrayList)
	PathFinder.buildDistanceMap(ch.pos, J.BArray.not_(Dungeon.level.solid, nil), dist)
	local distance = PathFinder.distance
	for i = 0, distance.length - 1 do
		if distance[i] < Jm.INT_MAX then
			local n = Actor.findChar(i)
			if n == Dungeon.hero and distance[i] > 1 then
				--the hero is only zapped if they are adjacent
				continue
			elseif n ~= nil and not self.affected:contains(n) then
				hitThisArc:add(n)
			end
		end
	end

	self.affected:addAll(hitThisArc)
	for _, hit in hitThisArc do
		self.arcs:add(Class.make(J.Lightning.Arc, ch.sprite:center(), hit.sprite:center()))
		self:arc(hit)
	end
end

function WandOfLightning:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	self.affected:clear()
	self.arcs:clear()

	local cell = bolt.collisionPos

	local ch = J.Actor.findChar(cell)
	if ch ~= nil then
		if Class.isA(ch, J.DwarfKing) then
			J.Statistics.qualifiedForBossChallengeBadge = false
		end

		self.affected:add(ch)
		self.arcs:add(Class.make(J.Lightning.Arc, curUser.sprite:center(), ch.sprite:center()))
		self:arc(ch)
	else
		self.arcs:add(
			Class.make(
				J.Lightning.Arc,
				curUser.sprite:center(),
				J.DungeonTilemap.raisedTileCenterToWorld(bolt.collisionPos)
			)
		)
		J.CellEmitter.center(cell):burst(J.SparkParticle.FACTORY, 3)
	end

	--don't want to wait for the effect before processing damage.
	curUser.sprite.parent:addToFront(Class.make(J.Lightning, self.arcs, nil))
	J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	callback()
end

function WandOfLightning:staffFx(particle: any)
	local Random = J.Random
	particle:color(0xFFFFFF)
	particle.am = f32(0.6)
	particle:setLifespan(f32(0.6))
	particle.acc:set(0, 10)
	particle.speed:polar(-Random.Float(f32(3.1415926)), 6)
	particle:setSize(0, f32(1.5))
	particle.sizeJitter = 1
	particle:shuffleXY(1)
	local dst = Random.Float(1)
	particle.x = f32(particle.x - dst)
	particle.y = f32(particle.y + dst)
end

-- ---------- LightningCharge ----------

local FlavourBuff = J.FlavourBuff
local LightningCharge =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLightning$LightningCharge", FlavourBuff)
WandOfLightning.LightningCharge = LightningCharge

LightningCharge.DURATION = 10

function LightningCharge:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function LightningCharge:icon(): number
	return J.BuffIndicator.IMBUE
end

function LightningCharge:tintIcon(icon: any)
	icon:hardlight(1, 1, 0)
end

return WandOfLightning
