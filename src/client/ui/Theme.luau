--!strict
-- Paleta synthwave de la interfaz.

local rgb = Color3.fromRGB

return {
	background = rgb(18, 10, 38),
	panel = rgb(30, 18, 58),
	row = rgb(46, 28, 84),
	pink = rgb(255, 52, 156),
	cyan = rgb(48, 228, 255),
	violet = rgb(146, 82, 255),
	gold = rgb(255, 200, 54),
	green = rgb(72, 240, 138),
	red = rgb(255, 58, 86),
	text = rgb(255, 255, 255),
	muted = rgb(190, 170, 230),
	ink = rgb(20, 8, 36),
	title = Enum.Font.Michroma,
	number = Enum.Font.GothamBlack,
	body = Enum.Font.GothamBold,
	rarity = {
		Common = rgb(190, 200, 220),
		Uncommon = rgb(72, 240, 138),
		Rare = rgb(48, 180, 255),
		Epic = rgb(186, 104, 255),
		Legendary = rgb(255, 200, 54),
		Secret = rgb(255, 52, 156),
	} :: { [string]: Color3 },
}
