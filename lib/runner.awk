# The pixel renderer. bash sends one command per line. For every "F" line this
# draws the whole world and prints only the cells that changed (two pixels per
# cell with "▀"), then answers "k".
#
# run with: -v cols=COLS -v rows=ROWS -v sprites=FILE -v tty=/dev/tty

BEGIN {
	W = cols + 0; H = rows * 2; E = "\033"; ORS = ""
	if (tty == "") tty = "/dev/tty"
	srand(7)
	GYL = H - 13
	PX = int(W * .24)
	P = 1024
	palette()
	font_init()
	load_sprites(sprites)
	world_init()
	reset_level()
	MODE = 0; T = 0; LASTT = 0; NU = 0; TH = 1; OTH = 1; WIPET = -1e9; SPOT = ""
}

# ---------- colors ----------
function col(name, r, g, b) {
	C[name] = NC; DR = r; DG = g; DB = b
	FG[NC] = E "[38;2;" r ";" g ";" b "m"; BG[NC] = E "[48;2;" r ";" g ";" b "m"
	# a brighter copy for screen flashes
	r = int(r + (255 - r) * .55); g = int(g + (255 - g) * .55); b = int(b + (255 - b) * .55)
	FG[NC + 300] = E "[38;2;" r ";" g ";" b "m"; BG[NC + 300] = E "[48;2;" r ";" g ";" b "m"
	# and a darker copy for menus and pauses
	r = int(DR * .3); g = int(DG * .3); b = int(DB * .3)
	FG[NC + 600] = E "[38;2;" r ";" g ";" b "m"; BG[NC + 600] = E "[48;2;" r ";" g ";" b "m"
	return NC++
}
function cols3(list, arr, base,    s, n, i, c3) {
	n = split(list, s, " ")
	for (i = 1; i <= n; i++) { split(s[i], c3, ","); arr[base + i - 1] = col("c" NC, c3[1], c3[2], c3[3]) }
	return n
}
function palette(    n, s, i, c3) {
	NC = 0
	# skies for the four places, then the fever sky
	NSKY = cols3("44,20,74 74,30,94 112,40,104 152,56,108 192,76,104 226,102,98 246,132,92 252,162,92 255,192,104 255,216,134", SKY, 0)
	cols3("11,6,32 22,10,52 34,14,70 48,18,84 64,22,96 84,28,106 106,36,112 132,46,116 160,60,118 190,82,118", SKY, 16)
	cols3("20,6,30 40,10,50 62,16,70 88,24,90 116,34,108 146,46,124 176,62,138 204,84,150 226,110,160 240,140,170", SKY, 32)
	cols3("2,8,24 6,16,44 10,26,64 14,38,84 20,52,104 28,68,122 40,86,140 56,106,156 76,128,170 100,150,184", SKY, 48)
	cols3("40,8,30 70,14,44 104,22,54 140,32,60 176,46,62 206,64,60 228,90,58 242,122,62 250,158,72 255,196,96", SKY, 64)
	# per place: mountain, hill, house, roof, dark window
	split("96,44,96 44,18,70 72,26,82 46,24,82", s, " ")
	for (i = 0; i < 4; i++) { split(s[i + 1], c3, ","); MTC[i] = col("mt" i, c3[1], c3[2], c3[3]) }
	split("66,28,76 30,12,52 52,18,64 30,44,86", s, " ")
	for (i = 0; i < 4; i++) { split(s[i + 1], c3, ","); HLC[i] = col("hl" i, c3[1], c3[2], c3[3]) }
	split("40,16,52 20,8,38 34,10,46 16,22,46", s, " ")
	for (i = 0; i < 4; i++) { split(s[i + 1], c3, ","); TWC[i] = col("tw" i, c3[1], c3[2], c3[3]) }
	split("60,26,70 36,18,60 56,20,70 210,226,245", s, " ")
	for (i = 0; i < 4; i++) { split(s[i + 1], c3, ","); TRC[i] = col("tr" i, c3[1], c3[2], c3[3]) }
	split("66,32,74 40,22,62 52,22,64 28,36,66", s, " ")
	for (i = 0; i < 4; i++) { split(s[i + 1], c3, ","); WNC[i] = col("wn" i, c3[1], c3[2], c3[3]) }
	# stars, moon kind (1 moon, 2 sunset, 3 pink moon)
	STARS[0] = 0; STARS[1] = 1; STARS[2] = 1; STARS[3] = 1
	MOONK[0] = 2; MOONK[1] = 1; MOONK[2] = 3; MOONK[3] = 1
	col("star", 255, 250, 228); col("star2", 170, 160, 220)
	col("moon", 255, 242, 206); col("moon2", 226, 206, 168)
	col("sun", 255, 150, 80); col("sun2", 255, 200, 110); col("pmoon", 255, 200, 226); col("pmoon2", 236, 150, 190)
	col("snowcap", 220, 236, 255); col("aur1", 90, 255, 190); col("aur2", 60, 200, 220)
	col("lit", 255, 196, 96); col("lit2", 255, 146, 70)
	col("rope", 70, 36, 60); col("lanoff", 90, 40, 60); col("lanon", 255, 90, 90); col("langlow", 255, 200, 110)
	col("ridge2", 128, 118, 190); col("ridge", 86, 78, 140); col("tile", 52, 46, 92); col("tile2", 66, 60, 112)
	col("seam", 30, 26, 58); col("eave", 16, 10, 30); col("snowr", 236, 244, 255); col("snowr2", 180, 200, 236)
	col("awnr", 220, 50, 70); col("awnw", 250, 236, 230); col("stall", 70, 34, 30); col("stall2", 110, 60, 40)
	col("sak", 255, 160, 200); col("sak2", 230, 110, 170); col("sak3", 255, 220, 236); col("trunk", 70, 36, 40)
	col("pine", 30, 70, 70); col("pine2", 20, 50, 56)
	col("pag", 74, 46, 88); col("pagr", 110, 56, 96)
	col("sh0", 8, 2, 14); col("sh1", 22, 6, 32); col("shedge", 120, 20, 70); col("shedge2", 220, 40, 90)
	col("eye", 255, 60, 60); col("eyew", 255, 240, 240); col("teeth", 240, 230, 240)
	col("panel", 26, 14, 46); col("panel2", 12, 6, 24); col("border", 255, 110, 170)
	col("white", 255, 255, 255); col("dim", 150, 130, 180); col("dark", 24, 8, 34)
	col("gold", 255, 210, 90); col("pink", 255, 120, 180); col("cyan", 110, 210, 255)
	col("green", 130, 240, 150); col("red", 255, 70, 90); col("lav", 190, 150, 255)
	col("torii", 230, 50, 50); col("torii2", 150, 24, 40)
	n = split("255,120,200 255,210,90 110,210,255 140,255,160 200,150,255 255,255,255 255,90,80 140,90,200", s, " ")
	NFAM = 7
	for (i = 1; i <= n; i++) {
		split(s[i], c3, ",")
		FW[i - 1, 0] = col("fw" i "a", c3[1], c3[2], c3[3])
		FW[i - 1, 1] = col("fw" i "b", int(c3[1] * .7), int(c3[2] * .6), int(c3[3] * .7))
		FW[i - 1, 2] = col("fw" i "c", int(c3[1] * .4), int(c3[2] * .3), int(c3[3] * .45))
	}
	cols3("255,236,250 255,190,226 255,140,196 255,110,170 250,96,140 255,150,110 255,200,100", GRAD, 0)
	# sprite letters
	L["K"] = col("outline", 34, 18, 44); L["H"] = col("hair", 58, 34, 70); L["h"] = col("hair2", 110, 70, 120)
	L["R"] = col("R", 235, 60, 90); L["r"] = col("r", 170, 30, 60)
	L["S"] = col("skin", 255, 216, 190); L["s"] = col("skin2", 222, 160, 140)
	L["E"] = col("eyes", 40, 20, 60); L["B"] = col("blush", 255, 140, 160)
	L["P"] = col("yuk", 255, 128, 178); L["p"] = col("yuk2", 200, 70, 135)
	L["w"] = col("flower", 255, 240, 250); L["W"] = C["white"]
	L["Y"] = col("obi", 255, 206, 84); L["y"] = col("obi2", 204, 140, 40)
	L["G"] = col("geta", 130, 80, 50); L["O"] = col("orange", 255, 190, 90); L["k"] = col("cap", 90, 50, 40)
	L["M"] = col("tongue", 255, 120, 160); L["D"] = col("wood", 200, 150, 100); L["d"] = col("wood2", 150, 100, 60)
	L["b"] = col("straw", 110, 80, 50)
	L["V"] = col("purple", 150, 90, 210); L["v"] = col("purple2", 100, 50, 150)
	L["C"] = col("wisp", 110, 210, 255); L["c"] = col("wisp2", 190, 240, 255)
	# Hana wears blue
	SWAP["H"] = col("hhair", 120, 66, 40); SWAP["h"] = col("hhair2", 170, 100, 60)
	SWAP["P"] = col("hyuk", 110, 170, 255); SWAP["p"] = col("hyuk2", 60, 100, 200)
	SWAP["R"] = col("hrib", 255, 210, 90); SWAP["r"] = col("hrib2", 200, 150, 40)
}

