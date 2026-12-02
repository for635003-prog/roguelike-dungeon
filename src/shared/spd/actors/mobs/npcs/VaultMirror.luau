-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/VaultMirror.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class with its nested MirrorSword. Java's sprite() is Mob's sprite_(); the anonymous
-- WndOptions is a WndOptions whose onSelect is set on it. Checked against the compiled original by
-- tests/spec/vault_mobs.spec.luau (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NPC = J.NPC
local VaultMirror = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultMirror", NPC)

local REWARD = "reward"

function VaultMirror:init()
	NPC.init(self)
	self.spriteClass = J.VaultMirrorSprite

	self._properties:add(J.Char.Property.IMMOVABLE)
	self._properties:add(J.Char.Property.OBJECT)

	self.reward = nil :: any
end

function VaultMirror:throwItems()
	local Dungeon = J.Dungeon
	local heap = Dungeon.level.heaps:get(self.pos)
	if heap ~= nil then
		Dungeon.level:drop(heap:pickUp(), self.pos + Dungeon.level:width()).sprite:drop(self.pos)
	end
end

function VaultMirror:createReward(cls: any)
	local Random, HeroClass = J.Random, J.HeroClass
	--we create a new generator here as some heroes call RNG here and some don't
	Random.pushGenerator(Random.Long())
	if cls == HeroClass.WARRIOR then
		self.reward = Class.make(J.BrokenSeal):upgrade():identify(false)
		self.reward:setGlyph(J.Armor.Glyph.random())
	elseif cls == HeroClass.MAGE then
		self.reward = Class.make(J.MagesStaff):upgrade(3):identify(false)
		self.reward:enchant()
	elseif cls == HeroClass.ROGUE then
		self.reward = Class.make(J.CloakOfShadows):upgrade(8):identify(false)
		self.reward:directCharge(8)
	elseif cls == HeroClass.HUNTRESS then
		self.reward = Class.make(J.SpiritBow):identify(false)
		self.reward:enchant()
	elseif cls == HeroClass.DUELIST then
		self.reward = Class.make(VaultMirror.MirrorSword):upgrade(3):identify(false)
		self.reward:enchant()
	elseif cls == HeroClass.CLERIC then
		self.reward = Class.make(J.HolyTome):upgrade(8):identify(false)
		self.reward:directCharge(8)
	end
	Random.popGenerator()
end

function VaultMirror:interact(c: any): boolean
	local Messages = J.Messages
	if Class.isA(c, J.Hero) then
		J.ShatteredPixelDungeon.runOnRenderThread(function()
			local GameScene = J.GameScene
			if self.reward ~= nil then
				local HeroClass = J.HeroClass
				local sceneText = Messages.get(VaultMirror, "approach") .. "\n\n"
				local hc = c.heroClass
				if hc == HeroClass.WARRIOR then
					sceneText ..= Messages.get(VaultMirror, "scene_warrior")
				elseif hc == HeroClass.MAGE then
					sceneText ..= Messages.get(VaultMirror, "scene_mage")
				elseif hc == HeroClass.ROGUE then
					sceneText ..= Messages.get(VaultMirror, "scene_rogue")
				elseif hc == HeroClass.HUNTRESS then
					sceneText ..= Messages.get(VaultMirror, "scene_huntress")
				elseif hc == HeroClass.DUELIST then
					sceneText ..= Messages.get(VaultMirror, "scene_duelist")
				elseif hc == HeroClass.CLERIC then
					sceneText ..= Messages.get(VaultMirror, "scene_cleric")
				end
				sceneText ..= "\n\n" .. Messages.get(VaultMirror, "scene_final")

				local WndOptions = J.WndOptions
				local wnd = Class.make(
					WndOptions,
					self:sprite_(),
					Messages.titleCase(self:name()),
					sceneText,
					Messages.get(VaultMirror, "take")
				)
				wnd.onSelect = function(w: any, index: number)
					WndOptions.onSelect(w, index)
					if index == 0 then
						local Dungeon = J.Dungeon
						GameScene.show(
							Class.make(
								J.WndTitledMessage,
								self:sprite_(),
								Messages.titleCase(self:name()),
								Messages.get(VaultMirror, "scene_take")
							)
						)
						if self.reward:doPickUp(c) then
							J.GLog.i(
								Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", self.reward:name()))
							)
						else
							Dungeon.level:drop(self.reward, c.pos).sprite:drop()
						end
						J.Imp.Quest.mirrorUsed = true
						self.reward = nil
					end
				end
				GameScene.show(wnd)
			else
				GameScene.show(
					Class.make(
						J.WndTitledMessage,
						self:sprite_(),
						Messages.titleCase(self:name()),
						Messages.get(VaultMirror, "scene_nothing")
					)
				)
			end
		end)
	end
	return false
end

function VaultMirror:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function VaultMirror:damage(_dmg: number, _src: any)
	--do nothing
end

function VaultMirror:add(_buff: any): boolean
	return false
end

function VaultMirror:reset(): boolean
	return true
end

function VaultMirror:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	if self.reward ~= nil then
		bundle:put(REWARD, self.reward)
	end
end

function VaultMirror:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	if bundle:contains(REWARD) then
		self.reward = bundle:get(REWARD)
	end
end

-- ---------- VaultMirror.MirrorSword (public static) ----------

local Greatsword = J.Greatsword
local MirrorSword =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultMirror$MirrorSword", Greatsword)
VaultMirror.MirrorSword = MirrorSword

function MirrorSword:init()
	Greatsword.init(self)
	--cannot be taken out of the vault
	self.unique = true
end

return VaultMirror
