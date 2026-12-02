-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Thief.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Wandering and Fleeing are `Thief.Wandering` and `Thief.Fleeing` (docs/PORTING.md
-- section 9, Mob's states). Checked against the levelgen oracle's floors (a Thief in floor 4's
-- rotation) by tests/spec/levelgen.spec.luau and its stats by tests/spec/floor_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Thief = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Thief", Mob)

local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Thief$Wandering", Mob.Wandering))
Thief.Wandering = Wandering
local Fleeing =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Thief$Fleeing", Mob.Fleeing))
Thief.Fleeing = Fleeing

function Thief:init()
	Mob.init(self)
	self.item = nil :: any

	self.spriteClass = J.ThiefSprite

	self.HT = 20
	self.HP = self.HT
	self._defenseSkill = 12

	self.EXP = 5
	self.maxLvl = 11

	local Category = J.Generator.Category
	self.loot = J.Random.oneOf(Category.RING, Category.ARTIFACT)
	self._lootChance = f32(0.03) --initially, see lootChance()

	self.WANDERING = Class.make(Wandering, self)
	self.FLEEING = Class.make(Fleeing, self)

	self._properties:add(J.Char.Property.UNDEAD)
end

local ITEM = "item"

function Thief:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(ITEM, self.item)
end

function Thief:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.item = bundle:get(ITEM)
end

function Thief:speed(): number
	if self.item ~= nil then
		return f32(f32(5 * Mob.speed(self)) / 6)
	else
		return Mob.speed(self)
	end
end

function Thief:damageRoll(): number
	return J.Random.NormalIntRange(1, 10)
end

function Thief:attackDelay(): number
	return f32(Mob.attackDelay(self) * f32(0.5))
end

function Thief:lootChance(): number
	--each drop makes future drops 1/3 as likely
	-- so loot chance looks like: 1/33, 1/100, 1/300, 1/900, etc.
	return f32(Mob.lootChance(self) * f32(f32(1 / 3) ^ J.Dungeon.LimitedDrops.THEIF_MISC.count))
end

function Thief:rollToDropLoot()
	if self.item ~= nil then
		J.Dungeon.level:drop(self.item, self.pos).sprite:drop()
		--updates position
		if Class.isA(self.item, J.Honeypot.ShatteredPot) then
			self.item:dropPot(self, self.pos)
		end
		self.item = nil
	end
	Mob.rollToDropLoot(self)
end

function Thief:createLoot(): any
	J.Dungeon.LimitedDrops.THEIF_MISC.count += 1
	return Mob.createLoot(self)
end

function Thief:attackSkill(_target: any): number
	return 12
end

function Thief:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 3)
end

function Thief:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)

	if
		self.alignment == J.Char.Alignment.ENEMY
		and self.item == nil
		and Class.isA(enemy, J.Hero)
		and self:steal(enemy)
	then
		self.state = self.FLEEING
	end

	return damage
end

function Thief:defenseProc(enemy: any, damage: number): number
	if self.state == self.FLEEING then
		J.Dungeon.level:drop(Class.make(J.Gold), self.pos).sprite:drop()
	end

	return Mob.defenseProc(self, enemy, damage)
end

function Thief:steal(hero: any): boolean
	local Item = J.Item
	local Honeypot = J.Honeypot
	local toSteal = hero.belongings:randomUnequipped()

	if toSteal ~= nil and not toSteal.unique and toSteal:level() < 1 then
		J.GLog.w(J.Messages.get(Thief, "stole", toSteal:name()))
		if not toSteal.stackable then
			J.Dungeon.quickslot:convertToPlaceholder(toSteal)
		end
		Item.updateQuickslot()

		self.item = toSteal:detach(hero.belongings.backpack)
		if Class.isA(self.item, Honeypot) then
			self.item = self.item:shatter(self, self.pos)
		elseif Class.isA(self.item, Honeypot.ShatteredPot) then
			self.item:pickupPot(self)
		end

		return true
	else
		return false
	end
end

function Thief:description(): string
	local desc = Mob.description(self)

	if self.item ~= nil then
		desc ..= J.Messages.get(self, "carries", self.item:name())
	end

	return desc
end

-- ---------- Thief.Wandering (private) ----------

function Wandering:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	Mob.Wandering.act(self, enemyInFOV, justAlerted)

	--if an enemy is just noticed and the thief posses an item, run, don't fight.
	if mob.state == mob.HUNTING and mob.item ~= nil then
		mob.state = mob.FLEEING
	end

	return true
end

-- ---------- Thief.Fleeing (private) ----------

function Fleeing:escaped()
	local mob = self.mob
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	if mob.item ~= nil and not level.heroFOV[mob.pos] and level:distance(Dungeon.hero.pos, mob.pos) >= 6 then
		local count = 32
		local newPos
		repeat
			newPos = level:randomRespawnCell(mob)
			local stop = count <= 0
			count -= 1
			if stop then
				break
			end
		until not (newPos == -1 or level.heroFOV[newPos] or level:distance(newPos, mob.pos) < J.Jm.idiv(count, 3))

		if newPos ~= -1 then
			mob.pos = newPos
			mob.sprite:place(mob.pos)
			mob.sprite.visible = level.heroFOV[mob.pos]
			if level.heroFOV[mob.pos] then
				local Speck = J.Speck
				J.CellEmitter.get(mob.pos):burst(Speck.factory(Speck.WOOL), 6)
			end
		end

		if mob.item ~= nil then
			J.GLog.n(J.Messages.get(Thief, "escapes", mob.item:name()))
		end
		mob.item = nil
		mob.state = mob.WANDERING
	else
		mob.state = mob.WANDERING
	end
end

return Thief
