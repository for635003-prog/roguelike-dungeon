-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Group.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `members` is an ArrayList that may hold nil holes (erase leaves one, add fills the first);
-- `length` is kept by hand, as in Java, and update/draw re-read it every step, so members added
-- during a pass are handled in the same pass. The hot loops read the list's backing array.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Gizmo = J.Gizmo
local Group = Class.new("com.watabou.noosa.Group", Gizmo)

function Group:init()
	Gizmo.init(self)
	self.members = Class.make(J.ArrayList)
	self.length = 0
end

function Group:destroy()
	Gizmo.destroy(self)
	local members = self.members
	if members ~= nil then
		local a = members._a
		for i = 1, self.length do
			local g = a[i]
			if g ~= nil then
				g:destroy()
			end
		end
		members:clear()
	end
	self.members = nil
	self.length = 0
end

function Group:update()
	local i = 0
	while i < self.length do
		local g = self.members._a[i + 1]
		if g ~= nil and g.exists and g.active then
			g:update()
		end
		i += 1
	end
end

function Group:draw()
	local i = 0
	while i < self.length do
		local g = self.members._a[i + 1]
		if g ~= nil and g.exists and g:isVisible() then
			g:draw()
		end
		i += 1
	end
end

-- A killed group keeps all its members, but they get killed too
-- (a destroyed group has no members and length 0: Java's loop never reads the list then, and
-- RightClickMenu closes with destroy() followed by killAndErase())
function Group:kill()
	if self.length > 0 then
		local a = self.members._a
		for i = 1, self.length do
			local g = a[i]
			if g ~= nil and g.exists then
				g:kill()
			end
		end
	end
	Gizmo.kill(self)
end

function Group:indexOf(g: any): number
	return self.members:indexOf(g)
end

function Group:add(g: any): any
	if g.parent == self then
		return g
	end
	if g.parent ~= nil then
		g.parent:remove(g)
	end
	-- Trying to find an empty space for a new member
	local a = self.members._a
	for i = 1, self.length do
		if a[i] == nil then
			a[i] = g
			g.parent = self
			return g
		end
	end
	self.members:add(g)
	g.parent = self
	self.length += 1
	return g
end

function Group:addToFront(g: any): any
	if g.parent == self then
		return g
	end
	if g.parent ~= nil then
		g.parent:remove(g)
	end
	-- Trying to find an empty space for a new member
	-- starts from the front and never goes over a none-null element
	local a = self.members._a
	for i = self.length, 1, -1 do
		if a[i] == nil then
			if i == 1 or a[i - 1] ~= nil then
				a[i] = g
				g.parent = self
				return g
			end
		else
			break
		end
	end
	self.members:add(g)
	g.parent = self
	self.length += 1
	return g
end

function Group:addToBack(g: any): any
	if g.parent == self then
		self:sendToBack(g)
		return g
	end
	if g.parent ~= nil then
		g.parent:remove(g)
	end
	if not self.members:isEmpty() and self.members._a[1] == nil then
		self.members._a[1] = g
		g.parent = self
		return g
	end
	self.members:add(0, g)
	g.parent = self
	self.length += 1
	return g
end

-- recycle(c): the first dead member of exactly class c, or a new one
function Group:recycle(c: any): any
	local g = self:getFirstAvailable(c)
	if g ~= nil then
		return g
	elseif c == nil then
		return nil
	end
	g = Class.make(c)
	if g ~= nil then
		return self:add(g)
	end
	return nil
end

-- Fast removal - replacing with null
function Group:erase(g: any): any
	local index = self.members:indexOf(g)
	if index ~= -1 then
		self.members._a[index + 1] = nil
		g.parent = nil
		return g
	end
	return nil
end

-- Real removal
function Group:remove(g: any): any
	if self.members:remove(g) then
		self.length -= 1
		g.parent = nil
		return g
	end
	return nil
end

function Group:replace(oldOne: any, newOne: any): any
	local index = self.members:indexOf(oldOne)
	if index ~= -1 then
		self.members._a[index + 1] = newOne
		newOne.parent = self
		oldOne.parent = nil
		return newOne
	end
	return nil
end

function Group:getFirstAvailable(c: any): any
	local a = self.members._a
	for i = 1, self.length do
		local g = a[i]
		if g ~= nil and not g.exists and (c == nil or Class.of(g) == c) then
			return g
		end
	end
	return nil
end

function Group:countLiving(): number
	local count = 0
	local a = self.members._a
	for i = 1, self.length do
		local g = a[i]
		if g ~= nil and g.exists and g.alive then
			count += 1
		end
	end
	return count
end

function Group:countDead(): number
	local count = 0
	local a = self.members._a
	for i = 1, self.length do
		local g = a[i]
		if g ~= nil and not g.alive then
			count += 1
		end
	end
	return count
end

function Group:random(): any
	if self.length > 0 then
		return self.members._a[J.Random.Int(self.length) + 1]
	end
	return nil
end

function Group:clear()
	if self.length == 0 then
		return
	end
	local a = self.members._a
	for i = 1, self.length do
		local g = a[i]
		if g ~= nil then
			g.parent = nil
		end
	end
	self.members:clear()
	self.length = 0
end

function Group:bringToFront(g: any): any
	if self.members:contains(g) then
		self.members:remove(g)
		self.members:add(g)
		return g
	end
	return nil
end

function Group:sendToBack(g: any): any
	if self.members:contains(g) then
		self.members:remove(g)
		self.members:add(0, g)
		return g
	end
	return nil
end

-- sort(comparator): only sorts when the members are out of order, stably (Collections.sort)
function Group:sort(c: (any, any) -> number)
	local a = self.members._a
	for i = 1, self.length - 1 do
		if c(a[i], a[i + 1]) > 0 then
			self.members:sort(c)
			return
		end
	end
end

return Group
