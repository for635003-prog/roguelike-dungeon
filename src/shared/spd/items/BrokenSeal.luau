-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/BrokenSeal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- WarriorShield's field `cooldown` shares its name with Actor's method cooldown(), so it is
-- `_cooldown` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Item = J.Item
local BrokenSeal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.BrokenSeal", Item)

BrokenSeal.AC_AFFIX = "AFFIX"

--only to be used from the quickslot, for tutorial purposes mostly.
BrokenSeal.AC_INFO = "INFO_WINDOW"

function BrokenSeal:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.SEAL or 0

	self.levelKnown = true
	self.cursedKnown = self.levelKnown
	self.unique = true
	self.bones = false

	self._defaultAction = BrokenSeal.AC_INFO

	self.glyph = nil
end

local function contains(classes: any, cls: any): boolean
	for _, c in classes do
		if c == cls then
			return true
		end
	end
	return false
end

function BrokenSeal:canTransferGlyph(): boolean
	if self.glyph == nil then
		return false
	end
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Glyph = J.Armor.Glyph
	Glyph.tables()
	if Dungeon.hero:pointsInTalent(Talent.RUNIC_TRANSFERENCE) == 2 then
		return true
	elseif
		Dungeon.hero:pointsInTalent(Talent.RUNIC_TRANSFERENCE) == 1
		and (contains(Glyph.common, Class.of(self.glyph)) or contains(Glyph.uncommon, Class.of(self.glyph)))
	then
		return true
	else
		return false
	end
end

function BrokenSeal:getGlyph(): any
	return self.glyph
end

function BrokenSeal:setGlyph(glyph: any)
	self.glyph = glyph
end

function BrokenSeal:maxShield(armTier: number, _armLvl: number): number
	-- 5-15, based on equip tier and iron will
	return 3 + 2 * armTier + J.Dungeon.hero:pointsInTalent(J.Talent.IRON_WILL)
end

function BrokenSeal:glowing(): any
	return if self.glyph ~= nil then self.glyph:glowing() else nil
end

function BrokenSeal:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(BrokenSeal.AC_AFFIX)
	return actions
end

function BrokenSeal:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == BrokenSeal.AC_AFFIX then
		Item.curItem = self
		J.GameScene.selectItem(BrokenSeal.armorSelector())
	elseif action == BrokenSeal.AC_INFO then
		J.GameScene.show(Class.make(J.WndUseItem, nil, self))
	end
end

--outgoing is either the seal itself as an item, or an armor the seal is affixed to
function BrokenSeal:affixToArmor(armor: any, outgoing: any)
	if armor ~= nil then
		local Dungeon = J.Dungeon
		local Messages = J.Messages
		local GLog = J.GLog
		local Sample = J.Sample
		if not armor.cursedKnown then
			GLog.w(Messages.get(BrokenSeal, "unknown_armor"))
		elseif armor.cursed and (self:getGlyph() == nil or not self:getGlyph():curse()) then
			GLog.w(Messages.get(BrokenSeal, "cursed_armor"))
		elseif
			armor.glyph ~= nil
			and self:getGlyph() ~= nil
			and (self:canTransferGlyph() or Class.isA(outgoing, BrokenSeal)) --if glyph is on the seal in isolation, always allow xfer
			and Class.of(armor.glyph) ~= Class.of(self:getGlyph())
		then
			local WndOptions = J.WndOptions
			local wnd = Class.make(
				WndOptions,
				Class.make(J.ItemSprite, J.ItemSpriteSheet.SEAL),
				Messages.get(BrokenSeal, "choose_title"),
				Messages.get(BrokenSeal, "choose_desc", armor.glyph:name(), self:getGlyph():name()),
				armor.glyph:name(),
				self:getGlyph():name()
			)
			wnd.onSelect = function(_this: any, index: number)
				if index == -1 then
					return
				end

				if outgoing == self then
					self:detach(Dungeon.hero.belongings.backpack)
				elseif Class.isA(outgoing, J.Armor) then
					outgoing:detachSeal()
				end

				if index == 0 then
					self:setGlyph(nil)
				end
				--if index is 1, then the glyph transfer happens in affixSeal

				GLog.p(Messages.get(BrokenSeal, "affix"))
				Dungeon.hero.sprite:operate(Dungeon.hero.pos)
				Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)
				armor:affixSeal(self)
			end
			wnd.hide = function(this: any)
				WndOptions.hide(this)
				Dungeon.hero:next()
			end
			J.GameScene.show(wnd)
		else
			if outgoing == self then
				self:detach(Dungeon.hero.belongings.backpack)
			elseif Class.isA(outgoing, J.Armor) then
				outgoing:detachSeal()
			end

			GLog.p(Messages.get(BrokenSeal, "affix"))
			Dungeon.hero.sprite:operate(Dungeon.hero.pos)
			Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)
			armor:affixSeal(self)
			Dungeon.hero:next()
		end
	end
