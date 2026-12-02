-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CrystalMimic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Fleeing state is `CrystalMimic.Fleeing`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mimic = J.Mimic
local CrystalMimic = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalMimic", Mimic)

local Fleeing =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalMimic$Fleeing", J.Mob.Fleeing))
CrystalMimic.Fleeing = Fleeing

local function stealthyMimics(): boolean
	local MimicTooth = J.MimicTooth
	return MimicTooth.stealthyMimics()
end

function CrystalMimic:init()
	Mimic.init(self)
	self.spriteClass = J.MimicSprite.Crystal

	self.FLEEING = Class.make(Fleeing, self)
end

function CrystalMimic:name(): string
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return J.Messages.get(J.Heap, "crystal_chest")
	else
		return Mimic.name(self)
	end
end

function CrystalMimic:description(): string
	local Messages = J.Messages
	local Heap = J.Heap
	if self.alignment == J.Char.Alignment.NEUTRAL then
		local desc = nil
		for _, i in self.items do
			if Class.isA(i, J.Artifact) then
				desc = Messages.get(Heap, "crystal_chest_desc", Messages.get(Heap, "artifact"))
				break
			elseif Class.isA(i, J.Ring) then
				desc = Messages.get(Heap, "crystal_chest_desc", Messages.get(Heap, "ring"))
				break
			elseif Class.isA(i, J.Wand) then
				desc = Messages.get(Heap, "crystal_chest_desc", Messages.get(Heap, "wand"))
				break
			end
		end
		if desc == nil then
			desc = Messages.get(Heap, "locked_chest_desc")
		end
		if not stealthyMimics() then
			desc ..= "\n\n" .. Messages.get(self, "hidden_hint")
		end
		return desc
	else
		return Mimic.description(self)
	end
end

--does not deal bonus damage, steals instead. See attackProc
function CrystalMimic:damageRoll(): number
	if self.alignment == J.Char.Alignment.NEUTRAL then
		self.alignment = J.Char.Alignment.ENEMY
		local dmg = Mimic.damageRoll(self)
		self.alignment = J.Char.Alignment.NEUTRAL
		return dmg
	else
		return Mimic.damageRoll(self)
	end
end

function CrystalMimic:stopHiding()
	local Dungeon = J.Dungeon
	self.state = self.FLEEING
	if self.sprite ~= nil then
		self.sprite:idle()
	end
	--haste for 2 turns if attacking
	if self.alignment == J.Char.Alignment.NEUTRAL then
		J.Buff.affect(self, J.Haste, 2)
	else
		J.Buff.affect(self, J.Haste, 1)
	end
	if J.Actor.chars():contains(self) and Dungeon.level.heroFOV[self.pos] then
		self.enemy = Dungeon.hero
		self.target = Dungeon.hero.pos
		J.GLog.w(J.Messages.get(self, "reveal"))
		local Speck = J.Speck
		J.CellEmitter.get(self.pos):burst(Speck.factory(Speck.STAR), 10)
		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.MIMIC, 1, f32(1.25))
	end
end

function CrystalMimic:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	if self.alignment == J.Char.Alignment.NEUTRAL and enemy == Dungeon.hero then
		self:steal(Dungeon.hero)
	else
		local candidates = Class.make(J.ArrayList)
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if Dungeon.level.passable[self.pos + i] and J.Actor.findChar(self.pos + i) == nil then
				candidates:add(self.pos + i)
			end
		end

		if not candidates:isEmpty() then
			J.ScrollOfTeleportation.appear(enemy, J.Random.element(candidates))
		end

		if self.alignment == J.Char.Alignment.ENEMY then
			self.state = self.FLEEING
		end
	end
	return Mimic.attackProc(self, enemy, damage)
end

function CrystalMimic:steal(hero: any)
	local tries = 10
	local item
	repeat
		item = hero.belongings:randomUnequipped()
		local again = tries > 0 and (item == nil or item.unique or item:level() > 0)
		tries -= 1
	until not again

	if item ~= nil and not item.unique and item:level() < 1 then
		J.GLog.w(J.Messages.get(self, "ate", item:name()))
		if not item.stackable then
			J.Dungeon.quickslot:convertToPlaceholder(item)
		end
		item:updateQuickslot()

		local Honeypot = J.Honeypot
		if Class.isA(item, Honeypot) then
			self.items:add(item:shatter(self, self.pos))
			item:detach(hero.belongings.backpack)
		else
			self.items:add(item:detach(hero.belongings.backpack))
			if Class.isA(item, J.Honeypot.ShatteredPot) then
				item:pickupPot(self)
			end
		end
	end
end

function CrystalMimic:generatePrize(_useDecks: boolean)
	--Crystal mimic already contains a prize item. Just guarantee it isn't cursed.
	for _, i in self.items do
		i.cursed = false
		i.cursedKnown = true
	end
end

function Fleeing:escaped()
	local mob = self.mob
	local Dungeon = J.Dungeon
	if not Dungeon.level.heroFOV[mob.pos] and Dungeon.level:distance(Dungeon.hero.pos, mob.pos) >= 6 then
		J.GLog.n(J.Messages.get(CrystalMimic, "escaped"))
		mob:destroy()
		mob.sprite:killAndErase()
	else
		mob.state = mob.WANDERING
	end
end

function Fleeing:nowhereToRun()
	local mob = self.mob
	J.Mob.Fleeing.nowhereToRun(self)
	if mob.state == mob.HUNTING then
		mob:spend(-J.Actor.TICK) --crystal mimics are fast!
	end
end

return CrystalMimic
