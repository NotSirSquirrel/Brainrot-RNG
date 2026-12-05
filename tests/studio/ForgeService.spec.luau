--!strict
--[[
	Forge integration checks (Studio only): the hut and smith are built, you
	can't forge what you can't afford, forging spends the right Brainrots and
	gives luck, wearing and taking off works, and bad requests are ignored.
	Runs on a fresh profile, then puts back your real profile and gauntlets.
]]

return function(t: any, deps: any)
	local ForgeService = deps.ForgeService
	local Forge = deps.Forge
	local RollService = deps.RollService
	local RateLimit = deps.RateLimit
	local BrainrotData = deps.BrainrotData
	local player: Player = deps.Player
	local hooks = RollService._test
	local forgeHooks = ForgeService._test
	local materialHooks = deps.MaterialService._test
	local originalBag = materialHooks.swapBag(player, {})

	local originalProfile = hooks.swapProfile(player, nil)
	hooks.mute(player, true)
	forgeHooks.mute(player, true)
	local originalForge = forgeHooks.reset(player)

	local function commons(): { any }
		local list = {}
		for _, item in BrainrotData.List do
			if item.Tier == "Common" then
				table.insert(list, item)
			end
		end
		return list
	end

	local function gear(): number?
		local profile = RollService.getProfile(player)
		return profile and profile.Gear[Forge.GEAR_SLOT]
	end

	local ok, err = pcall(function()
		t.describe("forge building", function()
			t.it("builds the hut, the smith and his prompt", function()
				local folder = ForgeService.getFolder()
				t.check(folder ~= nil and folder:IsDescendantOf(workspace), "no Forge in Workspace")
				local smith = folder and folder:FindFirstChild("Smith")
				t.check(smith ~= nil, "no smith")
				t.check(smith and smith:FindFirstChild("ForgePrompt", true) ~= nil, "the smith has no prompt")
				t.check(smith and smith:FindFirstChild("HammerArm") ~= nil, "the smith has no hammer")
				for _, name in { "Floor", "Anvil", "Hearth", "Chimney", "SignBoard" } do
					local found = folder and (folder:FindFirstChild(name) or folder:FindFirstChild(name .. "Top"))
					t.check(found ~= nil, "the forge is missing " .. name)
				end
			end)
		end)

		t.describe("forging", function()
			t.it("refuses when you can't afford it", function()
				hooks.swapProfile(player, nil)
				forgeHooks.reset(player)
				local done = forgeHooks.forge(player, "Iron")
				t.eq(done, false)
				t.eq(ForgeService.getState(player).Owned.Iron, nil)
				t.eq(gear(), nil)
			end)

			t.it("melts down the commonest Brainrots and puts the gauntlet on", function()
				hooks.swapProfile(player, nil)
				forgeHooks.reset(player)
				local list = commons()
				local profile = RollService.getProfile(player)
				profile.Inventory[list[1].Id] = 10
				profile.Inventory[list[#list].Id] = 10
				local done, message = forgeHooks.forge(player, "Iron")
				t.check(done, "forge failed: " .. tostring(message))
				t.eq(profile.Inventory[list[1].Id], nil, "commonest spent first")
				t.eq(profile.Inventory[list[#list].Id], 5)
				t.eq(ForgeService.getState(player).Equipped, "Iron")
				t.eq(gear(), Forge.ByKey.Iron.Luck)
				local again = forgeHooks.forge(player, "Iron")
				t.eq(again, false, "can't forge the same gauntlet twice")
			end)

			t.it("lets you take it off and put it back on", function()
				RateLimit.reset(player)
				forgeHooks.handleAction(player, "Unequip")
				t.eq(ForgeService.getState(player).Equipped, nil)
				t.eq(gear(), nil)
				forgeHooks.handleAction(player, "Equip", "Iron")
				t.eq(ForgeService.getState(player).Equipped, "Iron")
				t.eq(gear(), Forge.ByKey.Iron.Luck)
				forgeHooks.handleAction(player, "Equip", "Skibidi")
				t.eq(ForgeService.getState(player).Equipped, "Iron", "can't wear one you don't own")
			end)

			t.it("needs the recipe's materials as well as Brainrots", function()
				local gold = Forge.ByKey.Gold
				local profile = RollService.getProfile(player)
				local list = commons()
				profile.Inventory[list[1].Id] = 100
				for _, item in BrainrotData.List do
					if item.Tier == "Uncommon" then
						profile.Inventory[item.Id] = 50
						break
					end
				end
				materialHooks.swapBag(player, {})
				t.eq(forgeHooks.forge(player, "Gold"), false, "forged without materials")
				local bag = table.clone(gold.Materials)
				materialHooks.swapBag(player, bag)
				local done, message = forgeHooks.forge(player, "Gold")
				t.check(done, "forge failed: " .. tostring(message))
				t.eq(next(bag), nil, "materials spent")
				RateLimit.reset(player)
				forgeHooks.handleAction(player, "Equip", "Iron")
			end)

			t.it("ignores junk requests", function()
				RateLimit.reset(player)
				local junk: { { any } } = { { "Forge", 42 }, { "Forge", "NotAGauntlet" }, { "Equip", string.rep("x", 100) }, { 12, "Iron" }, {} }
				for _, args in junk do
					forgeHooks.handleAction(player, args[1], args[2])
				end
				t.eq(ForgeService.getState(player).Equipped, "Iron")
			end)
		end)
	end)

	materialHooks.swapBag(player, originalBag)
	forgeHooks.restore(player, originalForge)
	forgeHooks.mute(player, false)
	hooks.swapProfile(player, originalProfile)
	hooks.mute(player, false)
	hooks.resync(player)
	RateLimit.reset(player)
	if not ok then
		error(err, 0)
	end
end
