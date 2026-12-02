-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Crystal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowings are made on first use, by the view that asks for them (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Crystal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Crystal", Enchantment)

local LIGHT_BLUE: any = nil
local FLAW: any = nil
local CRACK: any = nil

function Crystal:init()
	self.durability = 100

	--used for displaying durability to the player, prevents message spam
	--essentially it has a 'lag' of up to 10 points while self-repairing
	self.visualDurability = 100

	self.thrownWeapon = false
end

local function ghostHero(): any
	return J.DriedRose.GhostHero
end

function Crystal:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local Dungeon = J.Dungeon
	local Hero = J.Hero
	local GhostHero = ghostHero()
	local GLog = J.GLog
	local Messages = J.Messages
	if attacker == Dungeon.hero or Class.isA(attacker, GhostHero) then
		if Class.isA(weapon, J.MissileWeapon) then
			self:setThrownWep() --we piggyback on thrown weapon durability, don't change our own
		else
			self.thrownWeapon = false
			--lasts for an average of 50 attacks at normal speed at +0...
			local avgUses = 50
			--scaling down to 30 attacks at +6 (except spirit bow, which is always 50)
			if Class.isA(weapon, J.MeleeWeapon) then
				avgUses = f32(avgUses - math.min(20, f32(f32(20 * weapon:buffedLvl()) / 6)))
			end
			self.durability = f32(
				self.durability
					- f32(
						f32(J.Random.NormalFloat(f32(0.5), f32(1.5)) * f32(100 / avgUses))
							* weapon:delayFactor(attacker)
					)
			)

			local prevHeuristicDur = self.visualDurability
			self.visualDurability = J.GameMath.gate(f32(self.durability - 10), self.visualDurability, self.durability)

			if prevHeuristicDur > 50 and self.visualDurability <= 50 then
				if Class.isA(attacker, Hero) then
					GLog.w(Messages.get(self, "alert_flawed"))
				elseif Class.isA(attacker, GhostHero) then
					GLog.w(Messages.get(self, "alert_flawed_ghost"))
				end
			elseif prevHeuristicDur > 10 and self.visualDurability <= 10 then
				--cannot go from flawed to shattered
				self.durability = math.max(self.durability, 1)
				self.visualDurability = math.max(self.visualDurability, 1)

				J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
				J.Splash.at(attacker.pos, 0x0088FF, 5)
				if Class.isA(attacker, Hero) then
					GLog.n(Messages.get(self, "alert_cracked"))
				elseif Class.isA(attacker, GhostHero) then
					GLog.n(Messages.get(self, "alert_cracked_ghost"))
				end
			elseif self.visualDurability <= 0 then
				J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
				J.Splash.at(attacker.pos, 0x0088FF, 15)
				weapon:enchant(nil)
				if Class.isA(attacker, Hero) then
					GLog.n(Messages.get(self, "alert_shattered"))
				elseif Class.isA(attacker, GhostHero) then
					GLog.n(Messages.get(self, "alert_shattered_ghost"))
				end
			end
		end
	end

	if Class.isA(attacker, Hero) then
		J.Buff.affect(attacker, Crystal.CrystalRepair)
	elseif Class.isA(attacker, GhostHero) then
		J.Buff.affect(Dungeon.hero, Crystal.CrystalRepair)
	end

	local magicDmg = math.ceil(f32(f32(damage * f32(0.33)) * Enchantment.genericProcChanceMultiplier(attacker)))
	defender:damage(magicDmg, self)

	return damage
end

function Crystal:setThrownWep()
	self.thrownWeapon = true
end

function Crystal:setDurability(amount: number)
	self.durability = amount
	self.visualDurability = amount
end

function Crystal:repair(w: any, inRose: boolean, amount: number)
	local GLog = J.GLog
	local Messages = J.Messages
	if Class.isA(w, J.MissileWeapon) then
		amount = f32(amount / 2) --crystal thrown weapons repair more slowly
		if w:durabilityLeft() < 100 then
			w:repair(amount)
			if w:durabilityLeft() == 100 then
				GLog.p(Messages.get(self, "alert_fixed"))
			end
		end
	else
		self.durability = math.min(100, f32(self.durability + amount))
		local prevHeuristicDur = self.visualDurability
		self.visualDurability = math.max(self.visualDurability, f32(self.durability - 10))

		if self.durability == 100 then
			if self.visualDurability == 90 then
				if not inRose then
					GLog.p(Messages.get(self, "alert_fixed"))
				else
					GLog.p(Messages.get(self, "alert_fixed_ghost"))
				end
			end
			self.visualDurability = 100
		elseif prevHeuristicDur < 50 and self.visualDurability >= 50 then
			if not inRose then
				GLog.p(Messages.get(self, "alert_noflaw"))
			else
				GLog.p(Messages.get(self, "alert_noflaw_ghost"))
			end
		elseif prevHeuristicDur < 10 and self.visualDurability >= 10 then
			if not inRose then
				GLog.p(Messages.get(self, "alert_nocrack"))
			else
				GLog.p(Messages.get(self, "alert_nocrack_ghost"))
			end
		end
	end
	J.Item.updateQuickslot()
end

function Crystal:glowing(): any
	local Glowing = J.ItemSprite.Glowing
	if self.visualDurability > 50 or self.thrownWeapon then
		if LIGHT_BLUE == nil then
			LIGHT_BLUE = Class.make(Glowing, 0x0088FF)
		end
		return LIGHT_BLUE
	elseif self.visualDurability > 10 then
		if FLAW == nil then
			FLAW = Class.make(Glowing, 0x0088FF, f32(0.5))
		end
		return FLAW
	else
		if CRACK == nil then
			CRACK = Class.make(Glowing, 0x0088FF, f32(0.25))
		end
		return CRACK
	end
end

function Crystal:desc(): string
	local Messages = J.Messages
	local desc = Enchantment.desc(self)
	if self.thrownWeapon then
		desc ..= " " .. Messages.get(self, "desc_thrown")
	elseif self.visualDurability == 100 then
		desc ..= " " .. Messages.get(self, "desc_perfect")
	elseif self.visualDurability > 50 then
		desc ..= " " .. Messages.get(self, "desc_fine")
	elseif self.visualDurability > 10 then
		desc ..= " " .. Messages.get(self, "desc_flawed")
	else
		desc ..= " _" .. Messages.get(self, "desc_cracked") .. "_"
	end
	return desc
end

local DURABILITY = "durability"
local VISUAL_DUR = "visual_dur"
local THROWN_WEP = "thrown_wep"

function Crystal:restoreFromBundle(bundle: any)
	self.durability = bundle:getFloat(DURABILITY)
	self.visualDurability = bundle:getFloat(VISUAL_DUR)
	self.thrownWeapon = bundle:getBoolean(THROWN_WEP)
end

function Crystal:storeInBundle(bundle: any)
	bundle:put(DURABILITY, self.durability)
	bundle:put(VISUAL_DUR, self.visualDurability)
	bundle:put(THROWN_WEP, self.thrownWeapon)
end

-- ---------- CrystalRepair ----------

local Buff = J.Buff
local CrystalRepair =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Crystal$CrystalRepair", Buff)
Crystal.CrystalRepair = CrystalRepair

function CrystalRepair:init()
	Buff.init(self)
	self.revivePersists = true
end

function CrystalRepair:act(): boolean
	if J.Regeneration.regenOn() then
		if Class.isA(self.target, J.Hero) then
			for _, w in self.target.belongings:getAllItems(J.Weapon) do
				if Class.isA(w.enchantment, Crystal) then
					w.enchantment:repair(w, false, f32(0.2))
				end
			end
			local rose = self.target.belongings:getItem(J.DriedRose)
			if rose ~= nil and rose:ghostWeapon() ~= nil and Class.isA(rose:ghostWeapon().enchantment, Crystal) then
				rose:ghostWeapon().enchantment:repair(rose:ghostWeapon(), true, f32(0.2))
			end
		end
	end

	self:spend(J.Actor.TICK)
	return true
end

return Crystal
