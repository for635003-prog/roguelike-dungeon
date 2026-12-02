-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Mimic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `stealthy` shares its name with the method, so it is `_stealthy` (docs/PORTING.md
-- section 3). The four spawnAt overloads are one function told apart by its arguments: an optional
-- mimic class, an optional useDecks boolean, then the items.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local Mimic = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mimic", Mob)

local LEVEL = "level"
local ITEMS = "items"
local STEALTHY = "stealthy"

local function stealthyMimics(): boolean
	local MimicTooth = J.MimicTooth
	return MimicTooth.stealthyMimics()
end

local function reveal(self: any)
	J.GLog.w(J.Messages.get(self, "reveal"))
	local Speck = J.Speck
	J.CellEmitter.get(self.pos):burst(Speck.factory(Speck.STAR), 10)
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.MIMIC)
end

function Mimic:init()
	Mob.init(self)
	self.level = 0

	self.spriteClass = J.MimicSprite

	self._properties:add(J.Char.Property.DEMONIC)

	self.EXP = 0

	--mimics are neutral when hidden
	self.alignment = J.Char.Alignment.NEUTRAL
	self.state = self.PASSIVE

	self.items = nil

	self._stealthy = false
end

function Mimic:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	if self.items ~= nil then
		bundle:put(ITEMS, self.items)
	end
	bundle:put(LEVEL, self.level)
	bundle:put(STEALTHY, self._stealthy)
end

function Mimic:restoreFromBundle(bundle: any)
	if bundle:contains(ITEMS) then
		self.items = Class.make(J.ArrayList, bundle:getCollection(ITEMS))
	end
	self.level = bundle:getInt(LEVEL)
	self:adjustStats(self.level)
	self._stealthy = bundle:getBoolean(STEALTHY)
	Mob.restoreFromBundle(self, bundle)
	if self.state ~= self.PASSIVE and self.alignment == J.Char.Alignment.NEUTRAL then
		self.alignment = J.Char.Alignment.ENEMY
	end
end

function Mimic:add(buff: any): boolean
	if Mob.add(self, buff) then
		if buff.type == J.Buff.buffType.NEGATIVE and self.alignment == J.Char.Alignment.NEUTRAL then
			self.alignment = J.Char.Alignment.ENEMY
			self:stopHiding()
			if self.sprite ~= nil then
				self.sprite:idle()
			end
		end
		return true
	end
	return false
end

function Mimic:name(): string
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return J.Messages.get(J.Heap, "chest")
	else
		return Mob.name(self)
	end
end

function Mimic:description(): string
	local Messages = J.Messages
	if self.alignment == J.Char.Alignment.NEUTRAL then
		if self:stealthy() then
			return Messages.get(J.Heap, "chest_desc")
		else
			return Messages.get(J.Heap, "chest_desc") .. "\n\n" .. Messages.get(self, "hidden_hint")
		end
	else
		return Mob.description(self)
	end
end

function Mimic:act(): boolean
	if self.alignment == J.Char.Alignment.NEUTRAL and self.state ~= self.PASSIVE then
		self.alignment = J.Char.Alignment.ENEMY
		if self.sprite ~= nil then
			self.sprite:idle()
		end
		if J.Dungeon.level.heroFOV[self.pos] then
			reveal(self)
		end
	end
	return Mob.act(self)
end

function Mimic:sprite_(): any
	local sprite = Mob.sprite_(self)
	if self.alignment == J.Char.Alignment.NEUTRAL then
		sprite:hideMimic(self)
	end
	return sprite
end

function Mimic:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	if self.alignment ~= J.Char.Alignment.NEUTRAL or c ~= hero then
		return Mob.interact(self, c)
	end
	self:stopHiding()

	hero:busy()
	hero.sprite:operate(self.pos)
	if
		hero.invisible <= 0
		and hero:buff(J.Swiftthistle.TimeBubble) == nil
		and hero:buff(J.TimekeepersHourglass.timeFreeze) == nil
	then
		return self:doAttack(hero)
	else
		self.sprite:idle()
		self.alignment = J.Char.Alignment.ENEMY
		hero:spendAndNext(1)
		return true
	end
end

function Mimic:onAttackComplete()
	Mob.onAttackComplete(self)
	if self.alignment == J.Char.Alignment.NEUTRAL then
		self.alignment = J.Char.Alignment.ENEMY
		J.Dungeon.hero:spendAndNext(1)
		self.enemySeen = true
	end
end

function Mimic:defenseProc(enemy: any, damage: number): number
	if self.state == self.PASSIVE then
		self.alignment = J.Char.Alignment.ENEMY
		self:stopHiding()
	end
	return Mob.defenseProc(self, enemy, damage)
end

