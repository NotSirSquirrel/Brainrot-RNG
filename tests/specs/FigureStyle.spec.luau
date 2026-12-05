--!strict
-- Every Brainrot gets a figure, the same one every time, and rarer tiers look rarer.

return function(t: any, deps: any)
	local FigureStyle = deps.FigureStyle
	local BrainrotData = deps.BrainrotData

	t.it("gives every Brainrot a complete style", function()
		for _, item in BrainrotData.List do
			local style = FigureStyle.forItem(item)
			t.check(table.find(FigureStyle.BODIES, style.Body) ~= nil, item.Id .. " body")
			t.check(table.find(FigureStyle.MOUTHS, style.Mouth) ~= nil, item.Id .. " mouth")
			t.check(style.Eyes >= 1 and style.Eyes <= 3, item.Id .. " eyes")
			t.check(style.Size >= FigureStyle.BASE_SIZE and style.Size <= FigureStyle.BASE_SIZE * 6, item.Id .. " size")
			t.eq(style.Color, item.StarColor, item.Id .. " colour")
		end
	end)

	t.it("is the same every time", function()
		for _, item in BrainrotData.List do
			local a, b = FigureStyle.forItem(item), FigureStyle.forItem(item)
			t.eq(a.Body, b.Body)
			t.eq(a.Eyes, b.Eyes)
			t.eq(a.Mouth, b.Mouth)
		end
		t.eq(FigureStyle.hash("abc"), FigureStyle.hash("abc"))
		t.check(FigureStyle.hash("abc") ~= FigureStyle.hash("abd"), "hash ignores characters")
	end)

	t.it("uses every body shape and mouth across the roster", function()
		local bodies, mouths, cyclopes = {}, {}, 0
		for _, item in BrainrotData.List do
			local style = FigureStyle.forItem(item)
			bodies[style.Body] = (bodies[style.Body] or 0) + 1
			mouths[style.Mouth] = (mouths[style.Mouth] or 0) + 1
			if style.Eyes == 1 then
				cyclopes += 1
			end
		end
		for _, body in FigureStyle.BODIES do
			t.check((bodies[body] or 0) >= 20, "too few " .. body .. " bodies")
		end
		for _, mouth in FigureStyle.MOUTHS do
			t.check((mouths[mouth] or 0) >= 20, "too few " .. mouth .. " mouths")
		end
		t.check(cyclopes > 0, "no one-eyed Brainrots")
	end)

	t.it("keeps most Brainrots the same size and makes the extremely rare ones huge", function()
		local previous = 0
		for _, item in BrainrotData.List do
			local size = FigureStyle.forItem(item).Size
			if item.Rarity < FigureStyle.GIANT_FROM then
				t.eq(size, FigureStyle.BASE_SIZE, item.Id .. " should be normal size")
			else
				t.check(size > FigureStyle.BASE_SIZE, item.Id .. " should be bigger than normal")
			end
			t.check(size >= previous, item.Id .. " is smaller than a commoner Brainrot")
			previous = size
		end
		t.check(FigureStyle.scaleFor(1e7) >= 2.5, "1 in 10M should be at least 2.5x")
		t.check(FigureStyle.scaleFor(999_999_999_999) >= 5.5, "the rarest should be about 6x")
		t.eq(FigureStyle.scaleFor(1e15), 6)
	end)

	t.it("gives rarer tiers fancier accessories", function()
		for _, item in BrainrotData.List do
			local style = FigureStyle.forItem(item)
			local order = BrainrotData.tierFor(item.Rarity).Order
			if order <= 2 then
				t.check(not (style.Crown or style.Wings or style.Halo or style.Glow), item.Id .. " is too fancy for its tier")
			end
			if item.Tier == "Legendary" then
				t.check(style.Crown and style.Glow, item.Id .. " Legendary needs a crown and glow")
			end
			if item.Tier == "Mythic" then
				t.check(style.Crown and style.Wings, item.Id .. " Mythic needs a crown and wings")
			end
			if item.Tier == "Transcendent" then
				t.check(style.Halo and style.Wings and style.Shell, item.Id .. " Transcendent needs halo, wings and shell")
			end
		end
	end)
end
