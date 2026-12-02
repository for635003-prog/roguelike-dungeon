-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/EbonyMimic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mimic = J.Mimic
local EbonyMimic = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.EbonyMimic", Mimic)

function EbonyMimic:init()
	Mimic.init(self)
	self.spriteClass = J.MimicSprite.Ebony
end

function EbonyMimic:name(): string
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return J.Messages.get(self, "hidden_name")
	else
		return Mimic.name(self)
	end
end

function EbonyMimic:description(): string
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return J.Messages.get(self, "hidden_desc")
	else
		return Mimic.description(self)
	end
end

function EbonyMimic:stealthy(): boolean
	return true
end

function EbonyMimic:stopHiding()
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
	if J.Actor.chars():contains(self) and Dungeon.level.map[self.pos] == J.Terrain.DOOR then
		J.Door.enter(self.pos)
	end
end

function EbonyMimic:damageRoll(): number
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return Jm.round(f32(Mimic.damageRoll(self) * 2)) --BIG damage on surprise
	else
		return Mimic.damageRoll(self)
	end
end

function EbonyMimic:generatePrize(useDecks: boolean)
	Mimic.generatePrize(self, useDecks)
	--add one extra random loot item, on top of the one granted by mimic tooth
	self.items:add(J.Generator.randomUsingDefaults())
	--all existing prize items are guaranteed uncursed, and are always at least +1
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
			if not Class.isA(i, J.Artifact) and i:level() == 0 then
				i:upgrade()
			end
		end
	end
end

return EbonyMimic
