--!strict
-- Developer switches. All of these only ever take effect in Roblox Studio.

return {
	-- Run the server + client checks automatically when you press Play.
	RunChecksOnPlay = true,
	-- Show the preview panel (cutscenes, auras, re-run checks) in play tests.
	ShowDevPanel = true,
	-- Pretend to own game passes while testing in Studio, e.g. { VIP = true, QuickRoll = true }.
	-- Keys: VIP, VIPPlus, QuickRoll, SpeedRoll, StoragePlus, DoubleCash.
	SimulateGamepasses = {} :: { [string]: boolean },
}
