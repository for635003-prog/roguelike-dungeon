-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/GuardianTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GuardianTrap.Guardian and GuardianTrap.GuardianSprite are here as nested classes. Statue's field
-- `weapon` is `_weapon`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trap = J.Trap
local GuardianTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GuardianTrap", Trap)

-- GameScene.add(Mob mob)
local function addMob(mob: any)
	J.GameScene.add(mob)
end

function GuardianTrap:init()
	Trap.init(self)
	self.color = Trap.RED
	self.shape = Trap.STARS
end

function GuardianTrap:activate()
	local Dungeon = J.Dungeon

	for _, mob in Dungeon.level.mobs do
		mob:beckon(self.pos)
	end

	if Dungeon.level.heroFOV[self.pos] then
		J.GLog.w(J.Messages.get(self, "alarm"))
		local Speck = J.Speck
		J.CellEmitter.center(self.pos):start(Speck.factory(Speck.SCREAM), Jm.f32(0.3), 3)
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.ALERT)

	for _ = 0, Jm.idiv(self:scalingDepth() - 5, 5) - 1 do
		local guardian = Class.make(GuardianTrap.Guardian)
		guardian:createWeapon(false)
		guardian.state = guardian.WANDERING
		guardian.pos = Dungeon.level:randomRespawnCell(guardian)
		if guardian.pos ~= -1 then
			addMob(guardian)
			guardian:beckon(Dungeon.hero.pos)
		end
	end
end

local Statue = J.Statue
local Guardian = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GuardianTrap$Guardian", Statue)
GuardianTrap.Guardian = Guardian

function Guardian:init()
	Statue.init(self)
	self.spriteClass = GuardianTrap.GuardianSprite

	self.EXP = 0
	self.state = self.WANDERING

	self.levelGenStatue = false
end

function Guardian:createWeapon(_useDecks: boolean)
	local Generator = J.Generator
	self._weapon = Generator.randomUsingDefaults(Generator.Category.WEAPON)
	self._weapon.cursed = false
	self._weapon:enchant(nil)
	self._weapon:level(0)
end

function Guardian:beckon(cell: number)
	--Beckon works on these ones, unlike their superclass.
	self:notice()

	if self.state ~= self.HUNTING then
		self.state = self.WANDERING
	end
	self.target = cell
end

-- ---------- GuardianTrap.GuardianSprite ----------

local StatueSprite = J.StatueSprite
local GuardianSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GuardianTrap$GuardianSprite", StatueSprite)
GuardianTrap.GuardianSprite = GuardianSprite

function GuardianSprite:init()
	StatueSprite.init(self)
	self:tint(0, 0, 1, Jm.f32(0.2))
end

function GuardianSprite:resetColor()
	StatueSprite.resetColor(self)
	self:tint(0, 0, 1, Jm.f32(0.2))
end

return GuardianTrap
