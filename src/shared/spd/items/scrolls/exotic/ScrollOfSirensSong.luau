-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfSirensSong.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field initializer's anonymous CellSelector.Listener `targeter` is made per scroll in init,
-- its onSelect is `onTargetSelect`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfSirensSong =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfSirensSong", ExoticScroll)

ScrollOfSirensSong.identifiedByUse = false

function ScrollOfSirensSong:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_SIREN

	local scroll = self
	local targeter = Class.make(J.CellSelector.Listener)
	targeter.onSelect = function(_: any, cell: number?)
		scroll:onTargetSelect(cell)
	end
	targeter.prompt = function(_: any): string
		return J.Messages.get(ScrollOfSirensSong, "prompt")
	end
	self.targeter = targeter
end

function ScrollOfSirensSong:doRead()
	local Item = J.Item
	if not self:isKnown() then
		self:identify()
		Item.curItem = self:detach(Item.curUser.belongings.backpack)
		ScrollOfSirensSong.identifiedByUse = true
	else
		ScrollOfSirensSong.identifiedByUse = false
	end
	J.GameScene.selectCell(self.targeter)
end

-- targeter.onSelect(cell)
function ScrollOfSirensSong:onTargetSelect(cell: number?)
	local Item = J.Item
	local curUser = Item.curUser
	local Dungeon = J.Dungeon
	local Char = J.Char
	local Buff = J.Buff
	local Charm = J.Charm
	local Speck = J.Speck
	local GLog = J.GLog
	local Messages = J.Messages

	if cell == nil and self:isKnown() then
		return
	end

	local target = nil
	if cell ~= nil then
		local ch = J.Actor.findChar(cell)
		if ch ~= nil and ch.alignment ~= Char.Alignment.ALLY and Class.isA(ch, J.Mob) then
			target = ch
		end
	end

	if target == nil and not self.anonymous and not ScrollOfSirensSong.identifiedByUse then
		GLog.w(Messages.get(ScrollOfSirensSong, "cancel"))
		return
	else
		curUser.sprite:centerEmitter():start(Speck.factory(Speck.HEART), 0.2, 5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHARMS)
		J.Sample.INSTANCE:playDelayed(J.Assets.Sounds.LULLABY, 0.1)

		for _, mob in Dungeon.level.mobs:toArray() do
			if Dungeon.level.heroFOV[mob.pos] and mob ~= target and mob.alignment ~= Char.Alignment.ALLY then
				Buff.affect(mob, Charm, Charm.DURATION).object = curUser:id()
				mob.sprite:centerEmitter():start(Speck.factory(Speck.HEART), 0.2, 5)
			end
		end

		if target ~= nil then
			if not target:isImmune(ScrollOfSirensSong.Enthralled) then
				J.AllyBuff.affectAndLoot(target, curUser, ScrollOfSirensSong.Enthralled)
			else
				Buff.affect(target, Charm, Charm.DURATION).object = curUser:id()
			end
			target.sprite:centerEmitter():burst(Speck.factory(Speck.HEART), 10)
		else
			GLog.w(Messages.get(ScrollOfSirensSong, "no_target"))
		end

		if not ScrollOfSirensSong.identifiedByUse then
			Item.curItem:detach(curUser.belongings.backpack)
		end
		ScrollOfSirensSong.identifiedByUse = false

		self:readAnimation()
	end
end

-- ---------- Enthralled ----------

local AllyBuff = J.AllyBuff
local Enthralled =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfSirensSong$Enthralled", AllyBuff)
ScrollOfSirensSong.Enthralled = Enthralled

function Enthralled:init()
	AllyBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Enthralled:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.HEARTS)
	else
		self.target.sprite:remove(State.HEARTS)
	end
end

function Enthralled:icon(): number
	return J.BuffIndicator.HEART
end

return ScrollOfSirensSong
