--!strict
-- The hub map's layout: every jump can be made, everything sits on the
-- island, nothing blocks the spawn, and the rewards match the design.

return function(t: any, deps: any)
	local MapLayout = deps.MapLayout

	local function insideIsland(position: Vector3, margin: number): boolean
		local half = MapLayout.ISLAND_HALF - margin
		return math.abs(position.X) <= half and math.abs(position.Z) <= half
	end

	local function boxesOverlap(a: any, b: any): boolean
		local d = a.Position - b.Position
		local s = (a.Size + b.Size) / 2
		return math.abs(d.X) < s.X and math.abs(d.Y) < s.Y and math.abs(d.Z) < s.Z
	end

	-- Every hop in a chain of boxes must be clearable by a default character.
	local function checkChain(name: string, chain: { any })
		for i = 2, #chain do
			local from, to = chain[i - 1], chain[i]
			local rise = MapLayout.top(to) - MapLayout.top(from)
			local gap = MapLayout.gap(from, to)
			t.check(rise <= MapLayout.JUMP_HEIGHT * 0.7, string.format("%s jump %d rises %.1f studs: too high", name, i - 1, rise))
			t.check(
				gap <= MapLayout.maxGap(rise),
				string.format("%s jump %d is %.1f studs wide; the most allowed for a %.1f rise is %.1f", name, i - 1, gap, rise, MapLayout.maxGap(rise))
			)
			t.check(gap > 0.5 or rise > 0, string.format("%s jump %d is not a jump (platforms touch)", name, i - 1))
		end
	end

	t.describe("jump maths", function()
		t.it("allows wide jumps on the flat and narrower ones going up", function()
			t.check(MapLayout.maxGap(0) > 6 and MapLayout.maxGap(0) < 9, "flat gap " .. MapLayout.maxGap(0))
			t.check(MapLayout.maxGap(3) < MapLayout.maxGap(0), "rising should shorten the jump")
			t.eq(MapLayout.maxGap(MapLayout.JUMP_HEIGHT + 1), 0, "can't jump higher than the jump height")
		end)

		t.it("measures gaps edge to edge", function()
			local a = { Position = Vector3.new(0, 0, 0), Size = Vector3.new(4, 1, 4) }
			local b = { Position = Vector3.new(10, 0, 0), Size = Vector3.new(4, 1, 4) }
			t.near(MapLayout.gap(a, b), 6, 1e-9)
			t.eq(MapLayout.gap(a, a), 0)
		end)
	end)

	t.describe("obbies", function()
		t.it("has an easy and a hard obby with the designed rewards", function()
			local easy, hard = MapLayout.ObbyByKey.Easy, MapLayout.ObbyByKey.Hard
			t.check(easy ~= nil and hard ~= nil, "missing an obby")
			t.near(easy.Luck, 0.3, 1e-9)
			t.near(hard.Luck, 0.5, 1e-9)
			t.eq(easy.Duration, 60)
			t.eq(hard.Duration, 60)
			t.check(hard.MinTime > easy.MinTime, "the hard obby should take longer")
		end)

		for _, obby in MapLayout.Obbies do
			t.it(obby.Name .. ": every jump can be made", function()
				local chain = { obby.Start }
				for _, platform in obby.Platforms do
					table.insert(chain, platform)
				end
				table.insert(chain, obby.Finish)
				t.check(#obby.Platforms >= 6, "too short to be an obby")
				checkChain(obby.Name, chain)
			end)

			t.it(obby.Name .. ": stays on the island and leaves room to walk", function()
				for _, platform in obby.Platforms do
					t.check(insideIsland(platform.Position, platform.Size.Magnitude), obby.Name .. " platform off the island")
				end
				t.check(insideIsland(obby.Finish.Position, 10), obby.Name .. " finish off the island")
				t.check(insideIsland(obby.Return, 4), obby.Name .. " return point off the island")
			end)

			t.it(obby.Name .. ": the claim button sits on the finish", function()
				local b, f = obby.Button, obby.Finish
				t.near(b.Position.Y - b.Size.Y / 2, MapLayout.top(f), 1e-6, "button height")
				t.check(math.abs(b.Position.X - f.Position.X) + b.Size.X / 2 <= f.Size.X / 2, "button hangs off the finish")
				t.check(MapLayout.top(f) > 3, "finish is low enough to skip the course")
			end)

			t.it(obby.Name .. ": a minimum time a real run beats", function()
				-- A perfect run still needs one jump's air time per hop, plus a
				-- dash across each platform's narrowest side.
				local fastest = 0.45
				for _, platform in obby.Platforms do
					fastest += 0.45 + math.min(platform.Size.X, platform.Size.Z) / MapLayout.WALK_SPEED
				end
				t.check(obby.MinTime <= fastest, string.format("MinTime %.1fs is faster than a perfect run (%.1fs)", obby.MinTime, fastest))
				t.check(obby.MinTime >= 3, "MinTime too small to stop teleport cheats")
			end)
		end

		t.it("puts lava under the hard obby but not the start pad", function()
			local hard = MapLayout.ObbyByKey.Hard
			local lava = hard.Lava
			t.check(lava ~= nil, "hard obby has no lava")
			t.check(MapLayout.top(lava) < MapLayout.top(hard.Start) - 0.5, "lava covers the start pad")
			t.check(not boxesOverlap(lava, hard.Start), "lava overlaps the start pad")
			for _, platform in hard.Platforms do
				local under = math.abs(platform.Position.X - lava.Position.X) <= lava.Size.X / 2
					and math.abs(platform.Position.Z - lava.Position.Z) <= lava.Size.Z / 2
				t.check(under, "a hard obby platform isn't over the lava")
			end
			t.check(MapLayout.ObbyByKey.Easy.Lava == nil, "the easy obby should be safe")
		end)
	end)

	t.describe("secrets", function()
		t.it("has three secrets with unique keys and a luck reward", function()
			t.eq(#MapLayout.Secrets, 3)
			local seen = {}
			for _, secret in MapLayout.Secrets do
				t.check(not seen[secret.Key], "duplicate secret " .. secret.Key)
				seen[secret.Key] = true
				t.check(secret.Luck > 0 and secret.Luck < 1, secret.Key .. " luck")
				t.check(secret.Duration >= 30, secret.Key .. " duration")
			end
		end)

		t.it("puts the cave orb inside the cave room", function()
			local cave = MapLayout.CAVE
			local orb = MapLayout.SecretByKey.Cave.Orb
			local offset = orb - cave.Center
			t.check(math.abs(offset.X) < cave.Inner.X / 2 and math.abs(offset.Z) < cave.Inner.Z / 2, "cave orb is outside the room")
			t.check(offset.Y > 0 and offset.Y < cave.Inner.Y, "cave orb is in the floor or roof")
			t.check(cave.Door.Y >= 6 and cave.Door.Z >= 5, "the fake wall is too small to walk through")
		end)

		t.it("lets you climb the Sky Perch", function()
			local perch = MapLayout.PERCH
			local ground = { Position = Vector3.new(0, -0.5, 0), Size = Vector3.new(1, 1, 1) }
			ground.Position = MapLayout.PERCH_STEPS[1].Position * Vector3.new(1, 0, 1) - Vector3.new(0, 0.5, 0)
			local chain = { ground }
			for _, step in MapLayout.PERCH_STEPS do
				table.insert(chain, step)
			end
			table.insert(chain, MapLayout.PERCH_ISLAND)
			checkChain("Sky Perch", chain)
			local pillar = {
				Position = perch.Center + Vector3.new(0, MapLayout.PERCH_TOP / 2, 0),
				Size = Vector3.new(perch.PillarWidth, MapLayout.PERCH_TOP, perch.PillarWidth),
			}
			for index, step in MapLayout.PERCH_STEPS do
				t.check(not boxesOverlap(step, pillar), "step " .. index .. " is inside the pillar")
			end
			local orb = MapLayout.SecretByKey.Perch.Orb
			t.check(orb.Y > MapLayout.top(MapLayout.PERCH_ISLAND), "perch orb is below the island")
		end)

		t.it("keeps the well room clear of the map and the exit away from the landing", function()
			local room = MapLayout.UNDER_ROOM
			local ceiling = room.Y + MapLayout.UNDER_ROOM_SIZE.Y + 2
			t.check(ceiling < -20, "the well room pokes into the ground")
			t.check(room.Y > -400, "the well room is too close to the void kill height")
			local exit = MapLayout.UNDER_EXIT
			local landing = MapLayout.UNDER_ROOM_LANDING
			local flat = Vector3.new(landing.X - exit.Position.X, 0, landing.Z - exit.Position.Z)
			t.check(flat.Magnitude > exit.Size.X, "you'd land right on the exit pad")
			local orb = MapLayout.SecretByKey.Well.Orb
			t.check(math.abs(orb.X - room.X) < MapLayout.UNDER_ROOM_SIZE.X / 2 and math.abs(orb.Z - room.Z) < MapLayout.UNDER_ROOM_SIZE.Z / 2, "well orb is outside the room")
		end)
	end)

	t.describe("hub", function()
		local function clearOfSpawn(name: string, position: Vector3, radius: number)
			local flat = Vector3.new(position.X - MapLayout.SPAWN.X, 0, position.Z - MapLayout.SPAWN.Z)
			t.check(flat.Magnitude > radius + 9, name .. " is too close to the spawn")
		end

		t.it("keeps the spawn clear", function()
			clearOfSpawn("crystal", MapLayout.CRYSTAL, 4)
			for _, tree in MapLayout.TREES do
				clearOfSpawn("a tree", tree, 4)
			end
			for _, obby in MapLayout.Obbies do
				clearOfSpawn(obby.Name, obby.Start.Position, 5)
			end
			clearOfSpawn("well", MapLayout.WELL, MapLayout.WELL_RADIUS)
		end)

		t.it("keeps trees off the paths, obbies and plaza", function()
			for _, tree in MapLayout.TREES do
				t.check(insideIsland(tree, 10), "a tree is off the island")
				t.check(Vector3.new(tree.X, 0, tree.Z).Magnitude > MapLayout.PLAZA_RADIUS + 6, "a tree is on the plaza")
				for _, path in MapLayout.PATHS do
					local from, to = path.From, path.To
					local along = (to - from).Unit
					local d = tree - from
					local t0 = math.clamp(d:Dot(along), 0, (to - from).Magnitude)
					local closest = from + along * t0
					t.check((tree - closest).Magnitude > path.Width / 2 + 4, "a tree blocks a path")
				end
				for _, obby in MapLayout.Obbies do
					for _, platform in obby.Platforms do
						local flat = Vector3.new(tree.X - platform.Position.X, 0, tree.Z - platform.Position.Z)
						t.check(flat.Magnitude > 9, "a tree is in the way of " .. obby.Name)
					end
				end
			end
		end)

		t.it("puts the lamps on the plaza", function()
			t.check(#MapLayout.LAMPS >= 4, "too few lamps")
			for _, lamp in MapLayout.LAMPS do
				t.check(lamp.Magnitude < MapLayout.PLAZA_RADIUS, "a lamp is off the plaza")
			end
		end)
	end)
end
