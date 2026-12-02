-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/services/updates/Updates.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- With no service (Roblox has no store to ask) every support check is false and no update is ever
-- found. `new Date()` is os.time() in milliseconds. The callbacks are tables with the abstract
-- callback classes' methods.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Updates = Class.new("com.shatteredpixel.shatteredpixeldungeon.services.updates.Updates")

Updates.service = nil :: any

function Updates.supportsUpdates(): boolean
	return Updates.service ~= nil
end

local lastCheck: number? = nil
local CHECK_DELAY = 1000 * 60 * 60 -- 1 hour

function Updates.supportsUpdatePrompts(): boolean
	return Updates.supportsUpdates() and Updates.service:supportsUpdatePrompts()
end

function Updates.supportsBetaChannel(): boolean
	return Updates.supportsUpdates() and Updates.service:supportsBetaChannel()
end

local updateData: any = nil

function Updates.checkForUpdate()
	if not Updates.supportsUpdatePrompts() then
		return
	end
	if lastCheck ~= nil and (os.time() * 1000 - lastCheck) < CHECK_DELAY then
		return
	end

	local SPDSettings = J.SPDSettings
	-- We do this so that automatically enabled beta checking (for users who DLed a beta) persists afterward
	if SPDSettings.betas() then
		SPDSettings.betas(true)
	end

	Updates.service:checkForUpdate(not SPDSettings.WiFi(), SPDSettings.betas(), {
		onUpdateAvailable = function(_cb: any, update: any)
			lastCheck = os.time() * 1000
			updateData = update
		end,
		onNoUpdateFound = function(_cb: any)
			lastCheck = os.time() * 1000
		end,
		onConnectionFailed = function(_cb: any)
			lastCheck = nil
		end,
	})
end

function Updates.launchUpdate(data: any)
	Updates.service:initializeUpdate(data)
end

function Updates.updateAvailable(): boolean
	return updateData ~= nil
end

function Updates.updateData(): any
	return updateData
end

function Updates.clearUpdate()
	updateData = nil
	lastCheck = nil
end

function Updates.supportsReviews(): boolean
	return Updates.supportsUpdates() and Updates.service:supportsReviews()
end

-- callback: a Callback, a plain function
function Updates.launchReview(callback: () -> ())
	if Updates.supportsUpdates() then
		Updates.service:initializeReview({
			onComplete = function(_cb: any)
				callback()
			end,
		})
	else
		callback()
	end
end

function Updates.openReviewURI()
	if Updates.supportsUpdates() then
		Updates.service:openReviewURI()
	end
end

return Updates
