-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/ArmoredStatue.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `armor` shares its name with the method, so it is `_armor` (docs/PORTING.md
-- section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Statue = J.Statue
local ArmoredStatue = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.ArmoredStatue", Statue)

local ARMOR = "armor"

function ArmoredStatue:init()
	Statue.init(self)
	local Dungeon = J.Dungeon
	self.spriteClass = J.StatueSprite

	self._armor = nil

	-- the constructor's body
	--double HP
	self.HT = 30 + Dungeon.depth * 10
	self.HP = self.HT
end

function ArmoredStatue:createWeapon(useDecks: boolean)
	Statue.createWeapon(self, useDecks)
	self._armor = J.Generator.randomArmor()
	self._armor.cursed = false
	self._armor:inscribe(J.Armor.Glyph.random())
end

function ArmoredStatue:storeInBundle(bundle: any)
	Statue.storeInBundle(self, bundle)
	bundle:put(ARMOR, self._armor)
end

function ArmoredStatue:restoreFromBundle(bundle: any)
	Statue.restoreFromBundle(self, bundle)
	self._armor = bundle:get(ARMOR)
end

function ArmoredStatue:drRoll(): number
	return Statue.drRoll(self) + J.Random.NormalIntRange(self._armor:DRMin(), self._armor:DRMax())
end

--used in some glyph calculations
function ArmoredStatue:armor(): any
	return self._armor
end

function ArmoredStatue:defenseProc(enemy: any, damage: number): number
	damage = self._armor:proc(enemy, self, damage)
	return Statue.defenseProc(self, enemy, damage)
end

function ArmoredStatue:glyphLevel(cls: any): number
	if self._armor ~= nil and self._armor:hasGlyph(cls, self) then
		return math.max(Statue.glyphLevel(self, cls), self._armor:buffedLvl())
	else
		return Statue.glyphLevel(self, cls)
	end
end

function ArmoredStatue:sprite_(): any
	local sprite = Statue.sprite_(self)
	if self._armor ~= nil then
		sprite:setArmor(self._armor.tier)
	else
		sprite:setArmor(3)
	end
	return sprite
end

function ArmoredStatue:defenseSkill(enemy: any): number
	return Jm.round(self._armor:evasionFactor(self, Statue.defenseSkill(self, enemy)))
end

function ArmoredStatue:die(cause: any)
	--silently duplicated in this case, so don't drop original armor
	if self:buff(J.Corrupting.CorruptingTracker) == nil then
		self._armor:identify(false)
		J.Dungeon.level:drop(self._armor, self.pos).sprite:drop()
	end
	Statue.die(self, cause)
end

function ArmoredStatue:description(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")
	if self._weapon ~= nil and self._armor ~= nil then
		desc ..= "\n\n" .. Messages.get(self, "desc_arm_wep", self._weapon:name(), self._armor:name())
	end
	return desc
end

return ArmoredStatue
