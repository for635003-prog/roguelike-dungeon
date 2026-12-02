-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Shopkeeper.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static `itemSelector` (an anonymous WndBag.ItemSelector) is
-- `Shopkeeper.getItemSelector()`, made on first use, as Alchemize's. The anonymous Actor that
-- cleanses the shop's gases is an Actor with its act assigned (docs/PORTING.md section 3); the
-- anonymous WndOptions of interact is made with Class.makeWith, since its constructor calls the
-- overridden `enabled`, `hasIcon` and `getIcon`. Java's String.length() and substring count UTF-16
-- units, as `jlength` and `jsub` do.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NPC = J.NPC
local Shopkeeper = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Shopkeeper", NPC)

Shopkeeper.MAX_BUYBACK_HISTORY = 3

function Shopkeeper:init()
	NPC.init(self)
	self.spriteClass = J.ShopkeeperSprite

	self._properties:add(J.Char.Property.IMMOVABLE)

	self.buybackItems = Class.make(J.ArrayList)

	self.turnsSinceHarmed = -1
end

function Shopkeeper:landmark(): any
	return J.Notes.Landmark.SHOP
end

function Shopkeeper:act(): boolean
	if self.turnsSinceHarmed >= 0 then
		self.turnsSinceHarmed += 1
	end

	self.sprite:turnTo(self.pos, J.Dungeon.hero.pos)
	self:spend(J.Actor.TICK)
	return NPC.act(self)
end

function Shopkeeper:damage(_dmg: number, _src: any)
	self:processHarm()
end

function Shopkeeper:add(buff: any): boolean
	if buff.type == J.Buff.buffType.NEGATIVE then
		self:processHarm()
	end
	return false
end

function Shopkeeper:processHarm()
	local Dungeon = J.Dungeon

	--do nothing if the shopkeeper is out of the hero's FOV
	if not Dungeon.level.heroFOV[self.pos] then
		return
	end

	if self.turnsSinceHarmed == -1 then
		self.turnsSinceHarmed = 0
		self:yell(J.Messages.get(self, "warn"))

		--use a new actor as we can't clear the gas while we're in the middle of processing it
		local Actor = J.Actor
		local cleanser = Class.make(Actor)
		cleanser._actPriority = Actor.VFX_PRIO
		cleanser.act = function(this: any): boolean
			local level = Dungeon.level
			--cleanses all harmful blobs in the shop
			local blobs = Class.make(J.ArrayList)
			for _, c in Class.make(J.BlobImmunity):immunities() do
				local b = level.blobs:get(c)
				if b ~= nil and b.volume > 0 then
					blobs:add(b)
				end
			end

			local PathFinder = J.PathFinder
			PathFinder.buildDistanceMap(self.pos, J.BArray.not_(level.solid, nil), 4)

			for i = 0, level:length() - 1 do
				if PathFinder.distance[i] < J.Jm.INT_MAX then
					local affected = false
					for _, blob in blobs do
						if blob.cur[i] > 0 then
							blob:clear(i)
							affected = true
						end
					end

					if affected and level.heroFOV[i] then
						J.CellEmitter.get(i):burst(J.Speck.factory(J.Speck.DISCOVER), 2)
					end
				end
			end
			Actor.remove(this)
			return true
		end
		Actor.add(cleanser)

	--There is a 1 turn buffer before more damage/debuffs make the shopkeeper flee
	--This is mainly to prevent stacked effects from causing an instant flee
	elseif self.turnsSinceHarmed >= 1 then
		self:flee()
	end
end

function Shopkeeper:flee()
	self:destroy()

	J.Notes.remove(self:landmark())
	local GLog = J.GLog
	GLog.newLine()
	GLog.n(J.Messages.get(self, "flee"))

	if self.sprite ~= nil then
		self.sprite:killAndErase()
		J.CellEmitter.get(self.pos):burst(J.ElmoParticle.FACTORY, 6)
	end
end

function Shopkeeper:destroy()
	NPC.destroy(self)
	local Heap = J.Heap
	for _, heap in J.Dungeon.level.heaps:valueList() do
		if heap.type == Heap.Type.FOR_SALE then
			if Class.isA(J.ShatteredPixelDungeon.scene(), J.GameScene) then
				J.CellEmitter.get(heap.pos):burst(J.ElmoParticle.FACTORY, 4)
			end
			if heap:size() == 1 then
				heap:destroy()
			else
				heap.items:removeAt(heap:size() - 1)
				heap.type = Heap.Type.HEAP
			end
		end
	end
end

function Shopkeeper:reset(): boolean
	return true
end

