-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/ForceCube.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local MissileWeapon = J.MissileWeapon
local ForceCube = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ForceCube", MissileWeapon)

function ForceCube:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.FORCE_CUBE or 0

	self.tier = 5
	self.baseUses = 5

	self.sticky = false
end

function ForceCube:hitSound(_pitch: number)
	--no hitsound as it never hits enemies directly
end

function ForceCube:castDelay(user: any, cell: number): number
	--special rules as throwing this onto empty space or yourself does trigger it
	if not J.Dungeon.level.pit[cell] and J.Actor.findChar(cell) == nil then
		return self:delayFactor(user)
	else
		return MissileWeapon.castDelay(self, user, cell)
	end
end

function ForceCube:proc(attacker: any, defender: any, damage: number): number
	--half damage to self and allies
	if attacker.alignment == defender.alignment then
		damage = Jm.idiv(damage, 2)
	end
	return MissileWeapon.proc(self, attacker, defender, damage)
end

function ForceCube:onThrow(cell: number)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	if Dungeon.level.pit[cell] and Actor.findChar(cell) == nil then
		MissileWeapon.onThrow(self, cell)
		return
	end

	--keep the parent reference for things like IDing
	local parentTemp = self.parent
	self:rangedHit(nil, cell)
	self.parent = parentTemp
	Dungeon.level:pressCell(cell)

	local targets = Class.make(J.ArrayList)
	local primaryTarget
	if Actor.findChar(cell) ~= nil then
		primaryTarget = Actor.findChar(cell)
		targets:add(primaryTarget)
	else
		primaryTarget = nil
	end
	local TenguDartTrap = J.TenguDartTrap
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if not Class.isA(Dungeon.level.traps:get(cell + i), TenguDartTrap) then
			Dungeon.level:pressCell(cell + i)
		end
		if Actor.findChar(cell + i) ~= nil then
			targets:add(Actor.findChar(cell + i))
		end
	end

	local curUser = J.Item.curUser
	--furthest to closest, mainly for elastic
	J.Collections.sort(targets, function(a: any, b: any): number
		-- Float.compare
		local x = Dungeon.level:trueDistance(b.pos, curUser.pos)
		local y = Dungeon.level:trueDistance(a.pos, curUser.pos)
		return if x < y then -1 elseif x > y then 1 else 0
	end)

	for _, target in targets do
		curUser:shoot(target, self)
		if target == Dungeon.hero and not target:isAlive() then
			J.Badges.validateDeathFromFriendlyMagic()
			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(self, "ondeath"))
		end
	end

	--if we're applying sniper's mark, prioritize giving it to the primary target of the attack
	if curUser.subClass == J.HeroSubClass.SNIPER and primaryTarget ~= nil and primaryTarget:isActive() then
		local a = Class.make(Actor)
		a._actPriority = Actor.VFX_PRIO - 1
		a.act = function(this: any): boolean
			local mark = Dungeon.hero:buff(J.SnipersMark)
			if mark ~= nil and primaryTarget:isActive() then
				mark.object = primaryTarget:id()
			end
			Actor.remove(this)
			return true
		end
		Actor.add(a)
	end

	J.WandOfBlastWave.BlastWave.blast(cell)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
end

return ForceCube
