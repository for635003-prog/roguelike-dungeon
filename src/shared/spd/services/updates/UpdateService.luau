-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- services/src/main/java/com/shatteredpixel/shatteredpixeldungeon/services/updates/UpdateService.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Abstract: a platform with a store extends it and sets Updates.service. The callbacks are tables
-- with the abstract callback classes' methods.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

-- TODO with review functionality, this service is about more than just updates
-- perhaps rename to PlatformService, StoreService, DistributionService, etc?
local UpdateService = Class.new("com.shatteredpixel.shatteredpixeldungeon.services.updates.UpdateService")

UpdateService.UpdateResultCallback =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.services.updates.UpdateService$UpdateResultCallback")
UpdateService.ReviewResultCallback =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.services.updates.UpdateService$ReviewResultCallback")

local function abstract(name: string)
	return function()
		error("UpdateService." .. name .. " is abstract", 2)
	end
end

-- whether the service supports offering update notifications via an ingame prompt
UpdateService.supportsUpdatePrompts = abstract("supportsUpdatePrompts")
-- whether the service supports an opt-in channel for betas
UpdateService.supportsBetaChannel = abstract("supportsBetaChannel")
UpdateService.checkForUpdate = abstract("checkForUpdate")
UpdateService.initializeUpdate = abstract("initializeUpdate")
-- whether the service supports prompts to review the game via and ingame prompt
UpdateService.supportsReviews = abstract("supportsReviews")
UpdateService.initializeReview = abstract("initializeReview")
UpdateService.openReviewURI = abstract("openReviewURI")

return UpdateService