end

function BrokenSeal:name(): string
	return if self.glyph ~= nil then self.glyph:name(Item.name(self)) else Item.name(self)
end

function BrokenSeal:info(): string
	local info = Item.info(self)
	if self.glyph ~= nil then
		info ..= "\n\n" .. J.Messages.get(self, "inscribed", self.glyph:name())
		info ..= " " .. self.glyph:desc()
	end
	return info
end

--scroll of upgrade can be used directly once, same as upgrading armor the seal is affixed to then removing it.
function BrokenSeal:isUpgradable(): boolean
	return self:level() == 0
end

-- the static anonymous WndBag.ItemSelector, made on first use
local selector: any = nil
function BrokenSeal.armorSelector(): any
	if selector == nil then
		local WndBag = J.WndBag
		selector = Class.make(WndBag.ItemSelector)
		function selector.textPrompt(_self: any): string
			return J.Messages.get(BrokenSeal, "prompt")
		end
		function selector.preferredBag(_self: any): any
			return J.Belongings.Backpack
		end
		function selector.itemSelectable(_self: any, item: any): boolean
			return Class.isA(item, J.Armor)
		end
		function selector.onSelect(_self: any, item: any)
			if Class.isA(item, J.Armor) then
				local seal = Item.curItem
				seal:affixToArmor(item, seal)
			end
		end
	end
	return selector
end

local GLYPH = "glyph"

function BrokenSeal:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(GLYPH, self.glyph)
end

function BrokenSeal:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.glyph = bundle:get(GLYPH)
end

-- ---------------- WarriorShield ----------------

local ShieldBuff = J.ShieldBuff
local WarriorShield = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.BrokenSeal$WarriorShield", ShieldBuff)
BrokenSeal.WarriorShield = WarriorShield

local COOLDOWN_START = 150

function WarriorShield:init()
	ShieldBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.detachesAtZero = false
	self.shieldUsePriority = 2

	self.armor = nil

	self._cooldown = 0
	self.turnsSinceEnemies = 0
	self.initialShield = 0
end

function WarriorShield:icon(): number
	local BuffIndicator = J.BuffIndicator
	if self:coolingDown() or self:shielding() > 0 or self._cooldown < 0 then
		return BuffIndicator.SEAL_SHIELD
	else
		return BuffIndicator.NONE
	end
end

function WarriorShield:tintIcon(icon: any)
	icon:resetColor()
	if self:coolingDown() and self:shielding() == 0 then
		icon:brightness(0.3)
	elseif self._cooldown < 0 then
		icon:invert()
	end
end

function WarriorShield:iconFadePercent(): number
	local GameMath = J.GameMath
	if self:shielding() > 0 then
		return GameMath.gate(0, f32(1 - f32(self:shielding() / self.initialShield)), 1)
	elseif self:coolingDown() then
		return GameMath.gate(0, f32(self._cooldown / COOLDOWN_START), 1)
	elseif self._cooldown < 0 then
		return GameMath.gate(0, f32((COOLDOWN_START + self._cooldown) / COOLDOWN_START), 1)
	else
		return 0
	end
end

function WarriorShield:iconTextDisplay(): string
	if self:shielding() > 0 then
		return tostring(self:shielding())
	elseif self:coolingDown() or self._cooldown < 0 then
		return tostring(self._cooldown)
	else
		return ""
	end
