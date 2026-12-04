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
			t.near(easy.Luck, 0.35, 1e-9)
			t.near(hard.Luck, 1, 1e-9)
			t.eq(easy.Duration, 90)
			t.eq(hard.Duration, 180)
			t.check(hard.MinTime > easy.MinTime, "the hard obby should take longer")
			t.check(#easy.Platforms >= 12, "the easy obby should have at least 12 jumps")
			t.check(#hard.Platforms >= 25, "the hard obby should be long")
			local highest = 0
			for _, platform in hard.Platforms do
				highest = math.max(highest, MapLayout.top(platform))
			end
			t.check(highest >= 25, "the hard obby should climb high over the lava")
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

	t.describe("forge and landscape", function()
		local function nearestOnPath(path: any, point: Vector3): number
			local from, to = path.From, path.To
			local along = (to - from).Unit
			local d = point - from
			local t0 = math.clamp(d:Dot(along), 0, (to - from).Magnitude)
			local flat = point - (from + along * t0)
			return Vector3.new(flat.X, 0, flat.Z).Magnitude
		end

		t.it("turns the forge to face the spawn, with a path to its door", function()
			local forge = MapLayout.FORGE
			t.check(insideIsland(forge.Center, 20), "forge is off the island")
			local toSpawn = MapLayout.SPAWN - forge.Center
			toSpawn = Vector3.new(toSpawn.X, 0, toSpawn.Z).Unit
			t.check(forge.Facing:Dot(toSpawn) > 0.99, "the forge doesn't face the spawn")
			t.check(math.abs(forge.Facing.Magnitude - 1) < 1e-6 and forge.Facing.Y == 0, "forge facing isn't a flat direction")
			local front = MapLayout.FORGE_FRONT
			t.check((front - forge.Center).Magnitude < forge.Size.Z / 2 + 0.01, "front step is off the hut")
			-- Some path reaches the front step from the plaza.
			local reached = false
			for _, path in MapLayout.PATHS do
				if nearestOnPath(path, front) < path.Width / 2 + 3 and Vector3.new(path.From.X, 0, path.From.Z).Magnitude <= MapLayout.PLAZA_RADIUS then
					reached = true
				end
			end
			t.check(reached, "no path leads from the plaza to the forge")
			-- Only the forge's own path comes near it.
			for _, path in MapLayout.PATHS do
				if path.Arch then
					t.check(nearestOnPath(path, forge.Center) > math.max(forge.Size.X, forge.Size.Z) / 2 + path.Width / 2, "the forge sits on a path")
				end
			end
			t.check(Vector3.new(forge.Center.X, 0, forge.Center.Z).Magnitude > MapLayout.PLAZA_RADIUS + forge.Size.X / 2, "forge overlaps the plaza")
			local reach = math.sqrt(forge.Size.X ^ 2 + forge.Size.Z ^ 2) / 2
			for _, tree in MapLayout.TREES do
				local flat = Vector3.new(tree.X - forge.Center.X, 0, tree.Z - forge.Center.Z)
				t.check(flat.Magnitude > reach + 5, "a tree grows into the forge")
			end
			-- Smith, anvil, hearth and rack are inside the hut; the smith is behind the anvil.
			local spots: { [string]: Vector3 } = { Smith = forge.Smith, Anvil = forge.Anvil, Hearth = forge.Hearth, Rack = forge.Rack }
			for name, spot in spots do
				t.check(math.abs(spot.X - forge.Center.X) < forge.Size.X / 2 - 1, name .. " is outside the forge (x)")
				t.check(math.abs(spot.Z - forge.Center.Z) < forge.Size.Z / 2 - 1, name .. " is outside the forge (z)")
			end
			t.check(forge.Smith.Z > forge.Anvil.Z, "the smith should stand behind the anvil")
		end)

		t.it("keeps hills away from everything you walk to", function()
			for _, hill in MapLayout.HILLS do
				local c = hill.Center
				t.check(math.abs(c.X) < MapLayout.GRASS_HALF and math.abs(c.Z) < MapLayout.GRASS_HALF, "a hill is off the island")
				t.check(Vector3.new(c.X, 0, c.Z).Magnitude > MapLayout.PLAZA_RADIUS + hill.Radius + 20, "a hill is on the plaza")
				for _, path in MapLayout.PATHS do
					t.check(nearestOnPath(path, c) > hill.Radius + path.Width, "a hill covers a path")
				end
				for _, obby in MapLayout.Obbies do
					local parts = { obby.Start, obby.Finish }
					for _, p in obby.Platforms do
						table.insert(parts, p)
					end
					for _, p in parts do
						local flat = Vector3.new(p.Position.X - c.X, 0, p.Position.Z - c.Z)
						t.check(flat.Magnitude > hill.Radius + 10, "a hill is in the way of " .. obby.Name)
					end
				end
				local places: { [string]: Vector3 } = {
					Cave = MapLayout.CAVE.Center,
					Perch = MapLayout.PERCH.Center,
					Well = MapLayout.WELL,
					Forge = MapLayout.FORGE.Center,
					Pond = MapLayout.POND.Center,
				}
				for name, spot in places do
					local flat = Vector3.new(spot.X - c.X, 0, spot.Z - c.Z)
					t.check(flat.Magnitude > hill.Radius + 20, "a hill is too close to the " .. name)
				end
			end
		end)

		t.it("keeps the pond clear of paths and trees", function()
			local pond = MapLayout.POND
			for _, path in MapLayout.PATHS do
				t.check(nearestOnPath(path, pond.Center) > pond.Radius + path.Width, "the pond floods a path")
			end
			for _, tree in MapLayout.TREES do
				t.check((Vector3.new(tree.X, 0, tree.Z) - pond.Center).Magnitude > pond.Radius + 6, "a tree is in the pond")
			end
		end)

		t.it("puts the cool areas on the island, clear of everything else", function()
			t.check(#MapLayout.AREAS >= 3, "too few areas")
			local others: { [string]: { Center: Vector3, Radius: number } } = {
				Forge = { Center = MapLayout.FORGE.Center, Radius = 13 },
				Pond = { Center = MapLayout.POND.Center, Radius = MapLayout.POND.Radius },
				Cave = { Center = MapLayout.CAVE.Center, Radius = 14 },
				Perch = { Center = MapLayout.PERCH.Center, Radius = MapLayout.PERCH.StepRadius + 3 },
				Well = { Center = MapLayout.WELL, Radius = MapLayout.WELL_RADIUS + 2 },
				Plaza = { Center = Vector3.zero, Radius = MapLayout.PLAZA_RADIUS },
			}
			for index, hill in MapLayout.HILLS do
				others["Hill" .. index] = { Center = hill.Center, Radius = hill.Radius }
			end
			for index, tree in MapLayout.TREES do
				others["Tree" .. index] = { Center = tree, Radius = 5 }
			end
			for _, area in MapLayout.AREAS do
				local c = Vector3.new(area.Center.X, 0, area.Center.Z)
				t.eq(MapLayout.AreaByKey[area.Key], area)
				t.check(MapLayout.onGrass(c, area.Radius * 0.5), area.Name .. " is off the island")
				for name, other in others do
					local o = Vector3.new(other.Center.X, 0, other.Center.Z)
					t.check((c - o).Magnitude > area.Radius + other.Radius + 4, area.Name .. " overlaps " .. name)
				end
				for _, path in MapLayout.PATHS do
					t.check(nearestOnPath(path, c) > area.Radius + path.Width, area.Name .. " covers a path")
				end
				for _, obby in MapLayout.Obbies do
					local parts = { obby.Start, obby.Finish }
					for _, p in obby.Platforms do
						table.insert(parts, p)
					end
					for _, p in parts do
						local flat = Vector3.new(p.Position.X, 0, p.Position.Z)
						t.check((flat - c).Magnitude > area.Radius + 12, area.Name .. " is in the way of " .. obby.Name)
					end
				end
				for _, other in MapLayout.AREAS do
					if other ~= area then
						t.check((other.Center - area.Center).Magnitude > other.Radius + area.Radius + 20, area.Name .. " is too close to " .. other.Name)
					end
				end
			end
		end)

		t.it("rounds off the island's corners", function()
			local half = MapLayout.GRASS_HALF
			t.check(MapLayout.onGrass(Vector3.new(0, 0, half - 1), 0), "edge middle should be grass")
			t.check(not MapLayout.onGrass(Vector3.new(half - 1, 0, half - 1), 0), "square corner should be rounded off")
			t.check(MapLayout.onGrass(Vector3.zero, 50), "the middle is grass")
		end)

		t.it("scatters plenty of decorations, all in clear spots", function()
			t.check(#MapLayout.DECOR >= 120, "only " .. #MapLayout.DECOR .. " decorations")
			local kinds: { [string]: boolean } = {}
			for _, decor in MapLayout.DECOR do
				kinds[decor.Kind] = true
				t.check(MapLayout.isClear(decor.Position, if decor.Kind == "Tree" then 6 else 0), "a " .. decor.Kind .. " is somewhere it shouldn't be")
				t.check(MapLayout.onGrass(decor.Position, 10), "a decoration is off the island")
			end
			for _, kind in { "Flower", "Bush", "Rock", "Mushroom", "Tree" } do
				t.check(kinds[kind] == true, "no " .. kind .. " decorations")
			end
			t.check(not MapLayout.isClear(MapLayout.SPAWN, 0), "the spawn should be off limits")
			t.check(not MapLayout.isClear(MapLayout.FORGE.Center, 0), "the forge should be off limits")
		end)
	end)
end
