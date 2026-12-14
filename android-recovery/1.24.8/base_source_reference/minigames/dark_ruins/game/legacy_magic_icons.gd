extends RefCounted
## DARK RUINS • the seven campaign seals. One transparent image per gift;
## the existing HUD supplies the clipped plate, selection ring and key states.
## Use the same parchment, gilding, dark inlay and vermilion as HUD.glyph().
## Kept as complete 64 px SVGs so the game has no extra import dependencies.
const START := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
const END := '</svg>'
const SVG := {
	# A curled tongue of flame cupping a live coal.
	"fireball": START + """
<path fill="#f8edd4" d="M32 4C35 17 17 18 19 34Q13 31 14 23Q1 45 22 55C7 36 30 26 32 16Q40 25 38 32Q45 31 48 24C54 33 54 48 42 55C58 51 61 32 47 16L43 24Q42 11 32 4Z"/>
<path fill="#e8c685" d="M32 26C30 34 20 35 20 45C20 52 25 57 32 59C48 55 49 41 43 35L38 40Q38 32 32 26Z"/>
<path fill="#ca5854" d="M32 38L38 48L32 56L26 48Z"/>
<path fill="#f8edd4" d="M32 43L34.5 48L32 51L29.5 48Z"/>
<path fill="#e8c685" d="M18 8L21 14L18 19L15 14Z"/>
""" + END,
	# Curved hook, ring and a single loose bight.
	"rope": START + """
<path fill="#f8edd4" d="M12 25L17 12L20 17C35 6 49 13 50 26L44 26C44 16 34 12 22 21L28 23Z"/>
<path fill="#f8edd4" d="M30 4L39 11L32 15Z"/>
<path fill="none" stroke="#e8c685" stroke-width="4" d="M47 24C39 24 39 35 47 35C54 35 54 24 47 24Z"/>
<path fill="none" stroke="#f8edd4" stroke-width="4.5" d="M46 35C43 50 10 55 10 42C10 30 29 31 29 44Q29 56 43 55"/>
<path fill="#e8c685" d="M43 49L49 55L43 60L38 55Z"/>
""" + END,
	# Kite shield with raised spine and inset four-point seal.
	"shield": START + """
<path fill="#f8edd4" d="M32 5L43 11L54 13L52 33Q50 47 32 59Q14 47 12 33L10 13L21 11Z"/>
<path fill="#e8c685" d="M32 5L43 11L54 13L52 33Q50 47 32 59Z"/>
<path fill="#10272c" d="M32 11L42 16L49 17L47 32Q45 43 32 53Q19 43 17 32L15 17L22 16Z"/>
<path fill="#e8c685" d="M32 16L36 26L45 29L36 33L32 47L28 33L19 29L28 26Z"/>
<path fill="#f8edd4" d="M32 16L32 29L19 29L28 26ZM32 29L45 29L36 33L32 47Z"/>
<path fill="#10272c" d="M32 25L35 29L32 34L29 29Z"/>
""" + END,
	# A rolled page with an hourglass impressed into the wax line.
	"rewind": START + """
<path fill="#f8edd4" d="M17 9H49A8 8 0 0 1 57 17V23H48V46H53V49Q52 56 45 56H15Q7 55 7 48V42H16V16Q16 13 13 13Q10 13 10 17V19H13V23H6V17Q6 9 15 9Z"/>
<path fill="#10272c" d="M19 13H44L44 45Q44 49 48 51H19L20 47V17Z"/>
<path fill="#e8c685" d="M22 18H42V22H40Q40 27 35 31Q40 35 40 41H42V45H22V41H24Q24 35 29 31Q24 27 24 22H22Z"/>
<path fill="#10272c" d="M28 22H36L32 28ZM27 41L32 35L37 41Z"/>
<path fill="#a4906d" d="M17 46H11V49L15 52L17 49ZM48 13V19H53V17Q53 13 48 13Z"/>
""" + END,
	# Acrobatic tuck in a broken forward arc. Negative space separates
	# the head and arm even in the smaller status chip.
	"roll": START + """
<path fill="#f8edd4" d="M10 27C15 1 52 1 57 24L62 22L54 36L46 22L52 24C46 8 22 7 10 27Z"/>
<path fill="#e8c685" d="M11 32C13 55 42 63 56 36C52 65 10 63 11 32Z"/>
<circle cx="39" cy="24" r="6" fill="#f8edd4"/>
<path fill="#f8edd4" d="M31 19Q17 21 17 35Q17 45 29 45L39 42L42 36L33 34L29 38L24 36L29 27Z"/>
<path fill="#e8c685" d="M2 18H14L10 22ZM2 30H13L10 34Z"/>
""" + END,
	# Upright blade, hotter than the diagonal normal strike.
	"rage": START + """
<path fill="#f8edd4" d="M32 3L38 15L36 41H28L26 15Z"/>
<path fill="#ca5854" d="M32 11L34 16L33 41H31L30 16Z"/>
<path fill="#f18d79" d="M22 36Q10 34 10 17L18 23L15 9L23 16L21 29ZM42 36Q54 34 54 17L46 23L49 9L41 16L43 29Z"/>
<path fill="#e8c685" d="M14 36L32 41L50 36L46 43L35 46V54L32 59L29 54V46L18 43Z"/>
<path fill="#10272c" d="M32 36L38 42L32 48L26 42Z"/>
<path fill="#f8edd4" d="M32 38L36 42L32 46L28 42Z"/>
""" + END,
	# The bent limbs, taut outline and diagonal bolt share one silhouette.
	"crossbow": START + """
<path fill="none" stroke="#e8c685" stroke-width="3.5" d="M10 12L18 46L52 54"/>
<path fill="#f8edd4" d="M8 10Q24 9 38 23L33 28Q23 14 8 14L5 8ZM54 56Q55 40 41 26L36 31Q50 41 50 56L56 59Z"/>
<path fill="#f8edd4" d="M7 52L17 42L22 47L12 57L7 57ZM18 39L44 13L50 19L24 45Z"/>
<path fill="#10272c" d="M22 40L41 18L46 23L24 42Z"/>
<path fill="#e8c685" d="M58 6L52 23L48 19L27 40L24 37L45 16L41 12Z"/>
<path fill="#e8c685" d="M13 37L27 51L21 52L12 43Z"/>
""" + END
}

static func texture(key:String)->Texture2D:
	if not SVG.has(key):return null
	var image:=Image.new()
	if image.load_svg_from_string(SVG[key])!=OK:return null
	return ImageTexture.create_from_image(image)

