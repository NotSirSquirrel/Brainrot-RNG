--!strict
--[[
	Map integration checks (Studio only): the map is built, obby rewards only
	go to real runs, lava sends you back, secrets reward and count once. Runs
	on a fresh profile, then puts back the real profile and your position.
]]

return function(t: any, deps: any)
	local MapService = deps.MapService
	local MapLayout = deps.MapLayout
	local RollService = deps.RollService
	local RateLimit = deps.RateLimit
	local player: Player = deps.Player
	local hooks = RollService._test
	local mapHooks = MapService._test

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local originalCFrame = root and root.CFrame
	local originalProfile = hooks.swapProfile(player, nil)
	hooks.mute(player, true)
	mapHooks.mute(player, true)
	mapHooks.reset(player)

	local function buffs(): { [string]: any }
		local profile = RollService.getProfile(player)
		return if profile then profile.Buffs else {}
	end

	local ok, err = pcall(function()
		t.describe("built map", function()
			t.it("builds the hub, both obbies and all three secrets", function()
				local map = MapService.getFolder()
				t.check(map ~= nil and map.Parent == workspace, "no Map folder in Workspace")
				for _, name in { "Hub", "EasyObby", "HardObby", "HiddenCave", "SkyPerch", "WishingWell", "UnderRoom", "SecretOrbs" } do
					t.check(map:FindFirstChild(name) ~= nil, "map is missing " .. name)
				end
				local orbs = map:FindFirstChild("SecretOrbs")
				t.eq(orbs and #orbs:GetChildren() or 0, #MapLayout.Secrets, "secret orbs")
			end)

			t.it("anchors every map part and only the fake wall, lava, water, orbs and decorations let you through", function()
				local passable = { WallEastFake = true, Lava = true, Water = true, WellSensor = true, Crystal = true, Mushroom = true, CaveGlow = true, RoomGlow = true }
				for _, instance in MapService.getFolder():GetDescendants() do
					if instance:IsA("BasePart") then
						t.check(instance.Anchored, instance:GetFullName() .. " is not anchored")
						local isOrb = instance.Parent and instance.Parent.Name == "SecretOrbs"
						local isDecor = instance:GetAttribute("Decor") == true
						if not instance.CanCollide and not passable[instance.Name] and not isOrb and not isDecor then
							t.check(false, instance:GetFullName() .. " has no collision")
						end
					end
				end
			end)

			t.it("keeps the spawn standing on solid ground", function()
				local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
				t.check(spawn ~= nil, "no SpawnLocation")
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { spawn, player.Character :: any }
				local result = workspace:Raycast(spawn.Position, Vector3.new(0, -20, 0), params)
				t.check(result ~= nil, "nothing under the spawn")
			end)
		end)

		t.describe("obby rewards", function()
			t.it("gives nothing without starting the obby", function()
				hooks.swapProfile(player, nil)
				local given, reason = mapHooks.finishObby(player, "Easy")
				t.eq(given, false)
				t.eq(reason, "not started")
				t.eq(buffs().ObbyEasy, nil)
			end)

			t.it("gives nothing for a finish faster than a real run", function()
				hooks.swapProfile(player, nil)
				mapHooks.startObby(player, "Hard")
				local given, reason = mapHooks.finishObby(player, "Hard")
				t.eq(given, false)
				t.eq(reason, "too fast")
			end)

			t.it("gives nothing if you skipped the jumps", function()
				hooks.swapProfile(player, nil)
				mapHooks.startObby(player, "Easy")
				-- Landing on platform 1 counts; jumping to platform 6 next does not.
				mapHooks.reachPlatform(player, "Easy", 1)
				mapHooks.reachPlatform(player, "Easy", 6)
				t.eq(mapHooks.platformsReached(player, "Easy"), 1)
				mapHooks.reachPlatform(player, "Easy", 3)
				t.eq(mapHooks.platformsReached(player, "Easy"), 3, "skipping one platform is fine")
				-- A long run that only reached platform 3 doesn't pay.
				mapHooks.backdateStart(player, "Easy", 60, 3)
				local given, reason = mapHooks.finishObby(player, "Easy")
				t.eq(given, false)
				t.eq(reason, "skipped")
				t.eq(buffs().ObbyEasy, nil)
			end)

			for _, obby in MapLayout.Obbies do
				t.it(obby.Name .. " gives +" .. obby.Luck .. " luck for a real run, once", function()
					hooks.swapProfile(player, nil)
					local before = RollService.getDisplayLuck(player)
					mapHooks.backdateStart(player, obby.Key, obby.MinTime + 1)
					t.eq((mapHooks.finishObby(player, obby.Key)), true)
					local buff = buffs()["Obby" .. obby.Key]
					t.check(buff ~= nil, "no buff")
					t.eq(buff.Kind, "Additive")
					t.near(buff.Value, obby.Luck, 1e-9)
					t.check(RollService.getDisplayLuck(player) > before, "luck did not go up")
					-- The run is used up: touching the button again gives nothing new.
					t.eq((mapHooks.finishObby(player, obby.Key)), false)
				end)
			end

			t.it("sends you back to the start when you touch lava", function()
				local currentRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not currentRoot then
					t.note("no character to move; skipped")
					return
				end
				mapHooks.hitLava(player, "Hard")
				task.wait(0.1)
				local start = MapLayout.ObbyByKey.Hard.Start.Position
				local flat = Vector3.new(currentRoot.Position.X - start.X, 0, currentRoot.Position.Z - start.Z)
				t.check(flat.Magnitude < 8, "lava didn't send you to the hard obby start")
			end)
		end)

		t.describe("secrets", function()
			t.it("rewards each secret and counts it only once", function()
				hooks.swapProfile(player, nil)
				mapHooks.reset(player)
				for _, secret in MapLayout.Secrets do
					t.eq(mapHooks.findSecret(player, secret.Key), true, secret.Key .. " first find")
					t.check(buffs()["Secret" .. secret.Key] ~= nil, secret.Key .. " gave no luck")
				end
				t.eq(mapHooks.findSecret(player, "Cave"), false, "second find counted as new")
				local count = 0
				for _ in MapService.foundSecrets(player) do
					count += 1
				end
				t.eq(count, #MapLayout.Secrets)
			end)

			t.it("ignores unknown secrets and obbies", function()
				t.eq(mapHooks.findSecret(player, "NotASecret"), false)
				t.eq((mapHooks.finishObby(player, "NotAnObby")), false)
			end)
		end)
	end)

	hooks.swapProfile(player, originalProfile)
	hooks.mute(player, false)
	mapHooks.mute(player, false)
	mapHooks.reset(player)
	RateLimit.reset(player)
	local currentCharacter = player.Character
	if originalCFrame and currentCharacter then
		currentCharacter:PivotTo(originalCFrame)
	end
	hooks.resync(player)
	if not ok then
		error(err, 0)
	end
end
