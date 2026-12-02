-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/PhantomPiranha.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Piranha = J.Piranha
local PhantomPiranha = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.PhantomPiranha", Piranha)

function PhantomPiranha:init()
	Piranha.init(self)
	self.spriteClass = J.PhantomPiranhaSprite

	self.loot = J.PhantomMeat
	self._lootChance = 1
end

function PhantomPiranha:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local dmgSource = nil
	if Class.isA(src, J.Char) then
		dmgSource = src
	end
	if Class.isA(src, J.Wand) or Class.isA(src, J.ClericSpell) then
		dmgSource = Dungeon.hero
	end

	if dmgSource == nil or not Dungeon.level:adjacent(self.pos, dmgSource.pos) then
		dmg = Jm.round(f32(dmg / f32(2))) --halve damage taken if we are going to teleport
	end
	Piranha.damage(self, dmg, src)

	if self:isAlive() and not Class.isA(src, J.Corruption) then
		if dmgSource ~= nil then
			if not Dungeon.level:adjacent(self.pos, dmgSource.pos) then
				local candidates = Class.make(J.ArrayList)
				for _, i in J.PathFinder.NEIGHBOURS8 do
					if Dungeon.level.water[dmgSource.pos + i] and J.Actor.findChar(dmgSource.pos + i) == nil then
						candidates:add(dmgSource.pos + i)
					end
				end
				if not candidates:isEmpty() then
					local pin = self:buff(J.PinCushion)
					if pin ~= nil then
						pin:detach()
					end
					J.ScrollOfTeleportation.appear(self, J.Random.element(candidates))
					self:aggro(dmgSource)
				else
					self:teleportAway()
				end
			end
		else
			self:teleportAway()
		end
	end
end

function PhantomPiranha:defenseProc(enemy: any, damage: number): number
	return Piranha.defenseProc(self, enemy, damage)
end

function PhantomPiranha:dieOnLand()
	if not self:teleportAway() then
		Piranha.dieOnLand(self)
	end
end

function PhantomPiranha:teleportAway(): boolean
	local Dungeon = J.Dungeon
	if self.flying then
		return false
	end

	local inFOVCandidates = Class.make(J.ArrayList)
	local outFOVCandidates = Class.make(J.ArrayList)
	for i = 0, Dungeon.level:length() - 1 do
		if Dungeon.level.water[i] and J.Actor.findChar(i) == nil then
			if Dungeon.level.heroFOV[i] then
				inFOVCandidates:add(i)
			else
				outFOVCandidates:add(i)
			end
		end
	end

	if not outFOVCandidates:isEmpty() then
		if Dungeon.level.heroFOV[self.pos] then
			J.GLog.i(J.Messages.get(self, "teleport_away"))
		end
		J.ScrollOfTeleportation.appear(self, J.Random.element(outFOVCandidates))
		return true
	elseif not inFOVCandidates:isEmpty() then
		J.ScrollOfTeleportation.appear(self, J.Random.element(inFOVCandidates))
		return true
	end

	return false
end

return PhantomPiranha
