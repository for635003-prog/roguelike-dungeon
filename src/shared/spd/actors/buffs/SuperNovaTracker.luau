-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/SuperNovaTracker.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Halo's fields `radius` and `brightness` share their names with its methods, so NovaVFX reads them
-- as `_radius` and `_brightness` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local SuperNovaTracker = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.SuperNovaTracker", Buff)

local DIST = 8

local NovaVFX: any = nil

-- new NovaVFX(), the inner class of this tracker
local function newNovaVFX(tracker: any): any
	if NovaVFX == nil then
		local Halo = J.Halo
		NovaVFX = Class.inner(
			Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.SuperNovaTracker$NovaVFX", Halo)
		)
		SuperNovaTracker.NovaVFX = NovaVFX

		function NovaVFX:update()
			local Game = J.Game
			self.am = f32(self._brightness + f32(0.1 * f32(math.cos(20 * Game.timeTotal))))
			self.scale:set(f32(f32(self._radius + f32(math.cos(20 * Game.timeTotal))) / Halo.RADIUS))
			local p = J.DungeonTilemap.raisedTileCenterToWorld(self.tracker.pos)
			self:point(p.x, p.y)
			Halo.update(self)
		end
	end
	local halo = Class.make(NovaVFX)
	halo.tracker = tracker
	return halo
end

function SuperNovaTracker:init()
	Buff.init(self)
	local Dungeon = J.Dungeon
	self.pos = 0
	self.depth = Dungeon.depth
	self.branch = Dungeon.branch

	self.turnsLeft = 10
	self.harmsAllies = true

	self.fieldOfView = nil
	self.halo = nil
end

function SuperNovaTracker:act(): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local GameScene = J.GameScene

	if self.branch ~= Dungeon.branch or self.depth ~= Dungeon.depth then
		self:spend(Actor.TICK)
		return true
	end

	local level = Dungeon.level
	local p = J.DungeonTilemap.raisedTileCenterToWorld(self.pos)
	if self.fieldOfView == nil then
		self.fieldOfView = J.JArray.new(level:length(), false)
	end
	if self.halo == nil then
		self.halo = newNovaVFX(self)
		self.halo:point(p.x, p.y)
		self.halo:hardlight(1, 1, 0)
		GameScene.effect(self.halo)
	end

	if self.turnsLeft > 0 then
		J.FloatingText.show(p.x, p.y, self.pos, tostring(self.turnsLeft) .. "...", J.CharSprite.WARNING)
		self.halo:radius(5 + 2 * (10 - self.turnsLeft))
		self.halo:alpha(f32(f32(1.25) - f32(f32(0.075) * self.turnsLeft)))
		self.halo:point(p.x, p.y)
	end

	local c = level:cellToPoint(self.pos)
	J.ShadowCaster.castShadow(
		c.x,
		c.y,
		level:width(),
		self.fieldOfView,
		level.solid,
		math.min(DIST, 11 - self.turnsLeft)
	)

	if self.turnsLeft <= 0 then
		self:detach()
		self.halo:killAndErase()

		-- if positive only, bombs do not harm allies
		if not self.harmsAllies then
			for _, ch in Actor.chars() do
				if ch.alignment == J.Char.Alignment.ALLY then
					Buff.affect(ch, SuperNovaTracker.NovaBombImmune, 0)
				end
			end
		end

		local Sample = J.Sample
		local Sounds = J.Assets.Sounds
		Sample.INSTANCE:play(Sounds.BLAST)
		Sample.INSTANCE:playDelayed(Sounds.BLAST, 0.25)
		Sample.INSTANCE:playDelayed(Sounds.BLAST, 0.5)
		J.PixelScene.shake(5, 2)
		for i = 0, level:length() - 1 do
			if self.fieldOfView[i] and not level.solid[i] then
				Class.make(J.Bomb.ConjuredBomb):explode(i) -- yes, a bomb at every cell
				-- this means that something in the blast effectively takes:
				-- 9x bomb dmg when fully inside
				-- 6x when along straight edge
				-- 3x when outside straight edge
				level:destroy(i)
				if Actor.findChar(i) == Dungeon.hero then
					GameScene.flash(0x80FFFFFF)
				end
			end
		end
		GameScene.updateMap()
	else
		for i = 0, level:length() - 1 do
			if self.fieldOfView[i] and not level.solid[i] then
				GameScene.targetedCell(i, Actor.TICK)
			end
		end
	end

	self.turnsLeft -= 1
	self:spend(Actor.TICK)
	return true
end

local NovaBombImmune =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.SuperNovaTracker$NovaBombImmune", FlavourBuff)
SuperNovaTracker.NovaBombImmune = NovaBombImmune

function NovaBombImmune:init()
	FlavourBuff.init(self)
	self._immunities:add(J.Bomb.ConjuredBomb)
end

function SuperNovaTracker:fx(on: boolean)
	local Dungeon = J.Dungeon
	if
		on
		and self.depth == Dungeon.depth
		and self.branch == Dungeon.branch
		and (self.halo == nil or self.halo.parent == nil)
	then
		self.halo = newNovaVFX(self)
		local p = J.DungeonTilemap.raisedTileCenterToWorld(self.pos)
		self.halo:hardlight(1, 1, 0)
		self.halo:radius(5 + 2 * (10 - self.turnsLeft))
		self.halo:alpha(f32(f32(1.25) - f32(f32(0.075) * self.turnsLeft)))
		self.halo:point(p.x, p.y)
		J.GameScene.effect(self.halo)
	end
	Buff.fx(self, on)
end

SuperNovaTracker.POS = "pos"
SuperNovaTracker.DEPTH = "depth"
SuperNovaTracker.BRANCH = "branch"

SuperNovaTracker.LEFT = "left"
SuperNovaTracker.HARMS_ALLIES = "harms_allies"

function SuperNovaTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(SuperNovaTracker.POS, self.pos)
	bundle:put(SuperNovaTracker.DEPTH, self.depth)
	bundle:put(SuperNovaTracker.BRANCH, self.branch)
	bundle:put(SuperNovaTracker.LEFT, self.turnsLeft)
	bundle:put(SuperNovaTracker.HARMS_ALLIES, self.harmsAllies)
end

function SuperNovaTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.pos = bundle:getInt(SuperNovaTracker.POS)
	self.depth = bundle:getInt(SuperNovaTracker.DEPTH)
	self.branch = bundle:getInt(SuperNovaTracker.BRANCH)
	self.turnsLeft = bundle:getInt(SuperNovaTracker.LEFT)
	self.harmsAllies = bundle:getBoolean(SuperNovaTracker.HARMS_ALLIES)
end

return SuperNovaTracker
