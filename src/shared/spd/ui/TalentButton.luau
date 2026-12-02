-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/TalentButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous TalentButtonCallbacks of the talent window are WndInfoTalent.TalentButtonCallback
-- objects with their methods put on them (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Button = J.Button
local TalentButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.TalentButton", Button)

TalentButton.WIDTH = 20
TalentButton.HEIGHT = 26

TalentButton.Mode = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.ui.TalentButton$Mode", {
	"INFO",
	"UPGRADE",
	"METAMORPH_CHOOSE",
	"METAMORPH_REPLACE",
})

function TalentButton:init(tier: number, talent: any, points: number, mode: any)
	Button.init(self)
	self.hotArea.blockLevel = J.PointerArea.NEVER_BLOCK

	self.tier = tier
	self.talent = talent
	self.pointsInTalent = points
	self.mode = mode

	self.bg:frame(20 * (talent:maxPoints() - 1), 0, TalentButton.WIDTH, TalentButton.HEIGHT)

	self.icon = Class.make(J.TalentIcon, talent)
	self:add(self.icon)
end

function TalentButton:createChildren()
	Button.createChildren(self)

	self.fill = Class.make(J.ColorBlock, 0, 4, 0xFFFFFF44)
	self:add(self.fill)

	self.bg = Class.make(J.Image, J.Assets.Interfaces.TALENT_BUTTON)
	self:add(self.bg)
end

function TalentButton:layout()
	self._width = TalentButton.WIDTH
	self._height = TalentButton.HEIGHT

	Button.layout(self)

	local fill, bg, icon = self.fill, self.bg, self.icon
	local x, y = self.x, self.y
	fill.x = x + 2
	fill.y = y + TalentButton.WIDTH - 1
	fill:size(Jm.f32(self.pointsInTalent / self.talent:maxPoints()) * (TalentButton.WIDTH - 4), 5)

	bg.x = x
	bg.y = y

	icon.x = x + 2
	icon.y = y + 2
	J.PixelScene.align(icon)
end

-- an anonymous WndInfoTalent.TalentButtonCallback with these methods
local function callback(methods: { [string]: any }): any
	local cb = Class.make(J.WndInfoTalent.TalentButtonCallback)
	for k, v in methods do
		cb[k] = v
	end
	return cb
end

local function replaceTalent(talent: any)
	local Dungeon = J.Dungeon
	local ScrollOfMetamorphosis = J.ScrollOfMetamorphosis
	local replacing = ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE.replacing

	local hero = Dungeon.hero
	for _, tier in hero.talents do
		if tier:containsKey(replacing) then
			local newTier = Class.make(J.LinkedHashMap)
			for _, t in tier:keySet() do
				if t == replacing then
					newTier:put(talent, tier:get(replacing))

					local metamorphed = hero.metamorphedTalents
					if not metamorphed:containsValue(replacing) then
						metamorphed:put(replacing, talent)

					-- if what we're replacing is already a value, we need to simplify the data structure
					else
						-- a->b->a, we can just remove the entry entirely
						if metamorphed:get(talent) == replacing then
							metamorphed:remove(talent)

						-- a->b->c, we need to simplify to a->c
						else
							for _, t2 in metamorphed:keySet() do
								if metamorphed:get(t2) == replacing then
									metamorphed:put(t2, talent)
								end
							end
						end
					end
				else
					newTier:put(t, tier:get(t))
				end
			end
			hero.talents:set(ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE.tier - 1, newTier)
			break
		end
	end

	ScrollOfMetamorphosis.onMetamorph(replacing, talent)

	if ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE ~= nil then
		ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE:hide()
	end
end

