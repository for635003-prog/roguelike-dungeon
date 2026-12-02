-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/RatKing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local NPC = J.NPC
local RatKing = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.RatKing", NPC)

function RatKing:init()
	NPC.init(self)
	self.spriteClass = J.RatKingSprite
	self.state = self.SLEEPING
end

function RatKing:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function RatKing:speed(): number
	return f32(2)
end

function RatKing:chooseEnemy(): any
	return nil
end

function RatKing:damage(_dmg: number, _src: any)
	--do nothing
end

function RatKing:add(_buff: any): boolean
	return false
end

function RatKing:reset(): boolean
	return true
end

--***This functionality is for when rat king may be summoned by a distortion trap

function RatKing:onAdd()
	NPC.onAdd(self)
	if self.firstAdded and J.Dungeon.depth ~= 5 then
		self:yell(J.Messages.get(self, "confused"))
	end
end

function RatKing:landmark(): any
	return if J.Dungeon.depth == 5 then J.Notes.Landmark.RAT_KING else nil
end

function RatKing:act(): boolean
	local Dungeon = J.Dungeon
	if Dungeon.depth < 5 then
		if self.pos == Dungeon.level:exit() then
			self:destroy()
			self.sprite:killAndErase()
		else
			self.target = Dungeon.level:exit()
		end
	elseif Dungeon.depth > 5 then
		if self.pos == Dungeon.level:entrance() then
			self:destroy()
			self.sprite:killAndErase()
		else
			self.target = Dungeon.level:entrance()
		end
	end
	return NPC.act(self)
end

--***

function RatKing:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local hero = Dungeon.hero
	self.sprite:turnTo(self.pos, c.pos)

	if c ~= hero then
		return NPC.interact(self, c)
	end

	local Ratmogrify = J.Ratmogrify
	local crown = hero.belongings:getItem(J.KingsCrown)
	if self.state == self.SLEEPING then
		self:notice()
		self:yell(Messages.get(self, "not_sleeping"))
		self.state = self.WANDERING
	elseif crown ~= nil then
		if hero.belongings:armor() == nil then
			self:yell(Messages.get(RatKing, "crown_clothes"))
		else
			J.Badges.validateRatmogrify()
			J.Game.runOnRenderThread(function()
				local wnd = Class.make(
					J.WndOptions,
					self:sprite_(),
					Messages.titleCase(self:name()),
					Messages.get(RatKing, "crown_desc"),
					Messages.get(RatKing, "crown_yes"),
					Messages.get(RatKing, "crown_info"),
					Messages.get(RatKing, "crown_no")
				)
				wnd.onSelect = function(_w: any, index: number)
					if index == 0 then
						crown:upgradeArmor(hero, hero.belongings:armor(), Class.make(Ratmogrify))
						J.Statistics.qualifiedForRandomVictoryBadge = false
						self.sprite:resetAnims()
						self:yell(Messages.get(RatKing, "crown_thankyou"))
					elseif index == 1 then
						J.GameScene.show(Class.make(J.WndInfoArmorAbility, hero.heroClass, Class.make(Ratmogrify)))
					else
						self:yell(Messages.get(RatKing, "crown_fine"))
					end
				end
				J.GameScene.show(wnd)
			end)
		end
	elseif Class.isA(hero.armorAbility, Ratmogrify) then
		self:yell(Messages.get(RatKing, "crown_after"))
	else
		self:yell(Messages.get(self, "what_is_it"))
	end
	return true
end

function RatKing:description(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local Holiday = J.Holiday
	if Dungeon.hero ~= nil and Class.isA(Dungeon.hero.armorAbility, J.Ratmogrify) then
		return Messages.get(self, "desc_crown")
	elseif Holiday.getCurrentHoliday() == Holiday.APRIL_FOOLS then
		return Messages.get(self, "desc_birthday")
	elseif Holiday.getCurrentHoliday() == Holiday.WINTER_HOLIDAYS then
		return Messages.get(self, "desc_winter")
	else
		return NPC.description(self)
	end
end

return RatKing
