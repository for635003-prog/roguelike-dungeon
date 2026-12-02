-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GoldenMimic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mimic = J.Mimic
local GoldenMimic = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GoldenMimic", Mimic)

local function stealthyMimics(): boolean
	local MimicTooth = J.MimicTooth
	return MimicTooth.stealthyMimics()
end

function GoldenMimic:init()
	Mimic.init(self)
	self.spriteClass = J.MimicSprite.Golden
end

function GoldenMimic:name(): string
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return J.Messages.get(J.Heap, "locked_chest")
	else
		return Mimic.name(self)
	end
end

function GoldenMimic:description(): string
	local Messages = J.Messages
	if self.alignment == J.Char.Alignment.NEUTRAL then
		if stealthyMimics() then
			return Messages.get(J.Heap, "locked_chest_desc")
		else
			return Messages.get(J.Heap, "locked_chest_desc") .. "\n\n" .. Messages.get(self, "hidden_hint")
		end
	else
		return Mimic.description(self)
	end
end

function GoldenMimic:stopHiding()
	local Dungeon = J.Dungeon
	self.state = self.HUNTING
	if self.sprite ~= nil then
		self.sprite:idle()
	end
	if J.Actor.chars():contains(self) and Dungeon.level.heroFOV[self.pos] then
		self.enemy = Dungeon.hero
		self.target = Dungeon.hero.pos
		J.GLog.w(J.Messages.get(self, "reveal"))
		local Speck = J.Speck
		J.CellEmitter.get(self.pos):burst(Speck.factory(Speck.STAR), 10)
		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.MIMIC, 1, f32(0.85))
	end
end

function GoldenMimic:setLevel(level: number)
	Mimic.setLevel(self, Jm.round(f32(level * f32(1.33))))
end

function GoldenMimic:generatePrize(useDecks: boolean)
	Mimic.generatePrize(self, useDecks)
	--all existing prize items are guaranteed uncursed, and have a 50% chance to be +1 if they were +0
	for _, i in self.items do
		if Class.isA(i, J.EquipableItem) or Class.isA(i, J.Wand) then
			i.cursed = false
			i.cursedKnown = true
			if Class.isA(i, J.Weapon) and i:hasCurseEnchant() then
				i:enchant(nil)
			end
			if Class.isA(i, J.Armor) and i:hasCurseGlyph() then
				i:inscribe(nil)
			end
			if not Class.isA(i, J.Artifact) and i:level() == 0 and J.Random.Int(2) == 0 then
				i:upgrade()
			end
		end
	end
end

return GoldenMimic
