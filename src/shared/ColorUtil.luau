--!strict
--[[
	ColorUtil
	Readability maths (WCAG contrast) so every Brainrot name stays legible on
	the dark UI cards, including near-black star colours like "Negative Aura".
]]

local ColorUtil = {}

-- Dark card background behind names (lighter top stop = worst case).
ColorUtil.CARD_BACKGROUND = Color3.fromRGB(38, 32, 64)
-- Large display text needs 3:1 (WCAG AA for large text).
ColorUtil.MIN_TEXT_CONTRAST = 3

local function channel(c: number): number
	if c <= 0.03928 then
		return c / 12.92
	end
	return ((c + 0.055) / 1.055) ^ 2.4
end

function ColorUtil.luminance(color: Color3): number
	return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end

function ColorUtil.contrast(a: Color3, b: Color3): number
	local la, lb = ColorUtil.luminance(a), ColorUtil.luminance(b)
	local lighter, darker = math.max(la, lb), math.min(la, lb)
	return (lighter + 0.05) / (darker + 0.05)
end

-- Lightens a colour toward white just enough to reach minRatio on background.
-- Colours that already pass are returned unchanged, so hues are preserved.
function ColorUtil.readableOn(color: Color3, background: Color3, minRatio: number?): Color3
	local target = minRatio or ColorUtil.MIN_TEXT_CONTRAST
	if ColorUtil.contrast(color, background) >= target then
		return color
	end
	local white = Color3.new(1, 1, 1)
	for step = 1, 20 do
		local candidate = color:Lerp(white, step * 0.05)
		if ColorUtil.contrast(candidate, background) >= target then
			return candidate
		end
	end
	return white
end

return ColorUtil