function Mimic:damage(dmg: number, src: any)
	if self.state == self.PASSIVE then
		self.alignment = J.Char.Alignment.ENEMY
		self:stopHiding()
	end
	Mob.damage(self, dmg, src)
end

function Mimic:die(cause: any)
	if self.state == self.PASSIVE then
		self.alignment = J.Char.Alignment.ENEMY
		self:stopHiding()
	end
	Mob.die(self, cause)
end

function Mimic:stopHiding()
	local Dungeon = J.Dungeon
	self.state = self.HUNTING
	if self.sprite ~= nil then
		self.sprite:idle()
	end
	if J.Actor.chars():contains(self) and Dungeon.level.heroFOV[self.pos] then
		self.enemy = Dungeon.hero
		self.target = Dungeon.hero.pos
		reveal(self)
	end
end

--stealthy mimics have changes to visual behaviour that make them much harder to detect
function Mimic:stealthy(): boolean
	return self._stealthy
end

function Mimic:damageRoll(): number
	local Random = J.Random
	local level = self.level
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return Random.NormalIntRange(2 + 2 * level, 2 + 2 * level)
	else
		return Random.NormalIntRange(1 + level, 2 + 2 * level)
	end
end

function Mimic:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 1 + J.Jm.idiv(self.level, 2))
end

function Mimic:beckon(cell: number)
	if self.alignment ~= J.Char.Alignment.NEUTRAL then
		Mob.beckon(self, cell)
	end
end

function Mimic:attackSkill(target: any): number
	if target ~= nil and self.alignment == J.Char.Alignment.NEUTRAL and target.invisible <= 0 then
		return J.Char.INFINITE_ACCURACY
	else
		return 6 + self.level
	end
end

function Mimic:setLevel(level: number)
	self.level = level
	self:adjustStats(level)
end

function Mimic:adjustStats(level: number)
	self.HT = (1 + level) * 6
	self.HP = self.HT
	self._defenseSkill = 2 + J.Jm.idiv(level, 2)

	self.enemySeen = true
end

function Mimic:rollToDropLoot()
	if self.items ~= nil then
		for _, item in self.items do
			J.Dungeon.level:drop(item, self.pos).sprite:drop()
		end
		self.items = nil
	end
	Mob.rollToDropLoot(self)
end

function Mimic:spawningWeight(): number
	return 0
end

function Mimic:reset(): boolean
	if self.state ~= self.PASSIVE then
		self.state = self.WANDERING
	end
	return true
end

local function isClass(x: any): boolean
	return type(x) == "table" and rawget(x, "__fullName") ~= nil
end

-- spawnAt(pos, items...), spawnAt(pos, mimicType, items...), spawnAt(pos, useDecks, items...) and
-- spawnAt(pos, mimicType, useDecks, items...): the type defaults to Mimic, useDecks to true
function Mimic.spawnAt(pos: number, ...: any): any
	local args = table.pack(...)
	local i = 1
	local mimicType = Mimic
	if isClass(args[i]) then
		mimicType = args[i]
		i += 1
	end
	local useDecks = true
	if type(args[i]) == "boolean" then
		useDecks = args[i]
		i += 1
	end

	local m
	if mimicType == J.GoldenMimic then
		m = Class.make(J.GoldenMimic)
	elseif mimicType == J.CrystalMimic then
		m = Class.make(J.CrystalMimic)
	elseif mimicType == J.EbonyMimic then
		m = Class.make(J.EbonyMimic)
	else
		m = Class.make(Mimic)
	end

	m.items = Class.make(J.ArrayList)
	for k = i, args.n do
		m.items:add(args[k])
	end
	m:setLevel(J.Dungeon.scalingDepth())
	m.pos = pos

	--generate an extra reward for killing the mimic
	m:generatePrize(useDecks)

	if stealthyMimics() then
		m._stealthy = true
	end

	return m
end

function Mimic:generatePrize(useDecks: boolean)
	local Generator = J.Generator
	local Random = J.Random
	local reward = nil
	repeat
		local roll = Random.Int(5)
		if roll == 0 then
			reward = Class.make(J.Gold):random()
		elseif roll == 1 then
			reward = Generator.randomMissile(not useDecks)
		elseif roll == 2 then
			reward = Generator.randomArmor()
		elseif roll == 3 then
			reward = Generator.randomWeapon(not useDecks)
		elseif roll == 4 then
			reward = if useDecks
				then Generator.random(Generator.Category.RING)
				else Generator.randomUsingDefaults(Generator.Category.RING)
		end
	until not (reward == nil or J.Challenges.isItemBlocked(reward))
	self.items:add(reward)

	if stealthyMimics() then
		--add an extra random item if player has a mimic tooth
		self.items:add(Generator.randomUsingDefaults())
	end
end

return Mimic
