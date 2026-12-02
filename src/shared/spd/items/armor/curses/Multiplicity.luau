-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/curses/Multiplicity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(Mob) puts the mob on the level (and adds its sprite and actor when a scene is up):
-- without GameScene, Dungeon.level.mobs.add, as in Swarm and Wraith.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Multiplicity = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.Multiplicity", Glyph)

local BLACK: any = nil

local function transmogRat(): any
	return J.Ratmogrify.TransmogRat
end

function Multiplicity:proc(_armor: any, attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / f32(20)) * self:procChanceMultiplier(defender))
	local Random = J.Random
	if Random.Float() < procChance then
		local Dungeon = J.Dungeon
		local Actor = J.Actor
		local PathFinder = J.PathFinder
		local spawnPoints = Class.make(J.ArrayList)

		for i = 0, PathFinder.NEIGHBOURS8.length - 1 do
			local p = defender.pos + PathFinder.NEIGHBOURS8[i]
			if Actor.findChar(p) == nil and (Dungeon.level.passable[p] or Dungeon.level.avoid[p]) then
				spawnPoints:add(p)
			end
		end

		if spawnPoints:size() > 0 then
			local Char = J.Char
			local m = nil
			if Random.Int(2) == 0 and Class.isA(defender, J.Hero) then
				m = Class.make(J.MirrorImage)
				m:duplicate(defender)
			else
				local toDuplicate = attacker

				if Class.isA(toDuplicate, transmogRat()) then
					toDuplicate = attacker:getOriginal()
				end

				--FIXME should probably have a mob property for this
				if
					not Class.isA(toDuplicate, J.Mob)
					or toDuplicate:properties():contains(Char.Property.BOSS)
					or toDuplicate:properties():contains(Char.Property.MINIBOSS)
					or Class.isA(toDuplicate, J.Mimic)
					or Class.isA(toDuplicate, J.Statue)
					or Class.isA(toDuplicate, J.NPC)
				then
					m = Dungeon.level:createMob()
				else
					m = Multiplicity.duplicate(toDuplicate)
				end
			end

			if m ~= nil then
				if Char.hasProp(m, Char.Property.LARGE) then
					for _, i in spawnPoints:toArray() do
						if not Dungeon.level.openSpace[i] then
							--remove the value, not at the index
							spawnPoints:remove(i)
						end
					end
				end

				if not spawnPoints:isEmpty() then
					m.pos = Random.element(spawnPoints)
					J.GameScene.add(m)
					J.ScrollOfTeleportation.appear(m, m.pos)
				end
			end
		end
	end

	return damage
end

function Multiplicity.duplicate(toDuplicate: any): any
	if Class.isA(toDuplicate, transmogRat()) then
		toDuplicate = toDuplicate:getOriginal()
	end

	J.Actor.fixTime()

	local m = J.Item.newInstance(Class.of(toDuplicate))

	if m ~= nil then
		local store = Class.make(J.Bundle)
		toDuplicate:storeInBundle(store)
		m:restoreFromBundle(store)
		m.pos = 0
		m.HP = m.HT

		--don't duplicate stuck projectiles
		m:remove(J.PinCushion)
		--don't duplicate pending damage to dwarf king
		m:remove(J.DwarfKing.KingDamager)
		--don't duplicate downed ghouls
		m:remove(J.Ghoul.GhoulLifeLink)

		--If a thief has stolen an item, that item is not duplicated.
		if Class.isA(m, J.Thief) then
			m.item = nil
		end
	end

	return m
end

function Multiplicity:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

function Multiplicity:curse(): boolean
	return true
end

return Multiplicity
