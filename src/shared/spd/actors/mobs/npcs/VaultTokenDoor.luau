-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/VaultTokenDoor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Java's sprite() (a new sprite of the class) is Mob's sprite_(); the anonymous
-- WndOptions is a WndOptions whose onSelect is set on it. Checked against the compiled original by
-- tests/spec/vault_mobs.spec.luau (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NPC = J.NPC
local VaultTokenDoor = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultTokenDoor", NPC)

function VaultTokenDoor:init()
	NPC.init(self)
	self.spriteClass = J.VaultTokenDoorSprite

	self._properties:add(J.Char.Property.IMMOVABLE)
	self._properties:add(J.Char.Property.OBJECT)
end

function VaultTokenDoor:throwItems()
	local Dungeon = J.Dungeon
	local heap = Dungeon.level.heaps:get(self.pos)
	if heap ~= nil then
		Dungeon.level:drop(heap:pickUp(), self.pos + Dungeon.level:width()).sprite:drop(self.pos)
	end
end

function VaultTokenDoor:interact(c: any): boolean
	local Messages = J.Messages
	if Class.isA(c, J.Hero) then
		local h = c

		local tokens = h.belongings:getItem(J.DwarfToken)

		local descText = self:description()
		if tokens == nil then
			descText ..= "\n\n" .. Messages.get(self, "no_tokens")
		elseif tokens:quantity() < 10 then
			descText ..= "\n\n" .. Messages.get(self, "too_few_tokens")
		else
			descText ..= "\n\n" .. Messages.get(self, "enough_tokens")
		end

		local finalDescText = descText

		J.ShatteredPixelDungeon.runOnRenderThread(function()
			local GameScene = J.GameScene
			if tokens ~= nil and tokens:quantity() >= 10 then
				local WndOptions = J.WndOptions
				local wnd = Class.make(
					WndOptions,
					self:sprite_(),
					Messages.titleCase(self:name()),
					finalDescText,
					Messages.get(VaultTokenDoor, "open"),
					Messages.get(VaultTokenDoor, "not_yet")
				)
				wnd.onSelect = function(w: any, index: number)
					WndOptions.onSelect(w, index)
					if index == 0 then
						local Sample = J.Sample
						c.sprite:operate(self.pos)
						Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
						Sample.INSTANCE:playDelayed(J.Assets.Sounds.UNLOCK, J.Jm.f32(0.25))
						J.GLog.p(Messages.get(VaultTokenDoor, "unlocked"))
						self:destroy()
						J.Level.set(self.pos, J.Terrain.DOOR)
						GameScene.updateMap(self.pos)
						J.ScrollOfMagicMapping.discover(self.pos)
						self.sprite:killAndErase()
						tokens:detachAll(h.belongings.backpack)
					end
				end
				GameScene.show(wnd)
			else
				GameScene.show(
					Class.make(J.WndTitledMessage, self:sprite_(), Messages.titleCase(self:name()), finalDescText)
				)
			end
		end)
	end

	return false
end

function VaultTokenDoor:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function VaultTokenDoor:damage(_dmg: number, _src: any)
	--do nothing
end

function VaultTokenDoor:add(_buff: any): boolean
	return false
end

function VaultTokenDoor:reset(): boolean
	return true
end

return VaultTokenDoor
