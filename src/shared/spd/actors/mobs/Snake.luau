-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Snake.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Snake = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Snake", Mob)

function Snake:init()
	Mob.init(self)
	self.spriteClass = J.SnakeSprite

	self.HT = 4
	self.HP = self.HT
	self._defenseSkill = 25

	self.EXP = 2
	self.maxLvl = 7

	self.loot = J.Generator.Category.SEED
	self._lootChance = f32(0.25)
end

function Snake:damageRoll(): number
	return J.Random.NormalIntRange(1, 4)
end

function Snake:attackSkill(_target: any): number
	return 10
end

local dodges = 0

function Snake:defenseVerb(): string
	local Document = J.Document
	local Badges = J.Badges
	if J.Dungeon.level.heroFOV[self.pos] then
		dodges += 1
	end
	if
		(dodges >= 2 and not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_SURPRISE_ATKS))
		or (dodges >= 4 and not Badges.isUnlocked(Badges.Badge.BOSS_SLAIN_1))
	then
		J.GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_SURPRISE_ATKS)
		dodges = 0
	end
	return Mob.defenseVerb(self)
end

return Snake
