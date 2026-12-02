-- A fixture for J's static initializers (tests/spec/foundations.spec.luau): the subclass of
-- ClinitBase, asked for before its superclass. Not part of the game.

local J = require(script.Parent.Parent.J)

local Base = J.ClinitBase
local Sub = J.Class.new("dev.ClinitSub", Base)

return Sub
