-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfBlastWave.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- throwChar moves the char in the callback of a Pushing, an effect actor that calls it when its
-- animation ends. Until the effects package is ported, the push is an actor with Pushing's priority
-- that calls the callback when it acts (`pushActor`, docs/PORTING.md section 9): it carries
-- Pushing's `ch`, `from`, `to` and `callback`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfBlastWave = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfBlastWave", DamageWand)

local Knockback = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfBlastWave$Knockback")
WandOfBlastWave.Knockback = Knockback

local FlavourBuff = J.FlavourBuff
local BWaveOnHitTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfBlastWave$BWaveOnHitTracker", FlavourBuff)
WandOfBlastWave.BWaveOnHitTracker = BWaveOnHitTracker

function WandOfBlastWave:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_BLAST_WAVE

	self._collisionProperties = J.Ballistica.PROJECTILE
end

function WandOfBlastWave:minAt(lvl: number): number
	return 1 + lvl
end

function WandOfBlastWave:maxAt(lvl: number): number
	return 3 + 3 * lvl
end

function WandOfBlastWave:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local Ballistica = J.Ballistica
	local Char = J.Char
	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	WandOfBlastWave.BlastWave.blast(bolt.collisionPos)

	--presses all tiles in the AOE first, with the exception of tengu dart traps
	local TenguDartTrap = J.TenguDartTrap
	for _, i in PathFinder.NEIGHBOURS9 do
		if not Class.isA(Dungeon.level.traps:get(bolt.collisionPos + i), TenguDartTrap) then
			Dungeon.level:pressCell(bolt.collisionPos + i)
		end
	end

	--throws other chars around the center.
	for _, i in PathFinder.NEIGHBOURS8 do
		local ch = Actor.findChar(bolt.collisionPos + i)

		if ch ~= nil then
			self:wandProc(ch, self:chargesPerCast())
			if ch.alignment ~= Char.Alignment.ALLY then
				ch:damage(self:damageRoll(), self)
			end

			--do not push chars that are dieing over a pit, or that move due to the damage
			if (ch:isAlive() or ch.flying or not Dungeon.level.pit[ch.pos]) and ch.pos == bolt.collisionPos + i then
				local trajectory = Class.make(Ballistica, ch.pos, ch.pos + i, Ballistica.MAGIC_BOLT)
				local strength = Jm.round(f32(f32(1.5) + f32(self:buffedLvl() / 2)))
				WandOfBlastWave.throwChar(ch, trajectory, strength, false, true, self)
			end
		end
	end

	--throws the char at the center of the blast
	local ch = Actor.findChar(bolt.collisionPos)
	if ch ~= nil then
		self:wandProc(ch, self:chargesPerCast())
		ch:damage(self:damageRoll(), self)

		--do not push chars that are dieing over a pit, or that move due to the damage
		if
			(ch:isAlive() or ch.flying or not Dungeon.level.pit[ch.pos])
			and bolt.path:size() > bolt.dist + 1
			and ch.pos == bolt.collisionPos
		then
			local trajectory = Class.make(Ballistica, ch.pos, bolt.path:get(bolt.dist + 1), Ballistica.MAGIC_BOLT)
			local strength = self:buffedLvl() + 3
			WandOfBlastWave.throwChar(ch, trajectory, strength, false, true, self)
		end
	end
end

-- Actor.add(new Pushing(ch, from, to, callback))
local function pushActor(ch: any, from: number, to: number, callback: () -> ())
	local Actor = J.Actor
	Actor.add(Class.make(J.Pushing, ch, from, to, callback))
end
WandOfBlastWave.pushActor = pushActor