function TalentButton:onClick()
	Button.onClick(self)

	local Dungeon, Messages, Mode = J.Dungeon, J.Messages, TalentButton.Mode
	local WndInfoTalent = J.WndInfoTalent
	local hero = Dungeon.hero
	local talent, mode, tier = self.talent, self.mode, self.tier
	local button = self

	local toAdd
	if
		mode == Mode.UPGRADE
		and hero ~= nil
		and hero:isAlive()
		and hero:talentPointsAvailable(tier) > 0
		and hero:pointsInTalent(talent) < talent:maxPoints()
	then
		toAdd = Class.make(
			WndInfoTalent,
			talent,
			self.pointsInTalent,
			callback({
				prompt = function(_cb: any): string
					return Messages.titleCase(Messages.get(WndInfoTalent, "upgrade"))
				end,
				call = function(_cb: any)
					button:upgradeTalent()
					J.Statistics.qualifiedForRandomVictoryBadge = false
				end,
			})
		)
	elseif mode == Mode.METAMORPH_CHOOSE and hero ~= nil and hero:isAlive() then
		toAdd = Class.make(
			WndInfoTalent,
			talent,
			self.pointsInTalent,
			callback({
				prompt = function(_cb: any): string
					return Messages.titleCase(Messages.get(J.ScrollOfMetamorphosis, "metamorphose_talent"))
				end,
				metamorphDesc = function(_cb: any): boolean
					return true
				end,
				call = function(_cb: any)
					local ScrollOfMetamorphosis = J.ScrollOfMetamorphosis
					if ScrollOfMetamorphosis.WndMetamorphChoose.INSTANCE ~= nil then
						ScrollOfMetamorphosis.WndMetamorphChoose.INSTANCE:hide()
					end
					J.GameScene.show(Class.make(ScrollOfMetamorphosis.WndMetamorphReplace, talent, tier))
				end,
			})
		)
	elseif mode == Mode.METAMORPH_REPLACE and hero ~= nil and hero:isAlive() then
		toAdd = Class.make(
			WndInfoTalent,
			talent,
			self.pointsInTalent,
			callback({
				prompt = function(_cb: any): string
					return Messages.titleCase(Messages.get(J.ScrollOfMetamorphosis, "metamorphose_talent"))
				end,
				metamorphDesc = function(_cb: any): boolean
					return true
				end,
				call = function(_cb: any)
					replaceTalent(talent)
				end,
			})
		)
	else
		toAdd = Class.make(WndInfoTalent, talent, self.pointsInTalent, nil)
	end

	local ShatteredPixelDungeon = J.ShatteredPixelDungeon
	if Class.isA(ShatteredPixelDungeon.scene(), J.GameScene) then
		J.GameScene.show(toAdd)
	else
		ShatteredPixelDungeon.scene():addToFront(toAdd)
	end
end

function TalentButton:onPointerDown()
	self.icon:brightness(1.5)
	self.bg:brightness(1.5)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function TalentButton:onPointerUp()
	self.icon:resetColor()
	self.bg:resetColor()
end

function TalentButton:hoverText(): string?
	return J.Messages.titleCase(self.talent:title())
end

function TalentButton:enable(value: boolean)
	self.active = value
	self.icon:alpha(if value then 1.0 else 0.3)
	self.bg:alpha(if value then 1.0 else 0.3)
end

function TalentButton:upgradeTalent()
	local hero = J.Dungeon.hero
	local parent = self.parent
	if hero:talentPointsAvailable(self.tier) > 0 and parent ~= nil then
		hero:upgradeTalent(self.talent)
		local fill = self.fill
		local oldWidth = fill:width()
		self.pointsInTalent += 1
		self:layout()
		J.Sample.INSTANCE:play(J.Assets.Sounds.LEVELUP, 0.7, 1.2)
		local Emitter, Speck = J.Emitter, J.Speck
		local emitter = parent:recycle(Emitter)
		emitter:revive()
		emitter:pos(fill.x + (fill:width() + oldWidth) / 2, fill.y + fill:height() / 2)
		emitter:burst(Speck.factory(Speck.STAR), 12)
	end
end

return TalentButton
