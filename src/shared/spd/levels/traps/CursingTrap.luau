-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/CursingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The public static curse(Hero) keeps its name; the private static curse(Item) is the local
-- curseItem (docs/PORTING.md section 9). The original's java.util.Collections.shuffle(list) is
-- J.Collections.shuffle, which draws from Collections' own generator, not the SPD ones (section 4).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local CursingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.CursingTrap", Trap)

function CursingTrap:init()
	Trap.init(self)
	self.color = Trap.VIOLET
	self.shape = Trap.WAVES
end

-- private static void curse(Item item)
local function curseItem(item: any)
	item.cursedKnown = true
	item.cursed = true

	local Weapon = J.Weapon
	if Class.isA(item, Weapon) then
		local w = item
		if w.enchantment == nil then
			w:enchant(Weapon.Enchantment.randomCurse())
		end
	end
	local Armor = J.Armor
	if Class.isA(item, Armor) then
		local a = item
		if a.glyph == nil then
			a:inscribe(Armor.Glyph.randomCurse())
		end
	end

	J.Item.updateQuickslot()
end

function CursingTrap:activate()
	local Dungeon = J.Dungeon

	if Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.get(self.pos):burst(J.ShadowParticle.UP, 5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
	end

	local heap = Dungeon.level.heaps:get(self.pos)
	if heap ~= nil then
		local MissileWeapon = J.MissileWeapon
		for _, item in heap.items do
			if item:isUpgradable() and not Class.isA(item, MissileWeapon) then
				curseItem(item)
			end
		end
	end

	if Dungeon.hero.pos == self.pos and not Dungeon.hero.flying then
		CursingTrap.curse(Dungeon.hero)
	end
end

function CursingTrap.curse(hero: any)
	local ArrayList = J.ArrayList
	local Weapon = J.Weapon
	local MagesStaff = J.MagesStaff

	--items the trap wants to curse because it will create a more negative effect
	local priorityCurse = Class.make(ArrayList)
	--items the trap can curse if nothing else is available.
	local canCurse = Class.make(ArrayList)

	local weapon = hero.belongings:weapon()
	if Class.isA(weapon, Weapon) and not Class.isA(weapon, MagesStaff) then
		if weapon.enchantment == nil then
			priorityCurse:add(weapon)
		else
			canCurse:add(weapon)
		end
	end

	weapon = hero.belongings:secondWep()
	if Class.isA(weapon, Weapon) and not Class.isA(weapon, MagesStaff) then
		if weapon.enchantment == nil then
			priorityCurse:add(weapon)
		else
			canCurse:add(weapon)
		end
	end

	local armor = hero.belongings:armor()
	if armor ~= nil then
		if armor.glyph == nil then
			priorityCurse:add(armor)
		else
			canCurse:add(armor)
		end
	end

	if not priorityCurse:isEmpty() then
		J.Collections.shuffle(priorityCurse)
		curseItem(priorityCurse:removeAt(0))
	elseif not canCurse:isEmpty() then
		J.Collections.shuffle(canCurse)
		curseItem(canCurse:removeAt(0))
	end

	J.EquipableItem.equipCursed(hero)
	J.GLog.n(J.Messages.get(CursingTrap, "curse"))
end

return CursingTrap