function WandOfBlastWave.throwChar(
	ch: any,
	trajectory: any,
	power: number,
	closeDoors: boolean,
	collideDmg: boolean,
	cause: any
)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Property = Char.Property
	if ch:properties():contains(Property.BOSS) then
		power = (power + 1) // 2
	end

	local dist = math.min(trajectory.dist, power)

	local collided = dist == trajectory.dist

	if dist <= 0 or ch.rooted or ch:properties():contains(Property.IMMOVABLE) then
		return
	end

	--large characters cannot be moved into non-open space
	if Char.hasProp(ch, Property.LARGE) then
		for i = 1, dist do
			if not Dungeon.level.openSpace[trajectory.path:get(i)] then
				dist = i - 1
				collided = true
				break
			end
		end
	end

	if Actor.findChar(trajectory.path:get(dist)) ~= nil then
		dist -= 1
		collided = true
	end

	if dist < 0 then
		return
	end

	local newPos = trajectory.path:get(dist)

	if newPos == ch.pos then
		return
	end

	local finalDist = dist
	local finalCollided = collided and collideDmg
	local initialpos = ch.pos

	pushActor(ch, ch.pos, newPos, function()
		if initialpos ~= ch.pos or Actor.findChar(newPos) ~= nil then
			--something caused movement or added chars before pushing resolved, cancel to be safe.
			ch.sprite:place(ch.pos)
			return
		end
		local oldPos = ch.pos
		ch.pos = newPos
		if finalCollided and ch:isActive() then
			ch:damage(J.Random.NormalIntRange(finalDist, 2 * finalDist), Class.make(Knockback))
			if ch:isActive() then
				local Paralysis = J.Paralysis
				Paralysis.prolong(ch, Paralysis, f32(1 + f32(finalDist / 2)))
			elseif ch == Dungeon.hero then
				if Class.isA(cause, J.Wand) or Class.isA(cause, J.Weapon.Enchantment) then
					J.Badges.validateDeathFromFriendlyMagic()
				end
				J.GLog.n(J.Messages.get(WandOfBlastWave, "knockback_ondeath"))
				Dungeon.fail(cause)
			end
		end
		if closeDoors and Dungeon.level.map[oldPos] == J.Terrain.OPEN_DOOR then
			J.Door.leave(oldPos)
		end
		Dungeon.level:occupyCell(ch)
		if ch == Dungeon.hero then
			Dungeon.observe()
			J.GameScene.updateFog()
		elseif Dungeon.level.heroFOV[initialpos] ~= Dungeon.level.heroFOV[newPos] then
			Dungeon.observe()
		end
	end)
end

function WandOfBlastWave:onHit(_staff: any, attacker: any, defender: any, _damage: number)
	local Paralysis = J.Paralysis
	if defender:buff(Paralysis) ~= nil and defender:buff(BWaveOnHitTracker) == nil then
		defender:buff(Paralysis):detach()
		local dmg = J.Hero.heroDamageIntRange(8 + 2 * self:buffedLvl(), 12 + 3 * self:buffedLvl())
		defender:damage(Jm.round(f32(J.Wand.procChanceMultiplier(attacker) * dmg)), self)
		WandOfBlastWave.BlastWave.blast(defender.pos)
		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)

		--brief immunity, to prevent stacking absurd damage with it with things like para gas
		J.Buff.prolong(defender, BWaveOnHitTracker, 3)
	end
end

function WandOfBlastWave:upgradeStat2(level: number): string?
	return tostring(3 + level)
end

function WandOfBlastWave:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(curUser.sprite.parent, MagicMissile.FORCE, curUser.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfBlastWave:staffFx(particle: any)
	particle:color(0x664422)
	particle.am = f32(0.6)
	particle:setLifespan(3)
	particle.speed:polar(J.Random.Float(J.PointF.PI2), f32(0.3))
	particle:setSize(1, 2)
	particle:radiateXY(f32(2.5))
end

-- ---------- BlastWave ----------

local Image = J.Image
local BlastWave = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfBlastWave$BlastWave", Image)
WandOfBlastWave.BlastWave = BlastWave

local TIME_TO_FADE = f32(0.2)

function BlastWave:init()
	local Effects = J.Effects
	Image.init(self, Effects.get(Effects.Type.RIPPLE))
	self.time = 0
	self.size = 0
	self.origin:set(f32(self._width / 2), f32(self._height / 2))
end

function BlastWave:reset(pos: number, size: number)
	self:revive()

	local Dungeon = J.Dungeon
	local SIZE = J.DungeonTilemap.SIZE
	self.x = f32((pos % Dungeon.level:width()) * SIZE + f32((SIZE - self._width) / 2))
	self.y = f32((pos // Dungeon.level:width()) * SIZE + f32((SIZE - self._height) / 2))

	self:resetColor()
	self.scale:set(0)

	self.time = TIME_TO_FADE
	self.size = size
end

function BlastWave:update()
	Image.update(self)

	self.time = f32(self.time - J.Game.elapsed)
	if self.time <= 0 then
		self:kill()
	else
		local p = f32(self.time / TIME_TO_FADE)
		self:alpha(p)
		local s = f32(f32(1 - p) * self.size)
		self.scale.x = s
		self.scale.y = s
	end
end

-- blast(pos), blast(pos, radius) and blast(pos, radius, hardLight)
function BlastWave.blast(pos: number, radius: number?, hardLight: number?)
	local parent = J.Dungeon.hero.sprite.parent
	local b = parent:recycle(BlastWave)
	parent:bringToFront(b)
	b:reset(pos, if radius == nil then 3 else radius)
	if hardLight ~= nil and hardLight ~= -1 then
		b:hardlight(hardLight)
	end
end

return WandOfBlastWave