# ---------- sprites ----------
function load_sprites(file,    line, name, y, x, ch, n) {
	while ((getline line < file) > 0) {
		if (line ~ /^= /) { name = substr(line, 3); y = 0; continue }
		if (line == "" || line ~ /^#/) { name = ""; continue }
		if (name == "") continue
		SW[name] = length(line); SH[name] = y + 1
		for (x = 1; x <= length(line); x++) {
			ch = substr(line, x, 1)
			if (ch == ".") continue
			n = SN[name]++
			SX[name, n] = x - 1; SY[name, n] = y; SC[name, n] = L[ch]
			SCh[name, n] = (ch in SWAP) ? SWAP[ch] : L[ch]
		}
		y++
	}
	close(file)
}

# sprite with its top left at x0,y0; flip mirrors it; "hana" uses her colors; z scales it up
function spr(name, x0, y0, flip, who, z,    n, i, x, y, w, c, a, b) {
	n = SN[name]; w = SW[name]
	x0 = int(x0); y0 = int(y0)
	if (z < 1) z = 1
	for (i = 0; i < n; i++) {
		c = who == "hana" ? SCh[name, i] : SC[name, i]
		x = flip ? x0 + (w - 1 - SX[name, i]) * z : x0 + SX[name, i] * z
		y = y0 + SY[name, i] * z
		if (z == 1) {
			if (x >= 0 && x < W && y >= 0 && y < H) buf[y * W + x] = c
		} else for (b = 0; b < z; b++) for (a = 0; a < z; a++) put(x + a, y + b, c)
	}
}
# the same sprite in one color, for glows
function sprc(name, x0, y0, flip, c,    n, i, x, w) {
	n = SN[name]; w = SW[name]
	for (i = 0; i < n; i++) {
		x = flip ? x0 + w - 1 - SX[name, i] : x0 + SX[name, i]
		put(int(x), int(y0) + SY[name, i], c)
	}
}

# ---------- font ----------
function glyph(ch, s,    rows, y, x, n) {
	split(s, rows, " ")
	n = 0
	for (y = 0; y < 7; y++) for (x = 0; x < 5; x++)
		if (substr(rows[y + 1], x + 1, 1) == "1") { GX[ch, n] = x; GY[ch, n] = y; n++ }
	GN[ch] = n
}
function font_init() {
	glyph("A", "01110 10001 10001 11111 10001 10001 10001"); glyph("B", "11110 10001 10001 11110 10001 10001 11110")
	glyph("C", "01111 10000 10000 10000 10000 10000 01111"); glyph("D", "11110 10001 10001 10001 10001 10001 11110")
	glyph("E", "11111 10000 10000 11110 10000 10000 11111"); glyph("F", "11111 10000 10000 11110 10000 10000 10000")
	glyph("G", "01111 10000 10000 10011 10001 10001 01111"); glyph("H", "10001 10001 10001 11111 10001 10001 10001")
	glyph("I", "11111 00100 00100 00100 00100 00100 11111"); glyph("J", "00111 00010 00010 00010 00010 10010 01100")
	glyph("K", "10001 10010 10100 11000 10100 10010 10001"); glyph("L", "10000 10000 10000 10000 10000 10000 11111")
	glyph("M", "10001 11011 10101 10101 10001 10001 10001"); glyph("N", "10001 11001 10101 10011 10001 10001 10001")
	glyph("O", "01110 10001 10001 10001 10001 10001 01110"); glyph("P", "11110 10001 10001 11110 10000 10000 10000")
	glyph("Q", "01110 10001 10001 10001 10101 10010 01101"); glyph("R", "11110 10001 10001 11110 10100 10010 10001")
	glyph("S", "01111 10000 10000 01110 00001 00001 11110"); glyph("T", "11111 00100 00100 00100 00100 00100 00100")
	glyph("U", "10001 10001 10001 10001 10001 10001 01110"); glyph("V", "10001 10001 10001 10001 10001 01010 00100")
	glyph("W", "10001 10001 10001 10101 10101 10101 01010"); glyph("X", "10001 10001 01010 00100 01010 10001 10001")
	glyph("Y", "10001 10001 01010 00100 00100 00100 00100"); glyph("Z", "11111 00001 00010 00100 01000 10000 11111")
	glyph("0", "01110 10011 10101 10101 10101 11001 01110"); glyph("1", "00100 01100 00100 00100 00100 00100 01110")
	glyph("2", "01110 10001 00001 00110 01000 10000 11111"); glyph("3", "11110 00001 00001 01110 00001 00001 11110")
	glyph("4", "00010 00110 01010 10010 11111 00010 00010"); glyph("5", "11111 10000 11110 00001 00001 10001 01110")
	glyph("6", "00110 01000 10000 11110 10001 10001 01110"); glyph("7", "11111 00001 00010 00100 01000 01000 01000")
	glyph("8", "01110 10001 10001 01110 10001 10001 01110"); glyph("9", "01110 10001 10001 01111 00001 00010 01100")
	glyph("!", "00100 00100 00100 00100 00100 00000 00100"); glyph("?", "01110 10001 00001 00110 00100 00000 00100")
	glyph(".", "00000 00000 00000 00000 00000 00000 00100"); glyph(",", "00000 00000 00000 00000 00000 00100 01000")
	glyph("-", "00000 00000 00000 01110 00000 00000 00000"); glyph("+", "00000 00100 00100 11111 00100 00100 00000")
	glyph(":", "00000 00100 00000 00000 00000 00100 00000"); glyph("/", "00001 00010 00010 00100 01000 01000 10000")
	glyph("%", "11001 11010 00010 00100 01000 01011 10011"); glyph("'", "00100 00100 01000 00000 00000 00000 00000")
	glyph("x", "00000 00000 10001 01010 00100 01010 10001"); glyph(">", "01000 00100 00010 00001 00010 00100 01000")
	glyph("<", "00010 00100 01000 10000 01000 00100 00010"); glyph("*", "00000 10101 01110 11111 01110 10101 00000")
	glyph("=", "00000 00000 11111 00000 11111 00000 00000"); glyph("(", "00010 00100 01000 01000 01000 00100 00010")
	glyph(")", "01000 00100 00010 00010 00010 00100 01000"); glyph("\"", "01010 01010 00000 00000 00000 00000 00000")
	glyph(" ", "00000 00000 00000 00000 00000 00000 00000")
}
function tw(s, z) { return length(s) * 6 * z - z }
# text with a dark shadow (or a full outline when bigger than 1)
function txt(x0, y0, s, c, z,    n, k, ch, i, x, y, m, px, py, sh, ox, oy) {
	if (z < 1) z = 1
	s = toupper(s)
	if (s ~ /^X[0-9]/) s = "x" substr(s, 2)
	n = length(s)
	x0 = int(x0); y0 = int(y0)
	for (sh = 1; sh >= 0; sh--)
		for (k = 0; k < n; k++) {
			ch = substr(s, k + 1, 1)
			m = GN[ch]
			for (i = 0; i < m; i++) {
				px = x0 + (k * 6 + GX[ch, i]) * z; py = y0 + GY[ch, i] * z
				for (y = 0; y < z; y++) for (x = 0; x < z; x++) {
					if (sh) {
						if (z == 1) { put(px + 1, py + 1, C["dark"]); continue }
						for (oy = -1; oy <= 1; oy++) for (ox = -1; ox <= 1; ox++) put(px + x + ox, py + y + oy, C["dark"])
						put(px + x + 1, py + y + 2, C["dark"])
					} else put(px + x, py + y, c == "grad" ? GRAD[GY[ch, i]] : c)
				}
			}
		}
}
function put(x, y, c) { if (x >= 0 && x < W && y >= 0 && y < H) buf[y * W + x] = c }
function rect(x0, y0, w, h, c,    x, y) {
	for (y = y0; y < y0 + h; y++) for (x = x0; x < x0 + w; x++) put(x, y, c)
}
function box(x, y, w, h) {
	rect(x, y, w, h, C["panel"])
	rect(x, y, w, 1, C["border"]); rect(x, y + h - 1, w, 1, C["border"])
	rect(x, y, 1, h, C["border"]); rect(x + w - 1, y, 1, h, C["border"])
}

# ---------- the world: each place is drawn once into LAY ----------
# LAY holds a color, -1 for see-through, 1000+ for a window, 2000+ for a lantern
function lput(t, x, y, c,    yy) {
	x = (x % P + P) % P
	if (y < 0 || y >= GYL) return
	if (y < TOPC[t, x]) {
		for (yy = y; yy < TOPC[t, x]; yy++) LAY[t * 1000000 + x * 256 + yy] = -1
		TOPC[t, x] = y
	}
	LAY[t * 1000000 + x * 256 + y] = c
}
function house(t, x, bw, bh, b,    k, d, y, wy) {
	for (k = 0; k < bw; k++) {
		d = (k < 3) ? 3 - k : (k > bw - 4) ? k - (bw - 4) : 0
		for (y = GYL - bh + d; y < GYL; y++) {
			if (y < GYL - bh + 3) { lput(t, x + k, y, TRC[t]); continue }
			wy = (y - GYL + bh - 3) % 6
			if (k >= 3 && k <= bw - 4 && k % 5 >= 2 && k % 5 <= 3 && wy >= 2 && wy <= 4 && y < GYL - 3)
				lput(t, x + k, y, 1000 + ((b * 97 + int(k / 5) * 31 + int((y - GYL + bh) / 6) * 17) % 100) * 2 + (wy == 2))
			else lput(t, x + k, y, TWC[t])
		}
	}
}
function stall(t, x, bw, bh, b,    k, y) {
	for (k = 0; k < bw; k++) for (y = GYL - bh; y < GYL; y++) {
		if (y < GYL - bh + 4) {
			if (y == GYL - bh + 3 && k % 3 == 2) continue
			lput(t, x + k, y, (int(k / 2) % 2) ? C["awnr"] : C["awnw"])
		} else if (y < GYL - bh + 8 && k > 0 && k < bw - 1) lput(t, x + k, y, 1000 + ((b * 37) % 100) * 2 + 1)
		else if (y >= GYL - 4 || k == 0 || k == bw - 1) lput(t, x + k, y, C["stall2"])
		else lput(t, x + k, y, C["stall"])
	}
}
function tree(t, x, r,    cx, cy, dx, h, y, k) {
	cx = x + r; cy = GYL - 10 - r
	for (k = 0; k < 2; k++) for (y = cy; y < GYL; y++) lput(t, cx + k, y, C["trunk"])
	for (dx = -r; dx <= r; dx++) {
		h = int(sqrt(r * r - dx * dx) * .8)
		for (y = cy - h; y <= cy + h; y++)
			lput(t, cx + dx, y, ((dx * 3 + y * 5) % 7 == 0) ? C["sak3"] : ((dx + y) % 4 == 0 || y > cy + h - 2) ? C["sak2"] : C["sak"])
	}
}
function pagoda(t, x, bw, bh, b,    i, tiers, th, w, y, k, y0, off) {
	tiers = 4; th = int(bh / tiers)
	for (i = 0; i < tiers; i++) {
		w = bw - i * 4; off = i * 2
		y0 = GYL - (i + 1) * th
		for (k = -2; k < w + 2; k++) { lput(t, x + off + k, y0, C["snowr"]); lput(t, x + off + k, y0 + 1, C["pagr"]) }
		for (k = 2; k < w - 2; k++) for (y = y0 + 2; y < y0 + th; y++)
			lput(t, x + off + k, y, (k == int(w / 2) && y == y0 + 3) ? 1000 + ((b * 13 + i * 7) % 100) * 2 + 1 : C["pag"])
	}
	for (y = GYL - tiers * th - 6; y < GYL - tiers * th; y++) lput(t, x + int(bw / 2), y, C["pagr"])
}
function pine(t, x, h,    y, k, w) {
	for (y = 0; y < h; y++) {
		w = int(y * .45) + 1
		for (k = -w; k <= w; k++) lput(t, x + k, GYL - h - 3 + y, (y % 4 == 0 && k > -w) ? C["snowr"] : (k < 0 ? C["pine2"] : C["pine"]))
	}
	for (y = GYL - 3; y < GYL; y++) lput(t, x, y, C["trunk"])
}
function lanterns(t, x, n, y0,    k, y) {
	for (k = 0; k <= n; k++) {
		y = y0 + int(4 * sin(3.1416 * k / n))
		lput(t, x + k, y, C["rope"])
		if (k % 4 == 2) { lput(t, x + k, y + 1, 2000 + (x * 7 + k * 13) % 100); lput(t, x + k, y + 2, 3000 + (x * 7 + k * 13) % 100) }
	}
}
function world_init(    x, k, bw, bh, b, y, i, t, g) {
	for (t = 0; t < 4; t++) for (x = 0; x < P; x++) TOPC[t, x] = GYL
	for (x = 0; x < P; x++) {
		MT1[x] = int(H * .40 + H * .07 * sin(x * 6.2832 / 256) + H * .04 * sin(x * 6.2832 / 73) + 2 * sin(x / 5))
		MT2[x] = int(H * .55 + H * .05 * sin(x * 6.2832 / 170 + 1) + H * .02 * sin(x * 6.2832 / 41))
	}
	# Hoshimachi: houses
	x = 0; b = 0
	while (x < P - 40) {
		bw = 14 + int(rand() * 16); bh = int(H * .16) + int(rand() * H * .2); b++
		house(0, x, bw, bh, b)
		g = 3 + int(rand() * 10)
		if (rand() < .5) lanterns(0, x + bw, g, GYL - bh + 4)
		x += bw + g
	}
	# Lantern Street: food stalls and houses, lanterns everywhere
	x = 0
	while (x < P - 40) {
		bw = 16 + int(rand() * 10); b++
		if (rand() < .4) house(1, x, bw, int(H * .2) + int(rand() * H * .15), b)
		else stall(1, x, bw, int(H * .11) + int(rand() * 4), b)
		lanterns(1, x + bw - 2, 8, GYL - int(H * .25) - int(rand() * 6))
		x += bw + 2 + int(rand() * 6)
	}
	# Sakura Hill: cherry trees and a few houses
	x = 0
	while (x < P - 40) {
		b++
		if (rand() < .25) { bw = 14 + int(rand() * 8); house(2, x, bw, int(H * .14) + int(rand() * 8), b); x += bw + 3 }
		else { k = 6 + int(rand() * 6); tree(2, x, k); x += 2 * k + int(rand() * 4) - 2 }
	}
	# Frost Shrine: pagodas and pine trees in the snow
	x = 0
	while (x < P - 40) {
		b++
		if (rand() < .3) { bw = 18 + int(rand() * 6); pagoda(3, x, bw, int(H * .3) + int(rand() * 10), b); x += bw + 6 }
		else { k = 10 + int(rand() * 14); pine(3, x + 6, k); x += 9 + int(rand() * 6) }
	}
	for (y = 0; y < H; y++) { SKYR[y] = int(y * NSKY / (GYL - 4)); if (SKYR[y] >= NSKY) SKYR[y] = NSKY - 1 }
	NST = 0
	for (i = 0; i < W * H / 900; i++) {
		STX[NST] = int(rand() * W); STY[NST] = int(rand() * rand() * H * .55); STP[NST] = int(rand() * 40); NST++
	}
	MX = int(W * .58); MY = int(H * .2); MR = H > 70 ? 7 : 5
	for (x = 0; x < P; x++) { k = x % 72; FR[x] = 1 + int(7 * sin(3.1416 * k / 72)) }
}

function wd(t) { return t <= 0 ? S0 * t : S0 * (t + RAMP * t * t / (2 * LEN)) }
function speed_at(t) { return t <= 0 ? S0 : S0 * (1 + RAMP * t / LEN) }

function reset_level() {
	NO = 0; OH = 0; NI = 0; NP = 0; NS = 0; GATET = 0; NR = 0; split("", RT0); NTP = 0; BOSSN = ""; BOSSHP = 0; BOSSDT = -1e9; BOSSF = -1e9; BIGT = -1e9; SHK = -1e9; FLS = -1e9; DARKT = -1e9
	DS = 20; FIN = 0; NU = 0; SPOT = ""; CUT = 0; SAYT = ""
	S0 = .1; RAMP = .3; LEN = 120000; LEAD = 24; AIR = 600; BEAT = 500000; OFFS = 0
	split("", OJ); split("", OV); split("", IG)
}

function cam_at(t,    v, d) {
	if (FIN && t > FIN) {
		v = speed_at(FIN); d = t - FIN
		return wd(FIN) + v * 500 * (1 - exp(-d / 500))
	}
	if (CUT) return t * .02
	return wd(t)
}

# ---------- particles ----------
# kinds: 0 spark, 1 rocket, 2 trail or dust, 3 burst flash, 4 petal, 5 snow, 6 firefly
function part(x, y, vx, vy, life, fam, kind) {
	if (NP >= 700) return
	PXs[NP] = x; PYs[NP] = y; PVX[NP] = vx; PVY[NP] = vy; PL[NP] = life; PM[NP] = life; PF[NP] = fam; PK[NP] = kind; NP++
}
function burst(x, y, fam, n, big,    i, a, s) {
	n = int(n * .6)
	for (i = 0; i < n; i++) {
		a = 6.2832 * i / n + rand() * .2
		s = (big ? .05 : .035) * (i % 2 ? 1 : .55 + rand() * .45)
		part(x, y, cos(a) * s * 1.6, sin(a) * s, 700 + rand() * 600, fam, big ? 7 : 0)
	}
	part(x, y, 0, 0, 120, 5, 3)
}
function rocket(x0, y0, x1, y1, fam, n, ms) {
	if (NP >= 700) return
	part(x0, y0, (x1 - x0) / ms, (y1 - y0) / ms, ms, fam, 1)
	PN[NP - 1] = n
}
# the spirit gate: a torii with a swirling portal, Hana runs into it for a puzzle
function draw_gate(    x, y, dx, dy, d, c, i, s, cy) {
	x = int(PX + wd(GATET) - CAM)
	if (x < -30 || x > W + 30) return
	cy = GYL - 17
	for (dy = -17; dy <= 17; dy++) for (dx = -12; dx <= 12; dx++) {
		d = sqrt((dx / 12) ^ 2 + (dy / 17) ^ 2)
		if (d > 1) continue
		i = int(d * 7 - T / 90 + atan2(dy, dx) * 1.2)
		i = (i % 4 + 4) % 4
		c = d > .86 ? C["white"] : i == 0 ? C["lav"] : i == 1 ? C["cyan"] : i == 2 ? C["fw5a"] : C["pink"]
		put(x + dx, cy + dy, c)
	}
	# the torii around it
	rect(x - 16, GYL - 36, 3, 36, C["torii"]); rect(x + 14, GYL - 36, 3, 36, C["torii"])
	rect(x - 14, GYL - 36, 1, 36, C["torii2"]); rect(x + 16, GYL - 36, 1, 36, C["torii2"])
	rect(x - 18, GYL - 31, 37, 2, C["torii"])
	rect(x - 21, GYL - 38, 43, 3, C["torii"]); rect(x - 21, GYL - 36, 43, 1, C["torii2"])
	rect(x - 22, GYL - 40, 45, 2, C["dark"])
	put(x - 23, GYL - 41, C["dark"]); put(x + 23, GYL - 41, C["dark"])
	rect(x - 2, GYL - 35, 5, 4, C["gold"])
	if (rand() < .4) part(x - 10 + rand() * 20, GYL - 4 - rand() * 28, (rand() - .5) * .01, -.02, 500, rand() < .5 ? 2 : 4, 2)
	s = "SPIRIT GATE"
	if (int(T / 300) % 2 && GATET - T > 150) txt(x - int(tw(s, 1) / 2), GYL - 51, s, C["gold"], 1)
}

# a shot is a big firework that flies in an arc and follows its target
# SK: obstacle index, -1 a spot in the sky, -2 the boss
function shot(k, tx, ty, fam) {
	if (NS >= 12) return
	SX0[NS] = PX + 6; SY0[NS] = (PLY ? PLY : GYL - 22) + 8
	SK[NS] = k; STX[NS] = tx; STY[NS] = ty; SF[NS] = fam; ST0[NS] = T; NS++
}
function shot_at(i, u) {
	# where shot i is at u (0 to 1) along its arc
	if (SK[i] >= 0) { ob_pos(SK[i]); STX[i] = OPX; STY[i] = OPY + int(OPH / 2) }
	else if (SK[i] == -2) { STX[i] = BOSSX; STY[i] = BOSSY }
	SHX = (1 - u) * (1 - u) * SX0[i] + 2 * u * (1 - u) * (SX0[i] + STX[i]) / 2 + u * u * STX[i]
	SHY = (1 - u) * (1 - u) * SY0[i] + 2 * u * (1 - u) * ((SY0[i] + STY[i]) / 2 - 14) + u * u * STY[i]
}
function shots(    i, j, u, a, x, y, c, b) {
	j = 0
	for (i = 0; i < NS; i++) {
		u = (T - ST0[i]) / 240
		if (u >= 1) {
			# it hits: a big burst, a ring, and the target is gone
			shot_at(i, 1)
			if (SK[i] >= 0) OJ[SK[i]] = "X"
			burst(STX[i], STY[i], SF[i], SK[i] == -1 ? 50 : 80, 1)
			burst(STX[i], STY[i], 5, 24, 0)
			RX[NR % 8] = STX[i]; RY[NR % 8] = STY[i]; RT0[NR % 8] = T; RF[NR % 8] = SF[i]; NR++
			if (SK[i] != -1) SHK = T + 120
			continue
		}
		# the trail, thick at the front
		for (a = 14; a >= 1; a--) {
			b = u - a * .02; if (b < 0) continue
			shot_at(i, b); x = int(SHX); y = int(SHY)
			c = FW[SF[i], a < 5 ? 0 : a < 10 ? 1 : 2]
			if (a < 8) rect(x - 1, y - 1, 3, 3, c)
			else { put(x, y, c); put(x + 1, y, c) }
		}
		shot_at(i, u); x = int(SHX); y = int(SHY)
		# the head: a bright core with a colored glow
		rect(x - 3, y - 2, 7, 5, FW[SF[i], 1]); rect(x - 2, y - 3, 5, 7, FW[SF[i], 1])
		rect(x - 2, y - 1, 5, 3, FW[SF[i], 0]); rect(x - 1, y - 2, 3, 5, FW[SF[i], 0])
		rect(x - 1, y - 1, 3, 3, C["white"])
		if (rand() < .6) part(x, y, (rand() - .5) * .03, (rand() - .5) * .03, 220, SF[i], 0)
		if (j != i) { SX0[j] = SX0[i]; SY0[j] = SY0[i]; SK[j] = SK[i]; STX[j] = STX[i]; STY[j] = STY[i]; SF[j] = SF[i]; ST0[j] = ST0[i] }
		j++
	}
	NS = j
	# rings from the bursts
	for (i = 0; i < 8 && i < NR; i++) {
		u = (T - RT0[i]) / 260
		if (u < 0 || u >= 1) continue
		if (u < .25) { rect(RX[i] - 5, RY[i] - 3, 11, 7, C["white"]); rect(RX[i] - 3, RY[i] - 5, 7, 11, C["white"]) }
		b = 3 + u * 18
		c = u < .5 ? C["white"] : FW[RF[i], 0]
		for (a = 0; a < 40; a++) put(int(RX[i] + cos(a * .157) * b * 1.3), int(RY[i] + sin(a * .157) * b), c)
	}
}
function step_parts(dt,    i, j) {
	j = 0
	for (i = 0; i < NP; i++) {
		PL[i] -= dt
		if (PL[i] <= 0) {
			if (PK[i] == 1) burst(PXs[i], PYs[i], PF[i], PN[i], PN[i] > 30)
			continue
		}
		PXs[i] += PVX[i] * dt; PYs[i] += PVY[i] * dt
		if (PK[i] == 0 || PK[i] == 7) { PVY[i] += .00004 * dt; PVX[i] *= .996; PVY[i] *= .996 }
		else if (PK[i] == 2) PVY[i] += .00002 * dt
		else if (PK[i] == 4) PVX[i] = -.03 + .02 * sin(PL[i] / 200)
		else if (PK[i] == 6) { PVX[i] += (rand() - .5) * .002; PVY[i] += (rand() - .5) * .002 }
		if (PK[i] == 1 && rand() < .3) part(PXs[i], PYs[i], 0, .002, 160, PF[i], 2)
		if (j != i) { PXs[j] = PXs[i]; PYs[j] = PYs[i]; PVX[j] = PVX[i]; PVY[j] = PVY[i]; PL[j] = PL[i]; PM[j] = PM[i]; PF[j] = PF[i]; PK[j] = PK[i]; PN[j] = PN[i] }
		j++
	}
	NP = j
}
function draw_parts(    i, f, c, x, y, k) {
	for (i = 0; i < NP; i++) {
		x = int(PXs[i]); y = int(PYs[i]); k = PK[i]
		f = PL[i] / PM[i]
		if (k == 4) { put(x, y, C["sak"]); put(x + 1, y, C["sak2"]); continue }
		if (k == 5) { put(x, y, C["snowr"]); continue }
		if (k == 6) { if (int(PL[i] / 150) % 3) put(x, y, (int(PL[i] / 60) % 2) ? C["gold"] : C["green"]); continue }
		c = FW[PF[i], f > .6 ? 0 : f > .3 ? 1 : 2]
		if (k == 3) {
			put(x, y, FW[5, 0]); put(x - 1, y, c); put(x + 1, y, c); put(x, y - 1, c); put(x, y + 1, c)
			continue
		}
		put(x, y, c)
		if (k == 7 && f > .4) { put(x + 1, y, c); put(x, y + 1, c); put(x + 1, y + 1, c) }
		if (k == 1) put(x, y + 1, FW[5, 0])
	}
}

# ---------- commands ----------
$1 == "F" {
	if ($3 + 0 == 2 && PST == 1 && $4 + 0 < PT) { DROPY = jumpy(); DROPT = $2 + 0 }
	T = $2 + 0; PST = $3 + 0; PT = $4 + 0; HURT = $5 + 0; D = $6 + 0; GL = $7 + 0
	COMBO = $8 + 0; SCORE = $9 + 0; FEV = $10 + 0; FEVG = $11 + 0; MODE = $12 + 0
	DIST = $13 + 0; PROG = $14 + 0; SHIELD = $15 + 0; AURA = $16 + 0; INV = $17; RT = $18 + 0; if (!RT) RT = T
	dt = T - LASTT; if (dt < 0 || dt > 80) dt = 33
	LASTT = T
	frame()
	print "k\n" > "/dev/stdout"; fflush("/dev/stdout")
	next
}
$1 == "O" { OT[NO] = $2 + 0; OY[NO] = $3 + 0; OV[NO] = 0; NO++; next }
$1 == "V" { OV[$2 + 0] = $3 + 0; next }
$1 == "I" { IT[NI] = $2 + 0; IK[NI] = $3 + 0; NI++; next }
$1 == "G" { IG[$2 + 0] = ($3 + 0) ? "got" : "pass"; if ($3 + 0) got_item($2 + 0); next }
$1 == "LC" { reset_level(); next }
$1 == "S0" { S0 = (W - PX - $5) / $2; RAMP = $3 + 0; LEN = $4 + 0; LEAD = $5 + 0; AIR = $6 + 0; BEAT = $7 + 0; OFFS = $8 + 0; next }
$1 == "FIN" { FIN = $2 + 0; RENFREE = $3 + 0; next }
$1 == "D0" { DS = $2 + 0; next }
$1 == "TH" { if ($2 + 0 != TH) { OTH = TH; TH = $2 + 0; WIPET = T; if ($3 == "now") OTH = TH }; next }
$1 == "H" { hit($2 + 0, $3 + 0); next }
$1 == "M" { OJ[$2 + 0] = "M"; popup("MISS", C["red"]); SHK = T + 220; next }
$1 == "MB" { OJ[$2 + 0] = "B"; popup("BLOCKED!", C["cyan"]); burst(PX, GYL - 11, 2, 16, 0); next }
$1 == "FW" { firework($2 + 0, $3 + 0, $4 + 0); next }
$1 == "SHOT" { shot(-1, PX + 50 + rand() * 40, H * .2 + rand() * H * .15, int(rand() * NFAM)); next }
$1 == "BOMB" { bomb(); next }
$1 == "BIG" { BIGS = $0; sub(/^[^ ]+ [^ ]+ [^ ]+ /, "", BIGS); BIGC = C[$2]; BIGT = T; BIGD = $3 + 0; BIGSUB = ""; next }
$1 == "SUB" { BIGSUB = $0; sub(/^[^ ]+ [^ ]+ ([0-9]+ )?/, "", BIGSUB); BIGSC = C[$2]; next }
$1 == "POP" { s = $0; sub(/^[^ ]+ [^ ]+ /, "", s); popup(s, C[$2]); next }
$1 == "SHK" { SHK = T + $2; next }
$1 == "FLS" { FLS = T + $2; next }
$1 == "DARK" { DARKT = T + $2; next }
$1 == "SPOT" { SPOT = $0; sub(/^SPOT /, "", SPOT); if (SPOT == "off") SPOT = ""; next }
$1 == "CUT" { CUT = $2 + 0; CUTL = $3; CUTR = $4; CUTM = $5; next }
$1 == "BOSS" { if ($3 + 0 < BOSSHP && BOSSHP > 0) BOSSF = T + 150; if ($3 + 0 <= 0 && BOSSHP > 0) { BOSSDT = T; bomb() }; BOSSN = $2; BOSSHP = $3 + 0; BOSSNM = $0; sub(/^[^ ]+ [^ ]+ [^ ]+ ?/, "", BOSSNM); if (BOSSN == "off") BOSSN = ""; next }
$1 == "GATE" { GATET = $2 + 0; next }
$1 == "X" { OJ[$2 + 0] = "X"; next }
$1 == "SAYD" { SAYD = $2 + 0; next }
$1 == "SAY" { SAYN = $2; SAYC = C[$3]; SAYT = $0; sub(/^[^ ]+ [^ ]+ [^ ]+ ?/, "", SAYT); next }
$1 == "UC" { NU = 0; next }
$1 == "U" { UL[NU++] = $0; next }
$1 == "Z" { split("", prev); next }
$1 == "Q" { exit }

function hit(k, q,    i) {
	OJ[k] = "H"
	popup(q == 3 ? "PERFECT" : q == 2 ? "GREAT" : "GOOD", q == 3 ? C["gold"] : q == 2 ? C["cyan"] : C["green"])
	if (OY[k] == 2) shot(k, 0, 0, int(rand() * NFAM))
	else for (i = 0; i < 6; i++) part(PX + rand() * 8 - 4, GYL - 4, (rand() - .5) * .06, -rand() * .05, 300, q == 3 ? 1 : 2, 0)
	if (BOSSN != "" && BOSSHP > 0 && q >= 2) shot(-2, 0, 0, int(rand() * NFAM))
}
function got_item(i,    k) {
	k = IK[i]
	burst(PX, GYL - 14 - jumpy(), k == 4 ? 7 : (k == 0 || k == 2) ? 1 : k == 6 ? 2 : 0, 18, 0)
	if (k == 4) { DARKT = T + 1800; SHK = T + 300 }
}
function bomb(    i) {
	FLS = T + 160; SHK = T + 400
	for (i = 0; i < 4; i++) burst(PX + 30 + rand() * (W - PX - 40), H * .15 + rand() * H * .5, int(rand() * NFAM), 36, 1)
}
function firework(x, y, big) {
	if (x < 0) x = W * .3 + rand() * W * .65
	if (y < 0) y = H * .1 + rand() * H * .3
	rocket(x + (rand() - .5) * 20, GYL, x, y, int(rand() * NFAM), big ? 46 : 30, 450 + rand() * 250)
}
function popup(s, c) { TPS[NTP % 6] = s; TPC[NTP % 6] = c; TPT[NTP % 6] = T; NTP++ }
function jumpy(    p) {
	if (PST != 1) return 0
	p = PT / AIR
	if (p >= 1) return 0
	return int(30 * 4 * p * (1 - p))
}

# where obstacle k is: OPX center x, OPY top y, OPH height, OPN sprite
function ob_pos(k,    t, typ, v, d, s) {
	t = OT[k]; typ = OY[k]; v = OV[k]
	OPX = int(PX + LEAD + wd(t) - CAM)
	d = t - T
	if (typ == 0) {
		if (v == 0) { OPN = "barrel"; OPY = GYL - 12 }
		else if (v == 1) { OPN = "taiko"; OPY = GYL - 14 }
		else { OPN = (int(T / 70) % 2) ? "wheel0" : "wheel1"; OPY = GYL - 13; if (d > 0) OPX += int(d * .03) }
	} else if (typ == 1) {
		OPN = v == 0 ? "banner" : v == 1 ? "rope" : "koi"
	} else {
		OPN = v == 0 ? ((int(T / 200 + k) % 5 == 0) ? "ghost1" : "ghost0") : v == 1 ? "umbrella" : "kitsune"
	}
	OPH = SH[OPN]; OPW = SW[OPN]
	# slide things all hang with their bottom at the same line, just over a sliding Hana
	if (typ == 1) OPY = GYL - 15 - OPH
	# shoot things all float in the sky, above Hana's head
	if (typ == 2) OPY = GYL - 32 - OPH + int(sin(T / 160 + k))
	if (OJ[k] == "M" && typ == 2 && d < 0) OPY += int(-d / 20)
}

# where pickup i is: IPX center x, IPY top y, IPN sprite
function item_pos(i,    k) {
	k = IK[i]
	IPN = k == 0 ? "koban" : k == 1 ? "omamori" : k == 2 ? "star" : k == 3 ? "daruma" : k == 4 ? "curse" : k == 5 ? "bomb" : "spirit"
	IPX = int(PX + wd(IT[i]) - CAM)
	IPY = (k == 0 || k == 2 || k == 5) ? GYL - 44 : GYL - SH[IPN] - 1
	IPY += int(2 * sin(T / 170 + i))
}

# ---------- one frame ----------
function frame(    o1, o2, o3, o4, x, y, a, b, c, tx, top, v, lit, i, k, th, bx, base, ph, sky0) {
	CAM = cam_at(T)
	o1 = int(CAM * .06); o2 = int(CAM * .16); o3 = int(CAM * .42); o4 = int(CAM * 1.25)
	ph = 99
	if (BEAT > 0 && T >= OFFS) ph = int(((T - OFFS) * 1000 % BEAT) * 100 / BEAT)
	# the new place sweeps in from the right
	bx = W - int((T - WIPET) * W / 700)
	if (bx < 0) bx = -1

	for (x = 0; x < W; x++) {
		th = (x > bx) ? TH : OTH
		sky0 = FEV > 0 ? 64 : th * 16
		tx = ((x + o3) % P + P) % P
		a = MT1[((x + o1) % P + P) % P]; b = MT2[((x + o2) % P + P) % P]; c = TOPC[th, tx]
		# the roof Hibi runs on
		rx = int(x + CAM) % 12; if (rx < 0) rx += 12
		buf[GYL * W + x] = th == 3 ? C["snowr"] : C["ridge2"]
		buf[(GYL + 1) * W + x] = th == 3 ? C["snowr2"] : C["ridge"]
		buf[(GYL + 2) * W + x] = C["eave"]
		for (y = GYL + 3; y < H; y++) {
			ly = (y - GYL - 3) % 4
			buf[y * W + x] = (ly == 3) ? C["seam"] : (rx == (ly == 1 ? 6 : 0)) ? C["seam"] : (ly == 0) ? C["tile2"] : C["tile"]
		}
		base = th * 1000000 + tx * 256
		for (y = c; y < GYL; y++) {
			v = LAY[base + y]
			if (v >= 3000) v = (v - 3000 < GL + 20) ? C["langlow"] : C["lanoff"]
			else if (v >= 2000) v = (v - 2000 < GL + 20) ? C["lanon"] : C["lanoff"]
			else if (v >= 1000) { v -= 1000; v = (int(v / 2) < GL) ? (v % 2 ? C["lit"] : C["lit2"]) : WNC[th] }
			else if (v < 0) v = (y >= b) ? HLC[th] : (y >= a) ? MTC[th] : SKY[sky0 + SKYR[y]]
			buf[y * W + x] = v
		}
		top = c
		if (b < top) { for (y = b; y < top; y++) buf[y * W + x] = HLC[th]; top = b }
		if (a < top) {
			for (y = a; y < top; y++) buf[y * W + x] = (th == 3 && y < a + 2) ? C["snowcap"] : MTC[th]
			top = a
		}
		for (y = 0; y < top; y++) buf[y * W + x] = SKY[sky0 + SKYR[y]]
		SKYTOP[x] = top; COLTH[x] = th
		# an aurora over the Frost Shrine
		if (th == 3 && FEV <= 0) {
			y = int(H * .1 + 4 * sin(x / 13 + T / 900) + 2 * sin(x / 5 + T / 400))
			for (k = 0; k < 3; k++) if (y + k < top && (x + k + int(T / 200)) % 5) buf[(y + k) * W + x] = k == 1 ? C["aur1"] : C["aur2"]
		}
	}
	# stars, moon or sun
	for (i = 0; i < NST; i++) {
		x = STX[i]; y = STY[i]
		if (y < SKYTOP[x] && STARS[COLTH[x]]) buf[y * W + x] = (i % 3) ? C["star2"] : C["star"]
	}
	moon(MOONK[COLTH[MX]])

	if (FIN) draw_shrine()

	if (GATET) draw_gate()
	# obstacles
	while (OH < NO && PX + LEAD + wd(OT[OH]) - CAM < -40) OH++
	for (k = OH; k < NO; k++) {
		if (PX + LEAD + wd(OT[k]) - CAM > W + 40) break
		if (OJ[k] == "X") continue
		ob_pos(k)
		if (OPN ~ /wheel/ && rand() < .25) part(OPX + 6, OPY + 2 + rand() * 6, .02, -.01, 200, 6, 2)
		if (OPN == "kitsune" && rand() < .2) part(OPX - 6 + rand() * 12, OPY + OPH, 0, -.02, 300, 2, 2)
		# strings show that slide things hang from above
		if (OY[k] == 1) for (y = OPY - 1; y >= 0; y--) { put(OPX - int(OPW / 2) + 2, y, C["dim"]); put(OPX - int(OPW / 2) + OPW - 3, y, C["dim"]) }
		spr(OPN, OPX - int(OPW / 2), OPY, OY[k] == 2 && OV[k] == 0, "", 1)
		icon(OPX, OPY - 7, OY[k], OT[k], k)
	}
	# pickups
	for (i = 0; i < NI; i++) {
		if (IG[i] == "got") continue
		item_pos(i)
		if (IPX < -20 || IPX > W + 20) continue
		spr(IPN, IPX - int(SW[IPN] / 2), IPY, 0, "", 1)
		if (IK[i] != 4 && int(T / 90 + i) % 6 == 0) put(IPX + 5, IPY - 1, C["white"])
	}

	if (BOSSN != "" && !CUT) draw_boss()
	if (!CUT) draw_player()
	if (!CUT || CUTL == "kuro") draw_shadow()
	if (CUT) draw_cut()
	step_parts(dt)
	draw_parts()

	if (T < DARKT) dim_all()
	if (MODE == 0 || MODE == 2 || MODE == 3) { hud(); boss_bar() }
	# a high jump goes in front of the score, not behind it
	if (!CUT && PLY < 24) draw_player()
	draw_text_fx()
	shots()
	if (SPOT != "") spotlight()
	if (CUT && SAYT != "") dialog()
	overlay()
	output()
}

function moon(kind,    y, x, dd, c1, c2, r, mx, my) {
	if (kind == 0) return
	mx = MX; my = MY; r = MR
	if (kind == 2) { my = int(H * .3); r = MR + 3 }
	if (kind == 3) r = MR + 2
	c1 = kind == 2 ? C["sun2"] : kind == 3 ? C["pmoon"] : C["moon"]
	c2 = kind == 2 ? C["sun"] : kind == 3 ? C["pmoon2"] : C["moon2"]
	for (y = my - r; y <= my + r; y++) for (x = mx - r; x <= mx + r; x++) {
		dd = (x - mx) ^ 2 + (y - my) ^ 2
		if (dd <= r * r && x >= 0 && x < W && y >= 0 && y < SKYTOP[x])
			buf[y * W + x] = (kind == 2) ? ((y - my) % 3 == 0 && y > my ? c2 : c1) : (dd > (r - 1.5) ^ 2 || (x - mx + 2) ^ 2 + (y - my + 1) ^ 2 * 4 < 6) ? c2 : c1
	}
}

# a colored arrow over each obstacle that says which key to press
function icon(x, y, typ, t, k,    c, d, rows, n, r, a, ch) {
	if (OJ[k] != "" || CUT) return
	d = t - T
	c = typ == 0 ? C["cyan"] : typ == 1 ? C["green"] : C["gold"]
	if (d < 300 && int(T / 60) % 2) c = C["white"]
	if (typ == 0) n = split("...#...|..###..|.#####.|#######|..###..|..###..|..###..", rows, "|")
	else if (typ == 1) n = split("..###..|..###..|..###..|#######|.#####.|..###..|...#...", rows, "|")
	else n = split("...#...|...##..|######.|#######|######.|...##..|...#...", rows, "|")
	x -= 3; y -= 4
	# outline first, then the arrow
	for (r = 0; r < n; r++) for (a = 0; a < 7; a++) if (substr(rows[r + 1], a + 1, 1) == "#") {
		put(x + a - 1, y + r, C["outline"]); put(x + a + 1, y + r, C["outline"])
		put(x + a, y + r - 1, C["outline"]); put(x + a, y + r + 1, C["outline"])
	}
	for (r = 0; r < n; r++) for (a = 0; a < 7; a++) if (substr(rows[r + 1], a + 1, 1) == "#") put(x + a, y + r, c)
}

function draw_player(    name, x, y, f, i, a, cx, cy) {
	x = PX - 8; y = GYL - 22
	if (MODE == 2) name = "hurt"
	else if (FIN && T > FIN + 1300) name = "cheer"
	else if (PST == 1 && PT < AIR) { name = "jump"; y -= jumpy() }
	else if (PST == 2 && PT < AIR) {
		name = "slide"; x = PX - 11; y = GYL - 12
		# coming down from a jump: a quick fall first
		if (DROPT && T - DROPT < 90) { name = "jump"; x = PX - 8; y = GYL - 22 - int(DROPY * (1 - (T - DROPT) / 90)) }
		if (int(T / 40) % 4 == 0) part(PX - 10, GYL - 1, -.03 - rand() * .03, -rand() * .02, 250, 5, 2)
	} else if (HURT > 0) name = "hurt"
	else {
		f = int(T / 75) % 4
		name = f == 0 ? "run0" : f == 2 ? "run2" : "run1"
		if (f % 2) y--
		if (FIN && T > FIN + 600) name = "run1"
	}
	# the spirit power: a blue glow and a trail
	if (AURA > 0) {
		sprc(name, x - 1, y, 0, C["wisp"]); sprc(name, x + 1, y, 0, C["wisp"]); sprc(name, x, y - 1, 0, C["wisp2"])
		if (rand() < .2) part(PX - 6, y + 4 + rand() * 14, -.04, 0, 260, 2, 2)
	}
	PLY = y
	if (!(HURT > 0 && int(T / 50) % 2 && MODE != 2)) spr(name, x, y, 0, "", 1)
	# the shield bubble
	if (SHIELD) {
		cx = PX; cy = y + 11
		for (i = 0; i < 24; i++) {
			if ((i + int(T / 60)) % 3 == 0) continue
			a = i * 6.2832 / 24
			put(int(cx + cos(a) * 14), int(cy + sin(a) * 13), (i % 2) ? C["cyan"] : C["white"])
		}
	}
}

function draw_shrine(    sx, top, y, x, hgt, w) {
	sx = int(PX + 56 + cam_at(FIN + 100000) - CAM)
	if (sx > W + 40) return
	hgt = int(H * .42); top = GYL - hgt; w = 26
	for (y = top + 4; y < GYL; y++) for (x = 0; x < 3; x++) { put(sx - w / 2 + x, y, x == 2 ? C["torii2"] : C["torii"]); put(sx + w / 2 - 2 + x, y, x == 2 ? C["torii2"] : C["torii"]) }
	for (x = sx - w / 2 - 5; x <= sx + w / 2 + 5; x++) { put(x, top, C["outline"]); put(x, top + 1, C["torii"]); put(x, top + 2, C["torii"]); put(x, top + 3, C["torii2"]) }
	put(sx - w / 2 - 6, top - 1, C["torii"]); put(sx + w / 2 + 6, top - 1, C["torii"])
	for (x = sx - w / 2 - 1; x <= sx + w / 2 + 1; x++) { put(x, top + 8, C["torii"]); put(x, top + 9, C["torii2"]) }
	if (RENFREE) { spr("ren", sx - 2, GYL - 17 - (T > FIN + 1300 && int(T / 180) % 2 ? 2 : 0), 0, "hana", 1); return }
	# not rescued yet: Ren is locked in a shadow cage hanging from the gate
	spr("ren", sx - 2, GYL - 19, 0, "hana", 1)
	cage(sx - 5, GYL - 24, 18, 23, top + 10)
}
function cage(x0, y0, w, h, from,    x, y, c) {
	c = (int(T / 300) % 2) ? C["lav"] : C["fw8a"]
	for (y = from; y < y0 - 2; y++) if (y % 3) put(x0 + int(w / 2), y, C["dim"])
	for (x = x0; x <= x0 + w; x += 3) for (y = y0; y <= y0 + h; y++) put(x, y, c)
	rect(x0 - 1, y0 - 2, w + 3, 2, C["dark"]); rect(x0 - 1, y0 + h, w + 3, 2, C["dark"])
	rect(x0, y0 - 1, w + 1, 1, c); rect(x0, y0 + h, w + 1, 1, c)
	# a lock and a pair of red eyes on it
	rect(x0 + int(w / 2) - 1, y0 + int(h / 2), 3, 3, C["gold"])
	if (int(T / 900) % 4 != 0) { put(x0 + w - 3, y0 + 2, C["red"]); put(x0 + w - 1, y0 + 2, C["red"]) }
}

function draw_shadow(    xe, y, x, b, e, i, ex, ey, n, big) {
	if (MODE == 1 && D <= 0 && !CUT) return
	if (MODE == 2) DS += (170 - DS) * .12
	else DS += (D - DS) * .15
	xe = (PX - 4) * DS / 100 - 10
	if (xe < -6) return
	for (y = 0; y < H; y++) {
		b = int(xe + 3 * sin(y / 5 + T / 180) + 2 * sin(y / 2.3 - T / 97))
		if (b >= W) b = W - 1
		for (x = 0; x <= b; x++) {
			e = b - x
			buf[y * W + x] = e == 0 ? C["shedge2"] : e < 2 ? C["shedge"] : ((x * 7 + y * 13 + int(T / 60)) % 23 == 0) ? C["sh1"] : C["sh0"]
		}
	}
	big = CUT ? 2 : 1
	n = DS > 60 ? 5 : 3
	for (i = 0; i < n; i++) {
		ex = int(xe - 5 * big - (i * 37 % 13)); ey = int(H * (.2 + i * .15) + 2 * sin(T / 300 + i))
		if (ex < 1) continue
		if ((int(T / 70) + i * 9) % 50 < 2) { rect(ex, ey, big, 1, C["eye"]); rect(ex + 3 * big, ey, big, 1, C["eye"]); continue }
		rect(ex, ey, 2 * big, 2 * big, C["eye"]); put(ex + 1, ey, C["eyew"])
		rect(ex + 3 * big, ey, 2 * big, 2 * big, C["eye"]); put(ex + 3 * big + 1, ey, C["eyew"])
	}
	if (DS > 55) {
		ey = int(H * .55)
		for (x = int(xe - 14 * big); x < xe - 1; x++) {
			put(x, ey, C["sh0"])
			if (x % 3 == 0) { put(x, ey - 1, C["teeth"]); put(x + 1, ey + 1, C["teeth"]) }
		}
	}
	if (DS > 70 && int(T / 150) % 2 && MODE == 0) txt(int(xe) + 6, int(H * .3), "RUN!", C["red"], 1)
}

# a spirit boss floats at the top right. BOSSHP goes from 1000 to 0
function draw_boss(    z, x, y, w, bx, by, a, f, nm) {
	a = T - BOSSDT
	if (BOSSHP <= 0 && a > 900) return
	z = 2
	BOSSX = int(W * .84); BOSSY = int(H * .56) + int(4 * sin(T / 400))
	if (BOSSHP <= 0) BOSSY += int(a * a / 6000)
	if (!(BOSSHP <= 0 && int(T / 60) % 2) && !(T < BOSSF && int(T / 40) % 2)) {
		if (BOSSN == "kuro") {
			for (y = -12 * z; y <= 12 * z; y++) for (x = -16 * z; x <= 16 * z; x++)
				if ((x * x) / (256 * z * z) + (y * y) / (144 * z * z) < 1 + .15 * sin(x / 3 + T / 150)) put(BOSSX + x, BOSSY + y, ((x + y + int(T / 80)) % 11) ? C["sh0"] : C["sh1"])
			rect(BOSSX - 8 * z, BOSSY - 2 * z, 3 * z, 2 * z, C["eye"]); rect(BOSSX + 5 * z, BOSSY - 2 * z, 3 * z, 2 * z, C["eye"])
			for (x = -6 * z; x < 6 * z; x++) if (x % 3 == 0) put(BOSSX + x, BOSSY + 4 * z, C["teeth"])
		} else spr(BOSSN, BOSSX - SW[BOSSN] * z / 2, BOSSY - SH[BOSSN] * z / 2, 1, "", z)
	}
	if (BOSSHP > 0 && rand() < .1) part(BOSSX + (rand() - .5) * 20, BOSSY + 10, 0, .02, 500, 7, 2)
}
# the boss name and its light bar, under the distance on the right
function boss_bar(    nm, w, bx, by, f) {
	if (BOSSN == "" || BOSSHP <= 0 || CUT) return
	nm = BOSSNM; w = int(W * .32); bx = W - w - 6; by = 37
	txt(W - tw(nm, 1) - 6, 27, nm, C["red"], 1)
	rect(bx - 1, by - 1, w + 2, 4, C["dark"])
	f = int(BOSSHP * w / 1000)
	rect(bx + w - f, by, f, 2, T < BOSSF ? C["white"] : C["red"])
}

# a story scene: the characters stand on the roof, twice as big
function draw_cut(    z, y, x, b) {
	z = H >= 80 ? 2 : 1
	y = GYL - 22 * z
	x = int(W * .3) - 8 * z
	if (CUTL == "hana") spr("run1", x, y, 0, "", z)
	else if (CUTL == "hanacheer") spr("cheer", x, y, 0, "", z)
	else if (CUTL == "hanahurt") spr("hurt", x, y, 0, "", z)
	x = int(W * .64)
	if (CUTR == "ren") spr("ren", x - 6 * z, GYL - 17 * z, 1, "hana", z)
	else if (CUTR == "cat") cat(x, GYL, z)
	else if (CUTR ~ /^big:/) { b = substr(CUTR, 5); spr(b, x - SW[b] * z * 3 / 4, GYL - SH[b] * z * 3 / 2 - 6 + int(3 * sin(T / 300)), 1, "", int(z * 3 / 2)) }
	else if (CUTR == "hana") spr("run1", x - 8 * z, y, 1, "", z)
	# Hibi, the firework spirit, floats in the middle
	if (CUTM == "hibi") {
		x = int(W * .47); y = GYL - 30 * z + int(3 * sin(T / 250))
		spr("spirit", x, y, 0, "", z)
		if (rand() < .3) part(x + 4 * z, y + 10 * z, (rand() - .5) * .02, .01, 400, 1, 2)
	}
}
# what is left of the shadow at the end: a small black cat
function cat(x, y, z,    c) {
	c = C["sh0"]
	rect(x - 5 * z, y - 6 * z, 10 * z, 5 * z, c); rect(x - 7 * z, y - 10 * z, 6 * z, 6 * z, c)
	rect(x - 7 * z, y - 11 * z, z, z, c); rect(x - 3 * z, y - 11 * z, z, z, c)
	rect(x - 6 * z, y - 8 * z, z, z, C["gold"]); rect(x - 4 * z, y - 8 * z, z, z, C["gold"])
	rect(x + 5 * z, y - 7 * z, z, z, c); rect(x + 6 * z, y - 9 * z, z, 2 * z, c)
	rect(x - 4 * z, y - z, z, z, c); rect(x + 3 * z, y - z, z, z, c)
}

function dialog(    bw, bh, bx, by, n, ln, i, nm) {
	bw = W - 8
	if (bw > 220) bw = 220
	bh = 40
	bx = int((W - bw) / 2); by = 18
	box(bx, by, bw, bh)
	if (SAYN != "-") {
		nm = SAYN; gsub(/_/, " ", nm)
		box(bx + 3, by + bh - 3, tw(nm, 1) + 8, 10)
		txt(bx + 7, by + bh - 1, nm, SAYC, 1)
	}
	n = split(SAYT, ln, "|")
	for (i = 1; i <= n && i <= 3; i++) txt(bx + 6, by + 5 + (i - 1) * 8, ln[i], SAYN == "-" ? C["lav"] : C["white"], 1)
	# when the line is all there, show which key goes on
	if (SAYD && int(RT / 400) % 2 == 0) txt(bx + bw - tw("SPACE >", 1) - 5, by + bh - 9, "SPACE >", C["gold"], 1)
}

function draw_text_fx(    i, a, s, y, z, w) {
	for (i = 0; i < 6 && i < NTP; i++) {
		a = T - TPT[i]
		if (a < 0 || a > 600) continue
		s = TPS[i]
		y = GYL - 32 - int(a / 45) - jumpy()
		if (a < 60) y += 2
		txt(PX + 12, y, s, a > 450 ? C["dim"] : TPC[i], 1)
	}
	if (T - BIGT < BIGD && T >= BIGT) {
		a = T - BIGT
		z = W >= 150 ? 3 : 2
		if (a < 80) z++
		w = tw(BIGS, z)
		while (w > W - 4 && z > 1) { z--; w = tw(BIGS, z) }
		txt(int((W - w) / 2), int(H * .3) - z * 3, BIGS, BIGC, z)
		if (BIGSUB != "") txt(int((W - tw(BIGSUB, 1)) / 2), int(H * .3) - z * 3 - 11, BIGSUB, BIGSC, 1)
	}
}

function hud(    s, x, y, w, f, i, t, k, nm) {
	y = 11
	s = sprintf("%07d", SCORE)
	txt(3, y, s, C["white"], 1)
	if (COMBO >= 2) txt(3, y + 9, "x" COMBO, COMBO >= 50 ? C["gold"] : C["pink"], 1)
	w = 41; x = 3; y += 19
	rect(x, y, w + 2, 4, C["dark"])
	if (FEV > 0) {
		f = int(FEV * w / 8000)
		for (i = 0; i < f; i++) { put(x + 1 + i, y + 1, FW[(i + int(T / 50)) % NFAM, 0]); put(x + 1 + i, y + 2, FW[(i + int(T / 50)) % NFAM, 1]) }
		if (int(T / 120) % 2) txt(x + w + 5, y - 2, "FEVER", C["gold"], 1)
	} else rect(x + 1, y + 1, int(FEVG * w / 100), 2, C["gold"])
	if (AURA > 0 && int(T / 150) % 2) txt(52, y - 2, "SPIRIT RUN", C["cyan"], 1)
	# how far to the shrine
	w = int(W * .32); x = W - w - 6; y = 13
	rect(x, y, w, 1, C["dim"])
	f = int(PROG * w / 1000)
	rect(x, y, f, 1, C["pink"])
	for (i = -2; i <= 2; i++) put(x + w + i, y - 3, C["torii"])
	put(x + w - 1, y - 2, C["torii"]); put(x + w + 1, y - 2, C["torii"]); put(x + w - 1, y - 1, C["torii"]); put(x + w + 1, y - 1, C["torii"]); put(x + w - 1, y, C["torii"]); put(x + w + 1, y, C["torii"])
	put(x + f, y - 1, C["pink"]); put(x + f, y - 2, C["hair"]); put(x + f - 1, y - 1, C["skin"]); put(x + f + 1, y - 1, C["pink"])
	t = DIST "M"
	txt(x + w - tw(t, 1) - 4, y + 3, t, C["dim"], 1)
}

# freeze-frame help: a spotlight on something, with a box that says what it is
# SPOT <o|i|s|slot> <index> <title|line|line>
function spotlight(    f, what, idx, cx, cy, r, x, y, i, bw, bh, bx, by, dx, dy, a, s, k, maxc, side, placed) {
	split(SPOT, f, " ")
	what = f[1]; idx = f[2] + 0
	s = SPOT; sub(/^[^ ]+ [^ ]+ /, "", s)
	if (what == "o") { ob_pos(idx); cx = OPX; cy = OPY + int(OPH / 2); r = 16 }
	else if (what == "i") { item_pos(idx); cx = IPX; cy = IPY + 4; r = 12 }
	else if (what == "s") { cx = int((PX - 4) * DS / 100 - 14); if (cx < 6) cx = 6; cy = int(H * .45); r = 18 }
	else { cx = PX + 18 + idx * 16 + 7; cy = SLOTY + 6; r = 12 }
	for (y = 0; y < H; y++) for (x = 0; x < W; x++) {
		dx = x - cx; dy = y - cy
		k = y * W + x
		if (dx * dx + dy * dy > r * r && buf[k] < 600) buf[k] += 600
	}
	for (i = 0; i < 36; i++) {
		a = i * 6.2832 / 36 + RT / 400
		if (i % 3) put(int(cx + cos(a) * (r + 1)), int(cy + sin(a) * (r + 1)), C["gold"])
	}
	# above the target, else below, else beside it
	maxc = int((W - 16) / 6); if (maxc > 34) maxc = 34
	spot_wrap(s, maxc)
	bw = SLW + 12; bh = SLN * 9 + 16
	placed = 0
	if (cy - r - 4 - bh >= 2) by = cy - r - 4 - bh
	else if (cy + r + 4 + bh <= H - 2) by = cy + r + 4
	else if ((cx > W / 2 ? cx : W - cx) - r - 6 < 130) {
		# no room anywhere: use the top or bottom, away from the target
		by = (cy > H / 2) ? 2 : H - 2 - bh
	} else {
		side = (cx > W / 2) ? cx - r - 6 : W - cx - r - 6
		spot_wrap(s, int((side - 14) / 6))
		bw = SLW + 12; bh = SLN * 9 + 16
		bx = (cx > W / 2) ? cx - r - 6 - bw : cx + r + 6
		by = cy - int(bh / 2)
		placed = 1
	}
	if (!placed) bx = cx - int(bw / 2)
	if (bx + bw > W - 2) bx = W - 2 - bw
	if (bx < 2) bx = 2
	if (by + bh > H - 2) by = H - 2 - bh
	if (by < 2) by = 2
	box(bx, by, bw, bh)
	for (i = 1; i <= SLN; i++) txt(bx + 6, by + 5 + (i - 1) * 9, SL[i], SLG[i] ? C["gold"] : C["white"], 1)
	if (int(RT / 400) % 2 == 0) txt(bx + bw - tw("SPACE >", 1) - 5, by + bh - 9, "SPACE >", C["gold"], 1)
}
# fit help text into lines of at most maxc letters: SL[1..SLN], SLW is the widest
function spot_wrap(s, maxc,    ln, nl, i, w, nw, k, line) {
	if (maxc < 8) maxc = 8
	SLN = 0; SLW = 0
	nl = split(s, ln, "|")
	for (i = 1; i <= nl; i++) {
		nw = split(ln[i], w, " "); line = ""
		for (k = 1; k <= nw; k++) {
			if (line != "" && length(line) + 1 + length(w[k]) > maxc) { SL[++SLN] = line; SLG[SLN] = i == 1; line = w[k] }
			else line = line (line == "" ? "" : " ") w[k]
		}
		if (line != "") { SL[++SLN] = line; SLG[SLN] = i == 1 }
	}
	for (i = 1; i <= SLN; i++) if (tw(SL[i], 1) > SLW) SLW = tw(SL[i], 1)
}

# menus and messages from bash: "U t x y z color text", "U box x y w h", "U dim", "U spr ..."
function overlay(    i, f, x, y, z, s, c) {
	for (i = 0; i < NU; i++) {
		split(UL[i], f, " ")
		if (f[2] == "box") { box(f[3] + 0, f[4] + 0, f[5] + 0, f[6] + 0); continue }
		if (f[2] == "dim") { if (f[6] != "") dim_out(f[3], f[4], f[5], f[6]); else dim_all(); continue }
		if (f[2] == "rect") { rect(f[3] + 0, f[4] + 0, f[5] + 0, f[6] + 0, C[f[7]]); continue }
		if (f[2] == "frame") { frame_box(f[3] + 0, f[4] + 0, f[5] + 0, f[6] + 0, C[f[7]]); continue }
		if (f[2] == "lan") { biglan(f[3] + 0, f[4] + 0, f[5] + 0, f[6], f[7] + 0); continue }
		if (f[2] == "spr") { spr(f[3], f[4] + 0, f[5] + 0, f[6] + 0, f[7], f[8] + 0); continue }
		z = f[5] + 0
		s = UL[i]; sub(/^U t [^ ]+ [^ ]+ [^ ]+ [^ ]+ ?/, "", s)
		while (z > 1 && tw(s, z) > W - 4) z--
		x = f[3]
		if (x == "c") x = int((W - tw(s, z)) / 2)
		else if (x ~ /^r/) x = W - tw(s, z) - substr(x, 2)
		y = f[4]
		if (y ~ /%$/) y = int(H * substr(y, 1, length(y) - 1) / 100)
		c = f[6] == "grad" ? "grad" : C[f[6]]
		txt(x + 0, y + 0, s, c, z)
	}
}
# dim everything outside one rectangle (keeps the HUD readable)
function dim_out(x0, y0, x1, y1,    x, y, k) {
	for (y = 0; y < H; y++) for (x = 0; x < W; x++)
		if (x >= x1 || y >= y1 || x < x0 || y < y0) { k = y * W + x; if (buf[k] < 600) buf[k] += 600 }
}
function frame_box(x, y, w, h, c) {
	rect(x, y, w, 1, c); rect(x, y + h - 1, w, 1, c); rect(x, y, 1, h, c); rect(x + w - 1, y, 1, h, c)
}
# a big paper lantern for the puzzles, 6z wide and 9z tall
function biglan(x, y, z, c, on,    cc, c2, k) {
	cc = on ? C[c] : C["lanoff"]; c2 = on ? C["langlow"] : C["dark"]
	if (on) frame_box(x - 2, y + 2 * z - 2, 6 * z + 4, 5 * z + 4, C["langlow"])
	rect(x + 2 * z, y, 2 * z, z, C["outline"])
	rect(x + z, y + z, 4 * z, z, C["outline"])
	rect(x, y + 2 * z, 6 * z, 5 * z, cc)
	put(x, y + 2 * z, C["outline"]); put(x + 6 * z - 1, y + 2 * z, C["outline"])
	put(x, y + 7 * z - 1, C["outline"]); put(x + 6 * z - 1, y + 7 * z - 1, C["outline"])
	for (k = 1; k <= 2; k++) rect(x + 1, y + 2 * z + int(k * 5 * z / 3), 6 * z - 2, 1, on ? C["lit2"] : C["outline"])
	if (on) rect(x + 2 * z, y + 3 * z, 2 * z, 3 * z, c2)
	rect(x + z, y + 7 * z, 4 * z, z, C["outline"])
	rect(x + 2 * z + int(z / 2), y + 8 * z, z, z, on ? C["gold"] : C["outline"])
}
# darken the picture with a checker pattern, like old consoles did
function dim_all(    k, n) {
	n = W * H
	for (k = 0; k < n; k++) if (buf[k] < 600) buf[k] += 600
}

# print only the cells that changed since the last frame
function output(    r, x, t, b, k, ci, out, need, cf, cb, fo, sx, sy, yt, yb, xx) {
	fo = (T < FLS) ? 300 : 0
	sx = 0; sy = 0
	if (T < SHK) { sx = int(rand() * 3) - 1; sy = int(rand() * 3) - 1 }
	out = E "[?2026h"; cf = -1; cb = -1
	for (r = 0; r < rows; r++) {
		need = 1
		yt = 2 * r + sy; yb = yt + 1
		if (yt < 0) yt = 0; if (yb >= H) yb = H - 1; if (yt >= H) yt = H - 1
		for (x = 0; x < W; x++) {
			xx = x + sx; if (xx < 0) xx = 0; if (xx >= W) xx = W - 1
			t = buf[yt * W + xx]; b = buf[yb * W + xx]
			if (t < 600) t += fo
			if (b < 600) b += fo
			k = t * 1024 + b + 1; ci = r * W + x
			if (prev[ci] == k) { need = 1; continue }
			prev[ci] = k
			if (need) { out = out E "[" (r + 1) ";" (x + 1) "H"; need = 0 }
			if (t != cf) { out = out FG[t]; cf = t }
			if (b != cb) { out = out BG[b]; cb = b }
			out = out "▀"
		}
	}
	printf "%s", out E "[?2026l" > tty
	fflush(tty)
}