end

function WarriorShield:desc(): string
	local Messages = J.Messages
	if self:shielding() > 0 then
		return Messages.get(self, "desc_active", self:shielding(), self._cooldown)
	elseif self._cooldown < 0 then
		return Messages.get(self, "desc_negative_cooldown", self._cooldown)
	else
		return Messages.get(self, "desc_cooldown", self._cooldown)
	end
end

function WarriorShield:act(): boolean
	local Dungeon = J.Dungeon
	if self._cooldown > 0 and J.Regeneration.regenOn() then
		self._cooldown -= 1
	end

	if self:shielding() > 0 then
		if Dungeon.hero:visibleEnemies() == 0 and Dungeon.hero:buff(J.Combo) == nil then
			self.turnsSinceEnemies = f32(self.turnsSinceEnemies + J.HoldFast.buffDecayFactor(self.target))
			if self.turnsSinceEnemies >= 5 then
				if self._cooldown > 0 then
					local percentLeft = f32(self:shielding() / self.initialShield)
					--max of 50% cooldown refund
					self._cooldown =
						math.max(0, Jm.toInt(f32(self._cooldown - f32(COOLDOWN_START * f32(percentLeft / 2)))))
				end
				self:decShield(self:shielding())
			end
		else
			self.turnsSinceEnemies = 0
		end
	end

	if self:shielding() <= 0 and self:maxShield() <= 0 and self._cooldown == 0 then
		self:detach()
	end

	self:spend(J.Actor.TICK)
	return true
end

function WarriorShield:activate()
	self:incShield(self:maxShield())
	self._cooldown = math.max(0, self._cooldown + COOLDOWN_START)
	self.turnsSinceEnemies = 0
	self.initialShield = self:maxShield()
end

function WarriorShield:coolingDown(): boolean
	return self._cooldown > 0
end

function WarriorShield:reduceCooldown(percentage: number)
	self._cooldown -= Jm.round(f32(COOLDOWN_START * percentage))
	self._cooldown = math.max(self._cooldown, -COOLDOWN_START)
end

function WarriorShield:setArmor(arm: any)
	self.armor = arm
end

function WarriorShield:maxShield(): number
	local target = self.target
	local Talent = J.Talent
	--metamorphed iron will logic
	if target.heroClass ~= J.HeroClass.WARRIOR and target:hasTalent(Talent.IRON_WILL) then
		return target:pointsInTalent(Talent.IRON_WILL)
	end

	local armor = self.armor
	if armor ~= nil and armor:isEquipped(target) and armor:checkSeal() ~= nil then
		return armor:checkSeal():maxShield(armor.tier, armor:level())
	else
		return 0
	end
end

WarriorShield.COOLDOWN = "cooldown"
WarriorShield.TURNS_SINCE_ENEMIES = "turns_since_enemies"
WarriorShield.INITIAL_SHIELD = "initial_shield"

function WarriorShield:storeInBundle(bundle: any)
	ShieldBuff.storeInBundle(self, bundle)
	bundle:put(WarriorShield.COOLDOWN, self._cooldown)
	bundle:put(WarriorShield.TURNS_SINCE_ENEMIES, self.turnsSinceEnemies)
	bundle:put(WarriorShield.INITIAL_SHIELD, self.initialShield)
end

function WarriorShield:restoreFromBundle(bundle: any)
	ShieldBuff.restoreFromBundle(self, bundle)
	if bundle:contains(WarriorShield.COOLDOWN) then
		self._cooldown = bundle:getInt(WarriorShield.COOLDOWN)
		self.turnsSinceEnemies = bundle:getFloat(WarriorShield.TURNS_SINCE_ENEMIES)
		self.initialShield = bundle:getInt(WarriorShield.INITIAL_SHIELD)

	--if we have shield from pre-3.1, have it last a bit
	elseif self:shielding() > 0 then
		self.turnsSinceEnemies = -100
		self.initialShield = self:shielding()
	end
end

return BrokenSeal
