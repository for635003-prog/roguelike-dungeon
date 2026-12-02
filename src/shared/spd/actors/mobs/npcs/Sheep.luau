-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Sheep.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local NPC = J.NPC
local Sheep = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Sheep", NPC)

local LINE_KEYS = J.JArray.of("Baa!", "Baa?", "Baa.", "Baa...")

local LIFESPAN = "lifespan"

function Sheep:init()
	NPC.init(self)
	self.spriteClass = J.SheepSprite

	self.lifespan = 0
end

function Sheep:act(): boolean
	if J.Dungeon.level.heroFOV[self.pos] then
		J.Bestiary.setSeen(Class.of(self))
	end

	self.HP = 0

	self:destroy()
	self.sprite:die()
	return true
end

function Sheep:initialize(lifespan: number)
	self.lifespan = lifespan
	self:spend(f32(lifespan + J.Random.Float(-2, 2)))
end

function Sheep:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function Sheep:damage(_dmg: number, _src: any)
	--do nothing
end

function Sheep:add(_buff: any): boolean
	return false
end

function Sheep:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Random = J.Random
	J.Bestiary.setSeen(Class.of(self))

	self.sprite:showStatus(J.CharSprite.NEUTRAL, J.Messages.get(self, Random.element(LINE_KEYS)))
	if c == Dungeon.hero then
		Dungeon.hero:spendAndNext(1)
		local pitch = Random.Float(f32(0.91), f32(1.1))
		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.SHEEP, 1, pitch)
		--sheep summoned by woolly bomb can be dispelled by interacting
		if self.lifespan >= 20 then
			self:spend(-self:cooldown())
		end
	end
	return true
end

function Sheep:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(LIFESPAN, self.lifespan)
end

function Sheep:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.lifespan = bundle:getInt(LIFESPAN)
end

return Sheep
