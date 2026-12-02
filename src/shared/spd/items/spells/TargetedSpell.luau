-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/TargetedSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static `targeter`, a CellSelector.Listener, is made on first use by
-- `TargetedSpell.getTargeter()`, as Wand's zapper.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Spell = J.Spell
local TargetedSpell = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.TargetedSpell", Spell)

function TargetedSpell:init()
	Spell.init(self)
	self.collisionProperties = J.Ballistica.PROJECTILE
end

function TargetedSpell:onCast(_hero: any)
	J.GameScene.selectCell(TargetedSpell.getTargeter())
end

-- protected abstract void affectTarget( Ballistica bolt, Hero hero );
function TargetedSpell:affectTarget(_bolt: any, _hero: any)
	error("TargetedSpell.affectTarget is abstract")
end

function TargetedSpell:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(
		curUser.sprite.parent,
		MagicMissile.MAGIC_MISSILE,
		curUser.sprite,
		bolt.collisionPos,
		callback
	)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function TargetedSpell:onSpellused()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)
	J.Invisibility.dispel()
	J.Item.updateQuickslot()
	curUser:spendAndNext(self:timeToCast())
	J.Catalog.countUse(Class.of(self))
	if J.Random.Float() < self.talentChance then
		J.Talent.onScrollUsed(curUser, curUser.pos, self.talentFactor, Class.of(self))
	end
end

function TargetedSpell:timeToCast(): number
	return J.Actor.TICK
end

local function onSelect(_: any, target: number?)
	if target ~= nil then
		local Item = J.Item
		local Actor = J.Actor
		local QuickSlotButton = J.QuickSlotButton
		local curUser = Item.curUser

		--FIXME this safety check shouldn't be necessary
		--it would be better to eliminate the curItem static variable.
		local curSpell
		if Class.isA(Item.curItem, TargetedSpell) then
			curSpell = Item.curItem
		else
			return
		end

		local shot = Class.make(J.Ballistica, curUser.pos, target, curSpell.collisionProperties)
		local cell = shot.collisionPos

		curUser.sprite:zap(cell)

		--attempts to target the cell aimed at if something is there, otherwise targets the collision pos.
		if Actor.findChar(target) ~= nil then
			QuickSlotButton.target(Actor.findChar(target))
		else
			QuickSlotButton.target(Actor.findChar(cell))
		end

		curUser:busy()

		curSpell:fx(shot, function()
			curSpell:affectTarget(shot, curUser)
		end)
	end
end

TargetedSpell.targeter = nil :: any

-- the original's private static `targeter`, made on first use
function TargetedSpell.getTargeter(): any
	if TargetedSpell.targeter == nil then
		local t = Class.make(J.CellSelector.Listener)
		t.onSelect = onSelect
		t.prompt = function(_: any): string
			return J.Messages.get(TargetedSpell, "prompt")
		end
		TargetedSpell.targeter = t
	end
	return TargetedSpell.targeter
end

return TargetedSpell
