-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/ShardOfOblivion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- lootChanceMultiplier() and lootChanceMultiplier(level) are one function: no level is the held
-- trinket's. The static identifySelector, an anonymous WndBag.ItemSelector, is made on first use
-- by `ShardOfOblivion.getIdentifySelector()`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local ShardOfOblivion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ShardOfOblivion", Trinket)

ShardOfOblivion.AC_IDENTIFY = "IDENTIFY"

function ShardOfOblivion:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.OBLIVION_SHARD or 0
end

function ShardOfOblivion:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function ShardOfOblivion:statsDesc(): string
	if self:isIdentified() then
		return J.Messages.get(self, "stats_desc", self:buffedLvl() + 1)
	else
		return J.Messages.get(self, "stats_desc", 1)
	end
end

function ShardOfOblivion:actions(hero: any): any
	local actions = Trinket.actions(self, hero)
	actions:add(ShardOfOblivion.AC_IDENTIFY)
	return actions
end

function ShardOfOblivion:execute(hero: any, action: string?)
	if action == ShardOfOblivion.AC_IDENTIFY then
		J.Item.curUser = hero
		J.Item.curItem = self
		J.GameScene.selectItem(ShardOfOblivion.getIdentifySelector())
	else
		Trinket.execute(self, hero, action)
	end
end

local identifySelector: any = nil

function ShardOfOblivion.getIdentifySelector(): any
	if identifySelector ~= nil then
		return identifySelector
	end
	local WndBag = J.WndBag
	local s = Class.make(WndBag.ItemSelector)

	s.textPrompt = function(_self: any): string
		return J.Messages.get(ShardOfOblivion, "identify_prompt")
	end

	s.itemSelectable = function(_self: any, item: any): boolean
		return not item:isIdentified() and item:isUpgradable()
	end

	s.onSelect = function(_self: any, item: any)
		if item == nil then
			return
		end

		local curUser = J.Item.curUser
		local Talent = J.Talent
		local ready = false
		if Class.isA(item, J.Weapon) then
			ready = item:readyToIdentify()
			if item:isEquipped(curUser) and curUser:pointsInTalent(Talent.ADVENTURERS_INTUITION) == 2 then
				ready = true
			end
		elseif Class.isA(item, J.Armor) then
			ready = item:readyToIdentify()
			if item:isEquipped(curUser) and curUser:pointsInTalent(Talent.VETERANS_INTUITION) == 2 then
				ready = true
			end
		elseif Class.isA(item, J.Ring) then
			ready = item:readyToIdentify()
			if item:isEquipped(curUser) and curUser:pointsInTalent(Talent.THIEFS_INTUITION) == 2 then
				ready = true
			end
		elseif Class.isA(item, J.Wand) then
			ready = item:readyToIdentify()
		end

		local GLog, Messages = J.GLog, J.Messages
		if ready then
			item:identify()
			J.Badges.validateItemLevelAquired(item)
			curUser.sprite:operate(curUser.pos)
			J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
			curUser.sprite.parent:add(Class.make(J.Identification, curUser.sprite:center():offset(0, -16)))
			GLog.p(Messages.get(ShardOfOblivion, "identify"))
		else
			GLog.w(Messages.get(ShardOfOblivion, "identify_not_yet"))
		end
	end

	identifySelector = s
	return s
end

function ShardOfOblivion.passiveIDDisabled(): boolean
	return Trinket.trinketLevel(ShardOfOblivion) >= 0
end

-- ---------- WandUseTracker, ThrownUseTracker ----------

local FlavourBuff = J.FlavourBuff

local function tracker(name: string, icon: string): any
	local cls =
		Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ShardOfOblivion$" .. name, FlavourBuff)

	function cls:init()
		FlavourBuff.init(self)
		self.type = J.Buff.buffType.POSITIVE
	end

	cls.DURATION = 50

	function cls:icon(): number
		return J.BuffIndicator[icon]
	end

	function cls:tintIcon(image: any)
		image:hardlight(0, f32(0.6), 1)
	end

	function cls:iconFadePercent(): number
		return math.max(0, f32(f32(cls.DURATION - self:visualcooldown()) / cls.DURATION))
	end

	return cls
end

ShardOfOblivion.WandUseTracker = tracker("WandUseTracker", "WAND")
ShardOfOblivion.ThrownUseTracker = tracker("ThrownUseTracker", "THROWN_WEP")

function ShardOfOblivion.lootChanceMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ShardOfOblivion)
	end
	if (level :: number) < 0 then
		return 1
	end

	local hero = J.Dungeon.hero
	local belongings = hero.belongings
	local wornUnIDed = 0
	if belongings:weapon() ~= nil and not belongings:weapon():isIdentified() then
		wornUnIDed += 1
	end
	if belongings:secondWep() ~= nil and not belongings:secondWep():isIdentified() then
		wornUnIDed += 1
	end
	if belongings:armor() ~= nil and not belongings:armor():isIdentified() then
		wornUnIDed += 1
	end
	if belongings:ring() ~= nil and not belongings:ring():isIdentified() then
		wornUnIDed += 1
	end
	if belongings:misc() ~= nil and not belongings:misc():isIdentified() then
		wornUnIDed += 1
	end
	if hero:buff(ShardOfOblivion.WandUseTracker) ~= nil then
		wornUnIDed += 1
	end
	if hero:buff(ShardOfOblivion.ThrownUseTracker) ~= nil then
		wornUnIDed += 1
	end

	wornUnIDed = math.min(wornUnIDed, (level :: number) + 1)
	return f32(1 + f32(f32(0.2) * wornUnIDed))
end

return ShardOfOblivion
