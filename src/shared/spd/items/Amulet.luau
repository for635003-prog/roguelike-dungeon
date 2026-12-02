-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Amulet.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous Actor that shows the scene after pick-up is an Actor with act assigned
-- (docs/PORTING.md section 3). showAmuletScene switches to AmuletScene directly (#147); the
-- callback (the badges and the save) runs when the scene is made.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Amulet = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Amulet", Item)

local AC_END = "END"

function Amulet:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.AMULET or 0

	self.unique = true
end

function Amulet:actions(hero: any): any
	local actions = Item.actions(self, hero)
	if hero:buff(J.AscensionChallenge) ~= nil then
		actions:clear()
	else
		actions:add(AC_END)
	end
	return actions
end

function Amulet:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_END then
		self:showAmuletScene(false)
	end
end

function Amulet:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if Item.doPickUp(self, hero, pos) then
		local Statistics = J.Statistics
		if not Statistics.amuletObtained then
			Statistics.amuletObtained = true
			hero:spend(-hero:cooldown())

			--delay with an actor here so pickup behaviour can fully process.
			local Actor = J.Actor
			local a = Class.make(Actor)
			a._actPriority = Actor.VFX_PRIO
			a.act = function(this: any): boolean
				Actor.remove(this)
				self:showAmuletScene(true)
				return false
			end
			Actor.add(a)
		end

		return true
	else
		return false
	end
end

function Amulet:showAmuletScene(showText: boolean)
	local AmuletScene = J.AmuletScene
	AmuletScene.noText = not showText
	J.Game.switchScene(AmuletScene, {
		beforeCreate = function(_cb: any) end,
		afterCreate = function(_cb: any)
			local Badges = J.Badges
			Badges.validateVictory()
			Badges.validateChampion(J.Challenges.activeChallenges())
			local ok, err = pcall(function()
				J.Dungeon.saveAll()
				Badges.saveGlobal()
			end)
			if not ok then
				if J.Jm.catches(err, "IOException") then
					J.ShatteredPixelDungeon.reportException(err)
				else
					error(err, 0)
				end
			end
		end,
	})
end

function Amulet:isIdentified(): boolean
	return true
end

function Amulet:isUpgradable(): boolean
	return false
end

function Amulet:desc(): string
	local desc = Item.desc(self)

	local Dungeon = J.Dungeon
	if Dungeon.hero == nil or Dungeon.hero:buff(J.AscensionChallenge) == nil then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_origins")
	else
		desc ..= "\n\n" .. J.Messages.get(self, "desc_ascent")
	end

	return desc
end

return Amulet