--shopkeepers are greedy!
function Shopkeeper.sellPrice(item: any): number
	return item:value() * 5 * (J.Dungeon.depth // 5 + 1)
end

function Shopkeeper.sell(): any
	return J.GameScene.selectItem(Shopkeeper.getItemSelector())
end

function Shopkeeper.canSell(item: any): boolean
	if item:value() <= 0 then
		return false
	end
	if item.unique and not item.stackable then
		return false
	end
	if Class.isA(item, J.Armor) and item:checkSeal() ~= nil then
		return false
	end
	if item:isEquipped(J.Dungeon.hero) and item.cursed then
		return false
	end
	return true
end

local itemSelector: any = nil

-- the private static itemSelector, made on first use (see the header)
function Shopkeeper.getItemSelector(): any
	if itemSelector ~= nil then
		return itemSelector
	end
	local selector = Class.make(J.WndBag.ItemSelector)
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(Shopkeeper, "sell")
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return Shopkeeper.canSell(item)
	end
	selector.onSelect = function(_s: any, item: any)
		local Dungeon = J.Dungeon
		if item ~= nil and Dungeon.hero ~= nil and Dungeon.hero:isAlive() then
			local parentWnd = Shopkeeper.sell()
			J.GameScene.show(Class.make(J.WndTradeItem, item, parentWnd))
		end
	end
	itemSelector = selector
	return selector
end

-- Java's String.length(): UTF-16 code units
local function jlength(s: string): number
	local n = 0
	for _, c in utf8.codes(s) do
		n += if c >= 0x10000 then 2 else 1
	end
	return n
end

-- Java's s.substring(0, n), n in UTF-16 code units (never splitting a pair in these texts)
local function jsub(s: string, n: number): string
	local units = 0
	for p, c in utf8.codes(s) do
		local w = if c >= 0x10000 then 2 else 1
		if units + w > n then
			return string.sub(s, 1, p - 1)
		end
		units += w
	end
	return s
end

function Shopkeeper:interact(c: any): boolean
	local Dungeon = J.Dungeon
	if c ~= Dungeon.hero then
		return true
	end
	J.Game.runOnRenderThread(function()
		local Messages = J.Messages
		local options: { string } = {}
		local maxLen = if J.PixelScene.landscape() then 30 else 25
		table.insert(options, Messages.get(self, "sell"))
		table.insert(options, Messages.get(self, "talk"))
		for _, item in self.buybackItems do
			local option = Messages.get(J.Heap, "for_sale", item:value(), Messages.titleCase(item:title()))
			if jlength(option) > maxLen then
				option = jsub(option, maxLen - 3) .. "..."
			end
			table.insert(options, option)
		end
		local CurrencyIndicator = J.CurrencyIndicator
		CurrencyIndicator.showGold = true
		local WndOptions = J.WndOptions
		local wnd = Class.makeWith(WndOptions, {
			enabled = function(this: any, index: number): boolean
				if index > 1 then
					return Dungeon.gold >= self.buybackItems:get(index - 2):value()
				else
					return WndOptions.enabled(this, index)
				end
			end,
			hasIcon = function(_this: any, index: number): boolean
				return index > 1
			end,
			getIcon = function(_this: any, index: number): any
				if index > 1 then
					return Class.make(J.ItemSprite, self.buybackItems:get(index - 2))
				end
				return nil
			end,
		}, self:sprite_(), Messages.titleCase(self:name()), self:description(), table.unpack(options))
		wnd.onSelect = function(this: any, index: number)
			WndOptions.onSelect(this, index)
			if index == 0 then
				Shopkeeper.sell()
			elseif index == 1 then
				J.GameScene.show(
					Class.make(J.WndTitledMessage, self:sprite_(), Messages.titleCase(self:name()), self:chatText())
				)
			elseif index > 1 then
				J.GLog.i(Messages.get(self, "buyback"))
				local returned = self.buybackItems:removeAt(index - 2)
				Dungeon.gold -= returned:value()
				J.Statistics.goldCollected -= returned:value()
				local MissileWeapon = J.MissileWeapon
				if Class.isA(returned, MissileWeapon) and returned:isUpgradable() then
					J.Buff
						.affect(Dungeon.hero, MissileWeapon.UpgradedSetTracker).levelThresholds
						:put(returned.setID, returned:level())
				end
				if not returned:doPickUp(Dungeon.hero) then
					Dungeon.level:drop(returned, Dungeon.hero.pos)
				end
			end
		end
		wnd.hide = function(this: any)
			WndOptions.hide(this)
			CurrencyIndicator.showGold = false
		end
		J.GameScene.show(wnd)
	end)
	return true
end

function Shopkeeper:chatText(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	if Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		return Messages.get(self, "talk_ascent")
	end
	local depth = Dungeon.depth
	if depth == 11 then
		return Messages.get(self, "talk_caves")
	elseif depth == 16 then
		return Messages.get(self, "talk_city")
	elseif depth == 20 then
		return Messages.get(self, "talk_halls")
	end
	-- case 6: default:
	return Messages.get(self, "talk_prison_intro")
		.. "\n\n"
		.. Messages.get(self, "talk_prison_" .. Dungeon.hero.heroClass:name())
end

Shopkeeper.BUYBACK_ITEMS = "buyback_items"

Shopkeeper.TURNS_SINCE_HARMED = "turns_since_harmed"

function Shopkeeper:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(Shopkeeper.BUYBACK_ITEMS, self.buybackItems)
	bundle:put(Shopkeeper.TURNS_SINCE_HARMED, self.turnsSinceHarmed)
end

function Shopkeeper:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.buybackItems:clear()
	if bundle:contains(Shopkeeper.BUYBACK_ITEMS) then
		for _, i in bundle:getCollection(Shopkeeper.BUYBACK_ITEMS) do
			self.buybackItems:add(i)
		end
	end
	self.turnsSinceHarmed = if bundle:contains(Shopkeeper.TURNS_SINCE_HARMED)
		then bundle:getInt(Shopkeeper.TURNS_SINCE_HARMED)
		else -1
end

return Shopkeeper
