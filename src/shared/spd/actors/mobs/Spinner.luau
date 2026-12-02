-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Spinner.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its private inner Hunting and Fleeing are `Spinner.Hunting` and
-- `Spinner.Fleeing`, holding their mob as `mob` (Mob.luau's header). Checked against the compiled
-- original by tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Spinner = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Spinner", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Spinner$Hunting", Mob.Hunting))
Spinner.Hunting = Hunting
local Fleeing =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Spinner$Fleeing", Mob.Fleeing))
Spinner.Fleeing = Fleeing

function Spinner:init()
	Mob.init(self)
	self.spriteClass = J.SpinnerSprite

	self.HT = 50
	self.HP = self.HT
	self._defenseSkill = 17

	self.EXP = 9
	self.maxLvl = 17

	self.loot = J.MysteryMeat
	self._lootChance = f32(0.125)

	self.HUNTING = Class.make(Hunting, self)
	self.FLEEING = Class.make(Fleeing, self)

	self.webCoolDown = 0
	self.lastEnemyPos = -1

	self.shotWebVisually = false

	self.resistances:add(J.Poison)

	self.immunities:add(J.Web)
end

function Spinner:damageRoll(): number
	return J.Random.NormalIntRange(10, 20)
end

function Spinner:attackSkill(_target: any): number
	return 22
end

function Spinner:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 6)
end

local WEB_COOLDOWN = "web_cooldown"
local LAST_ENEMY_POS = "last_enemy_pos"

function Spinner:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(WEB_COOLDOWN, self.webCoolDown)
	bundle:put(LAST_ENEMY_POS, self.lastEnemyPos)
end

function Spinner:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.webCoolDown = bundle:getInt(WEB_COOLDOWN)
	self.lastEnemyPos = bundle:getInt(LAST_ENEMY_POS)
end

function Spinner:act(): boolean
	if self.state == self.HUNTING or self.state == self.FLEEING then
		self.webCoolDown -= 1
	end

	local lastState = self.state
	local result = Mob.act(self)

	--We only want to update target position once per turn, so if switched from wandering, wait for a moment
	--Also want to avoid updating when we visually shot a web this turn (don't want to change the position)
	if not (lastState == self.WANDERING and self.state == self.HUNTING) then
		if not self.shotWebVisually then
			if self.enemy ~= nil and self.enemySeen then
				self.lastEnemyPos = self.enemy.pos
			else
				self.lastEnemyPos = J.Dungeon.hero.pos
			end
		end
		self.shotWebVisually = false
	end

	return result
end

function Spinner:attackProc(enemy: any, damage: number): number
	local Random = J.Random
	damage = Mob.attackProc(self, enemy, damage)
	if Random.Int(2) == 0 then
		--15 or 18 total dmg
		local duration = Random.IntRange(8, 9)
		--we only use half the ascension modifier here as total poison dmg doesn't scale linearly
		duration = Jm.round(f32(duration * f32(f32(J.AscensionChallenge.statModifier(self) / 2) + f32(0.5))))
		J.Buff.affect(enemy, J.Poison):set(duration)
		self.webCoolDown = 0
		self.state = self.FLEEING
	end

	return damage
end

function Spinner:webPos(): number
	local Ballistica = J.Ballistica
	local Dungeon = J.Dungeon

	local enemy = self.enemy
	if enemy == nil then
		return -1
	end

	--don't web a non-moving enemy that we're going to attack
	if self.state ~= self.FLEEING and enemy.pos == self.lastEnemyPos and self:canAttack(enemy) then
		return -1
	end

	local b
	--aims web in direction enemy is moving, or between self and enemy if they aren't moving
	if self.lastEnemyPos == enemy.pos then
		b = Class.make(Ballistica, enemy.pos, self.pos, Ballistica.WONT_STOP)
	else
		b = Class.make(Ballistica, self.lastEnemyPos, enemy.pos, Ballistica.WONT_STOP)
	end

	local collisionIndex = 0
	for i = 0, b.path:size() - 1 do
		if b.path:get(i) == enemy.pos then
			collisionIndex = i
			break
		end
	end

	--in case target is at the edge of the map and there are no more cells in the path
	if b.path:size() <= collisionIndex + 1 then
		return -1
	end

	local webPos = b.path:get(collisionIndex + 1)

	--ensure we aren't shooting the web through walls
	local projectilePos =
		Class.make(Ballistica, self.pos, webPos, bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID)).collisionPos

	if webPos ~= enemy.pos and projectilePos == webPos and Dungeon.level.passable[webPos] then
		return webPos
	else
		return -1
	end
end

-- private int left(int direction)
local function left(direction: number): number
	return if direction == 0 then 7 else direction - 1
end

-- private int right(int direction)
local function right(direction: number): number
	return if direction == 7 then 0 else direction + 1
end

function Spinner:shootWeb()
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local webPos = self:webPos()
	if webPos ~= -1 then
		local i = 0
		while i < PathFinder.CIRCLE8.length do
			if (self.enemy.pos + PathFinder.CIRCLE8[i]) == webPos then
				break
			end
			i += 1
		end

		--spread to the tile hero was moving towards and the two adjacent ones
		local leftPos = self.enemy.pos + PathFinder.CIRCLE8[left(i)]
		local rightPos = self.enemy.pos + PathFinder.CIRCLE8[right(i)]

		if Dungeon.level.passable[leftPos] then
			self:applyWebToCell(leftPos)
		end
		if Dungeon.level.passable[webPos] then
			self:applyWebToCell(webPos)
		end
		if Dungeon.level.passable[rightPos] then
			self:applyWebToCell(rightPos)
		end

		self.webCoolDown = 10

		if Dungeon.level.heroFOV[self.enemy.pos] then
			Dungeon.hero:interrupt()
		end
	end
	self:next()
end

function Spinner:applyWebToCell(cell: number)
	J.GameScene.add(J.Blob.seed(cell, 20, J.Web))
end

-- ---------- Spinner.Hunting (private inner, a Mob.Hunting) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if enemyInFOV and mob.webCoolDown <= 0 and mob.lastEnemyPos ~= -1 then
		if mob:webPos() ~= -1 then
			if mob.sprite ~= nil and (mob.sprite.visible or mob.enemy.sprite.visible) then
				mob.sprite:zap(mob:webPos())
				mob.shotWebVisually = true
				return false
			else
				mob:shootWeb()
				return true
			end
		end
	end

	return Mob.Hunting.act(self, enemyInFOV, justAlerted)
end

-- ---------- Spinner.Fleeing (private inner, a Mob.Fleeing) ----------

function Fleeing:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if mob:buff(J.Terror) == nil and mob:buff(J.Dread) == nil and enemyInFOV and mob.enemy:buff(J.Poison) == nil then
		mob.state = mob.HUNTING
		return true
	end

	if enemyInFOV and mob.webCoolDown <= 0 and mob.lastEnemyPos ~= -1 then
		if mob:webPos() ~= -1 then
			if mob.sprite ~= nil and (mob.sprite.visible or mob.enemy.sprite.visible) then
				mob.sprite:zap(mob:webPos())
				mob.shotWebVisually = true
				return false
			else
				mob:shootWeb()
				return true
			end
		end
	end
	return Mob.Fleeing.act(self, enemyInFOV, justAlerted)
end

return Spinner
