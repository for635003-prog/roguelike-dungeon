-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Statue.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `weapon` shares its name with the method, so it is `_weapon` (docs/PORTING.md section
-- 3). random() and random(useDecks) are one function; useDecks defaults to true.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Statue = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Statue", Mob)

local WEAPON = "weapon"

function Statue:init()
	Mob.init(self)
	local Dungeon = J.Dungeon
	self.spriteClass = J.StatueSprite

	self.EXP = 0
	self.state = self.PASSIVE

	self._properties:add(J.Char.Property.INORGANIC)

	self._weapon = nil

	self.levelGenStatue = true

	self.resistances:add(J.Grim)

	-- the constructor's body
	self.HT = 15 + Dungeon.depth * 5
	self.HP = self.HT
	self._defenseSkill = 4 + Dungeon.depth
end

function Statue:createWeapon(useDecks: boolean)
	local Generator = J.Generator
	if useDecks then
		self._weapon = Generator.random(Generator.Category.WEAPON)
	else
		self._weapon = Generator.randomUsingDefaults(Generator.Category.WEAPON)
	end
	self.levelGenStatue = useDecks
	self._weapon.cursed = false
	self._weapon:enchant(J.Weapon.Enchantment.random())
end

function Statue:weapon(): any
	return self._weapon
end

function Statue:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(WEAPON, self._weapon)
end

function Statue:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self._weapon = bundle:get(WEAPON)
end

function Statue:damageRoll(): number
	return self._weapon:damageRoll(self)
end

function Statue:attackSkill(target: any): number
	return Jm.toInt(f32((9 + J.Dungeon.depth) * self._weapon:accuracyFactor(self, target)))
end

function Statue:attackDelay(): number
	return f32(Mob.attackDelay(self) * self._weapon:delayFactor(self))
end

function Statue:canAttack(enemy: any): boolean
	return Mob.canAttack(self, enemy) or self._weapon:canReach(self, enemy.pos)
end

function Statue:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, J.Dungeon.depth + self._weapon:defenseFactor(self))
end

function Statue:add(buff: any): boolean
	if Mob.add(self, buff) then
		if self.state == self.PASSIVE and buff.type == J.Buff.buffType.NEGATIVE then
			self.state = self.HUNTING
		end
		return true
	end
	return false
end

function Statue:damage(dmg: number, src: any)
	if self.state == self.PASSIVE then
		self.state = self.HUNTING
	end
	Mob.damage(self, dmg, src)
end

function Statue:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	damage = Mob.attackProc(self, enemy, damage)
	damage = self._weapon:proc(self, enemy, damage)
	if not enemy:isAlive() and enemy == Dungeon.hero then
		Dungeon.fail(self)
		J.GLog.n(Messages.capitalize(Messages.get(J.Char, "kill", self:name())))
	end
	return damage
end

function Statue:beckon(cell: number)
	if self.state ~= self.PASSIVE then
		Mob.beckon(self, cell)
	end
end

function Statue:die(cause: any)
	--silently duplicated in this case, so don't drop original weapon
	if self:buff(J.Corrupting.CorruptingTracker) == nil then
		self._weapon:identify(false)
		J.Dungeon.level:drop(self._weapon, self.pos).sprite:drop()
	end
	Mob.die(self, cause)
end

function Statue:landmark(): any
	return if self.levelGenStatue then J.Notes.Landmark.STATUE else nil
end

function Statue:destroy()
	if self:landmark() ~= nil then
		J.Notes.remove(self:landmark())
	end
	Mob.destroy(self)
end

function Statue:spawningWeight(): number
	return 0
end

function Statue:reset(): boolean
	return true
end

function Statue:description(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")
	if self._weapon ~= nil then
		desc ..= "\n\n" .. Messages.get(self, "desc_weapon", self._weapon:name())
	end
	return desc
end

-- random() and random(useDecks)
function Statue.random(useDecks: boolean?): any
	if useDecks == nil then
		useDecks = true
	end
	local Random = J.Random
	local statue
	local RatSkull = J.RatSkull
	local multiplier = RatSkull.exoticChanceMultiplier()
	local altChance = f32(f32(1 / f32(10)) * multiplier)
	if altChance > f32(0.1) then
		altChance = f32(f32(altChance + f32(0.1)) / 2) --rat skull is 1/2 as effective here
	end
	if Random.Float() < altChance then
		statue = Class.make(J.ArmoredStatue)
	else
		statue = Class.make(Statue)
	end
	--calls to RNG vary based on statue type, which is influenced by rat skull
	Random.pushGenerator(Random.Long())
	statue:createWeapon(useDecks)
	Random.popGenerator()
	return statue
end

return Statue
