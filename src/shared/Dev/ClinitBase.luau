-- A fixture for J's static initializers (tests/spec/foundations.spec.luau): a superclass whose
-- __clinit lists its subclass, as StandardRoom's tables list the rooms. Not part of the game.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local Base = Class.new("dev.ClinitBase")

function Base.__clinit()
	Base.SUBCLASSES = { J.ClinitSub }
end

return Base
