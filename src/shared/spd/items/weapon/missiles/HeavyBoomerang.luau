-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/HeavyBoomerang.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- CircleBack's field `returnPos` is `_returnPos`, beside its method returnPos() (docs/PORTING.md
-- section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local MissileWeapon = J.MissileWeapon
local HeavyBoomerang =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.HeavyBoomerang", MissileWeapon)

function HeavyBoomerang:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.BOOMERANG or 0
	self._hitSound = J.Assets.Sounds.HIT_CRUSH
	self.hitSoundPitch = 1

	self.tier = 4
	self.sticky = false
	self.baseUses = 5

	self.circlingBack = false
end

-- max() and max(lvl)
function HeavyBoomerang:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return 4 * self.tier --16 base, down from 20
		+ (self.tier - 1) * lvl --3 scaling, down from 4
end

function HeavyBoomerang:adjacentAccFactor(owner: any, target: any): number
	if self.circlingBack then
		return Jm.f32(1.5)
	end
	return MissileWeapon.adjacentAccFactor(self, owner, target)
end

function HeavyBoomerang:pickupDelay(): number
	--pickup is instant when circling back
	return if self.circlingBack then 0 else MissileWeapon.pickupDelay(self)
end

function HeavyBoomerang:rangedHit(_enemy: any, cell: number)
	self:decrementDurability()
	if self.durability > 0 then
		local Dungeon = J.Dungeon
		J.Buff
			.append(Dungeon.hero, HeavyBoomerang.CircleBack)
			:setup(self, cell, Dungeon.hero.pos, Dungeon.depth, Dungeon.branch)
	end
end

function HeavyBoomerang:rangedMiss(cell: number)
	self.parent = nil
	local Dungeon = J.Dungeon
	J.Buff
		.append(Dungeon.hero, HeavyBoomerang.CircleBack)
		:setup(self, cell, Dungeon.hero.pos, Dungeon.depth, Dungeon.branch)
end

-- ---------- CircleBack ----------

local Buff = J.Buff
local CircleBack =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.HeavyBoomerang$CircleBack", Buff)
HeavyBoomerang.CircleBack = CircleBack

function CircleBack:init()
	Buff.init(self)
	self.revivePersists = true

	self.boomerang = nil
	self.thrownPos = 0
	self._returnPos = 0
	self.returnDepth = 0
	self.returnBranch = 0

	self.left = 0
end

function CircleBack:setup(
	boomerang: any,
	thrownPos: number,
	returnPos: number,
	returnDepth: number,
	returnBranch: number
)
	self.boomerang = boomerang
	self.thrownPos = thrownPos
	self._returnPos = returnPos
	self.returnDepth = returnDepth
	self.returnBranch = returnBranch
	self.left = 5
end

function CircleBack:returnPos(): number
	return self._returnPos
end

function CircleBack:cancel(): any
	self:detach()
	return self.boomerang
end

function CircleBack:activeDepth(): number
	return self.returnDepth
end

function CircleBack:act(): boolean
	local Dungeon = J.Dungeon
	if self.returnDepth == Dungeon.depth and self.returnBranch == Dungeon.branch then
		self.left -= 1
		if self.left <= 0 then
			local Actor = J.Actor
			local returnPos = self._returnPos
			local boomerang = self.boomerang
			local returnTarget = Actor.findChar(returnPos)
			local target = self.target
			local visual = Dungeon.hero.sprite.parent:recycle(J.MissileSprite)
			visual:reset(self.thrownPos, returnPos, boomerang, function()
				self:detach()
				boomerang.circlingBack = true
				if returnTarget == target then
					if not boomerang.spawnedForEffect then
						if not Class.isA(target, J.Hero) or not boomerang:doPickUp(target) then
							Dungeon.level:drop(boomerang, returnPos).sprite:drop()
						end
					end
				elseif returnTarget ~= nil then
					if target:shoot(returnTarget, boomerang) then
						boomerang:decrementDurability()
					end
					if not boomerang.spawnedForEffect and boomerang.durability > 0 then
						Dungeon.level:drop(boomerang, returnPos).sprite:drop()
					end
				elseif not boomerang.spawnedForEffect then
					Dungeon.level:drop(boomerang, returnPos).sprite:drop()
				end
				boomerang.circlingBack = false
				self:next()
			end)
			visual:alpha(0)
			local duration = Jm.f32(Dungeon.level:trueDistance(self.thrownPos, returnPos) / 20)
			target.sprite.parent:add(Class.make(J.AlphaTweener, visual, 1, duration))
			return false
		end
	end
	self:spend(J.Actor.TICK)
	return true
end

local BOOMERANG = "boomerang"
local THROWN_POS = "thrown_pos"
local RETURN_POS = "return_pos"
local RETURN_DEPTH = "return_depth"
local RETURN_BRANCH = "return_branch"

function CircleBack:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BOOMERANG, self.boomerang)
	bundle:put(THROWN_POS, self.thrownPos)
	bundle:put(RETURN_POS, self._returnPos)
	bundle:put(RETURN_DEPTH, self.returnDepth)
	bundle:put(RETURN_BRANCH, self.returnBranch)
end

function CircleBack:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.boomerang = bundle:get(BOOMERANG)
	self.thrownPos = bundle:getInt(THROWN_POS)
	self._returnPos = bundle:getInt(RETURN_POS)
	self.returnDepth = bundle:getInt(RETURN_DEPTH)
	self.returnBranch = if bundle:contains(RETURN_BRANCH) then bundle:getInt(RETURN_BRANCH) else 0
end

return HeavyBoomerang
