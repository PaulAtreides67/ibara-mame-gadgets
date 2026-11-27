-- tools/mame/gadgets.lua: ibara360's GADGETS as a MAME layout script (mkmame.py puts it after its generated tables
-- into artwork/<set>/<set>.lay). The 16:9 GADGETS of host/xsdk/test101/source/gadgets.c (2026-10-31: brought up from
-- test 80's, work/g97/mamegadgets/REPORT.md; 2026-11-01 from test 96's, work/g102/mamegadgets/REPORT.md: BOMB and
-- BLAST in WEAPON, STATUS three rows, the left column stacked, XTC FULL's counter 12 in) for one player, CONTROLS as
-- text (user 2026-10-26: "omit the joystick gadget, keep the text based controls"; "no 4:3, tate or co-op gadgets"),
-- with bossclock.c's boss timers, for ibara, ibarao (user: "also, make the ibara gadgets work with the ibarao rom") and
-- ibarablk.
--
-- gadgets.c reads game RAM after each emulated vblank (gadgets_frame) and draws quads from its atlas. Here the frame
-- hook (the layout plugin's, once per emulated frame) reads the same RAM through the main CPU's program space, and the
-- view's prepare-items callback builds the same quads, each one an item of the pool (q0..) whose element state is the
-- sprite, whose bounds and colour the item callbacks hand MAME. Coordinates and sizes are gadgets.c's (design pixels
-- of the 1280x720 canvas, the atlas's 720p sprite sizes); the background item's bounds map them into the view.
--
-- Not here (360 host features): the pad's button names and AUTO SHOT (the CONTROLS text and RAPID rows show what the
-- game reads; RAPID shows MANUAL alone: the most shot presses the game read in 60 logic frames since the last
-- death), the red SCORE of the 360's restarts, save states and training runs (a continue's and a game option's red
-- are here), ARRANGE (ibaraarr.xex's own gadgets), the 360's start menu as the run's pilot (here the last START).
--
-- ibarao (MAME's ibarao, 2005/03/22 MASTER VER..) is the program before ibara's '06. 3. 7 ver.: aligning the two
-- programs (arcade-re's RAM images, address literals masked) puts every data address of the gadgets 0x30 higher in
-- ibarao (its code is 0x30 bytes longer before its data), its sine table 0x40, and the boss code bossclock.c models is
-- the same instruction for instruction (the programs differ only at 0C049728, 0C050E60, 0C059CF4, 0C0601C0, 0C07954C
-- and 0C0A3648). boss_find and the boss clocks here gave bossclock.c's values on every frame of MAME runs (the C on the
-- RAM the Lua read): 170000 frames each of ibara, ibarao and Kuro BL never shooting (every boss to its timeout), 110000
-- of ibara shooting.

-- ---- settings: each gadget shown (true) or not (false), as ibara360's M3 GADGETS page ---------------------------
local SHOW = {
	score = true,
	status = true,
	weapon = true,
	special_formations = true, -- ibara's
	xtc = true,                -- Kuro BL's
	xtc_full = true,           -- Kuro BL's XTC FULL (true: the ship, its hitbox and the graze window at the game
	                           -- picture's own scale, CONTROLS moved under MUSIC; false: the small XTC)
	controls = true,           -- as text
	rank = true,
	next_drop = true,
	medals = true,
	bullets = true,
	boss = true,
	score_breakdown = true,
	music = true,
}

-- ---- numbers ------------------------------------------------------------------------------------------------------
local GD_INPUT_SHOW, GD_INPUT_FADE = 600, 60
local GD_RANK_SPAN, GD_RANK_HOLD = 60, 180
local ST_N = 12
local BOSS_SETTLE = 6
local GD_RUN_GAP = 60
local W, H = 1280, 720
local CTL_UNDER_MUSIC_X, CTL_UNDER_MUSIC_Y = 928, 583 -- test 88: CONTROLS' text plate under MUSIC (with XTC FULL)
local GAME_K = 720 / 320 -- test 88: canvas pixels a game pixel (mkmame.py SCREEN: 320 lines at 720, as the 360's FULL)

local function s32(v)
	v = v & 0xFFFFFFFF
	return v >= 0x80000000 and v - 0x100000000 or v
end

local function s16(v)
	v = v & 0xFFFF
	return v >= 0x8000 and v - 0x10000 or v
end

local function asr(v, n) -- C's >> on a signed value (arithmetic)
	return v // (1 << n)
end

local mem -- the main CPU's program space (the SH-3's physical addresses, big-endian as the game sees them)

local function be32(a) return mem:read_u32(a) end
local function be16(a) return mem:read_u16(a) end
local function rd8(a) return mem:read_u8(a) end

-- ---- each game's RAM and rules (gadgets.c's struct gd_map, bossclock.c's struct bc_map) --------------------------

local function bgm_name_ib(seq)
	if seq == 29 or seq == 30 then return "The Family's Work"
	elseif seq == 31 or seq == 32 then return "Air Pollution"
	elseif seq == 2 or seq == 3 then return "Ending"
	elseif seq == 4 or seq == 5 then return "Ranking"
	elseif seq == 6 then return "Game Over"
	elseif seq == 7 or seq == 8 then return "Rose of Zeal"
	elseif seq == 9 or seq == 10 then return "Guardian Angel"
	elseif seq == 15 or seq == 16 then return "Show Time"
	elseif seq == 17 or seq == 18 then return "Sky High"
	elseif seq == 19 or seq == 20 then return "Like a Rolling Stone"
	elseif seq == 21 or seq == 22 then return "Endress Train"
	elseif seq == 23 or seq == 24 then return "Robot No28"
	elseif seq == 25 or seq == 26 then return "Rose Garden"
	elseif seq == 27 or seq == 28 then return "Bonds of Steel"
	elseif seq == 33 then return "Mother Teresa"
	end
	return nil
end

local function boss_music_ib(seq)
	return seq == 7 or seq == 8 or seq == 9 or seq == 10 or seq == 33
end

local function bgm_name_blk(seq)
	if seq == 15 or seq == 16 then return nil end
	return bgm_name_ib(seq)
end

local map_ib = {
	rank = 0x0C27DFF8, score = 0x0C283A04, p2 = 0x280, drop = 0x0C275DC8, pickups = 0x0C21CC8C, consec = 0x0C21CA15,
	medal = 0x0C392D78, bgm = 0x0C3929B0, game_on = 0x0C28530C, ship = 0x0C28379B, mode = 0x0C286752,
	enemy = 0x0C26CD40, enemy_size = 0xB4, stage = 0x0C392B08, player = 0x0C283794, enemies = 192, lives = 0x253, -- test 110: was 100
	shot = 0x254, shot_p = 0x255, bombs = 0x256, frags = 0x257, form = 0x262, opts = 0x265, extend = 0x274,
	ext_none = 1000000000, options = true, pods = 0x0C27DC84, stock = 0, weapon = 0, shots = 0x0C217A04, shot_top = 4,
	secret = true, inv = 0x269, inv_frozen = 0, bullets = 0x0C27E0FC, camera = 0x0C3929E0, modes = true,
	bgm_name = bgm_name_ib, boss_music = boss_music_ib, composer = "SHINJI HOSOE", side_bit = 4, kind_bit = 0,
	run_stage = false, own_plates = true, xtc = false,
	logic = 0x0C28674C, -- main.c games[]: the logic-frame counter (upper 16 bits)
	scene = 0x0C2852E0, -- test 89, main.c IB_SCENE: 0 while the game boots (every window empty until it leaves 0)
	opening = 0,        -- test 89: Kuro BL's opening (its stage record id) is no stage of SCORE BREAKDOWN
	-- test 81 (main.c dip_ib): the game options' live bytes and their factory defaults (DIFFICULTY 1 / 2, EXTEND,
	-- PLAYER COUNTS): one not at its default turns SCORE red
	dips = {0x0C21F5E0, 3, 0x0C22466C, 3, 0x0C21F588, 1, 0x0C220C53, 2},
	bc = {enemy = 0x0C26CD40, sin = 0x0C0B1F40, tk_script0 = 0x0C1F0306, tk_script1 = 0x0C1F037A,
	      s3_moves = 0x0C1F6158, s4m_moves = 0x0C1F6134, s4_34 = 0x0C1F6146, s4_12 = 0x0C1F6148, s5_g = 0x0C1F616C,
	      s5_k = 0x0C1F6170, layer = 0x0C26CAE8, rank = 0x0C27DFF8},
}

local map_blk = {
	rank = 0x0C297A3C, score = 0x0C29D468, p2 = 0x2A0, drop = 0x0C28F608, pickups = 0x0C22E2AC, consec = 0x0C22E015,
	medal = 0x0C3C53E0, bgm = 0x0C3C4018, game_on = 0x0C2A6D90, ship = 0x0C29D1DF, mode = 0x0C2B1A5A,
	enemy = 0x0C286578, enemy_size = 0xB4, stage = 0x0C3C4170, player = 0x0C29D1D8, enemies = 192, lives = 0x25A, -- test 110: was 100
	shot = 0x25B, shot_p = 0x25C, bombs = 0x25D, frags = 0x25E, form = 0x269, opts = 0x26C, extend = 0x294,
	ext_none = 1000000000, options = false, pods = 0, stock = 0x0C22E028, weapon = 0x26F, shots = 0x0C229004,
	shot_top = 5, secret = false, inv = 0x288, inv_frozen = 0x0C3C86AC, bullets = 0x0C297B40, camera = 0x0C3C4048,
	modes = false, bgm_name = bgm_name_blk, boss_music = boss_music_ib, composer = "SHINJI HOSOE", side_bit = 8,
	kind_bit = 4, run_stage = true, own_plates = false, xtc = true,
	logic = 0x0C2B1A54,
	scene = 0x0C2A6D64, opening = 0x0C23E0A6,
	dips = {0x0C234C04, 3, 0x0C234BA8, 1, 0x0C239483, 2}, -- main.c dip_blk (no DIFFICULTY 2)
	bc = {enemy = 0x0C286578, sin = 0x0C0C4468, tk_script0 = 0x0C201652, tk_script1 = 0x0C2016C6,
	      s3_moves = 0x0C207554, s4m_moves = 0x0C207530, s4_34 = 0x0C207542, s4_12 = 0x0C207544, s5_g = 0x0C207568,
	      s5_k = 0x0C20756C, layer = 0x0C286320, rank = 0x0C297A3C},
}

-- ibarao: ibara's map with its data 0x30 higher, its sine table 0x40 (the header's alignment)
local function shifted(m, d, dsin)
	local out, bc = {}, {}
	for k, v in pairs(m) do out[k] = v end
	for _, k in ipairs({"rank", "score", "drop", "pickups", "consec", "medal", "bgm", "game_on", "ship", "mode",
	                    "enemy", "stage", "player", "pods", "shots", "bullets", "camera", "logic", "scene"}) do
		out[k] = m[k] + d
	end
	out.dips = {}
	for i, v in ipairs(m.dips) do out.dips[i] = i % 2 == 1 and v + d or v end
	for k, v in pairs(m.bc) do bc[k] = v + (k == "sin" and dsin or d) end
	out.bc = bc
	return out
end

local MAPS = {ibara = map_ib, ibarao = shifted(map_ib, 0x30, 0x40), ibarablk = map_blk}
local M -- this set's

-- XTC (Kuro BL; gadgets.c's header): offsets in the player's record
local XTC_HOLD, XTC_GLOW, XTC_RAW, XTC_LEFT, XTC_OPTS, XTC_TIMER = 0x270, 0x277, 0x280, 0x284, 0x289, 128

-- ---- bossclock.c (in a block of its own: Lua allows 200 locals in the main chunk) ----------------------------------

local bossclock, bossclock_reset
do
local B -- M.bc
local IB_PARTS, IB_SIZE = 192, 0xB4  -- test 110: was 100

local function ceil_div(n, d) return -((-n) // d) end
local function floor_div(n, d) return n // d end
local function at_least0(v) return v < 0 and 0 or v end
local function w32(v) return s32(v) end
local function w16(v) return s16(v) end

-- stage 1 boss, type 05 sub 00
local function s1_entry(ph, x, vx, a9, c99)
	for n = 1, 4999 do
		x = x + vx
		if ph == 1 then
			vx = vx + 0x400
			if vx == 0x10000 then ph = 2 end
		elseif ph == 2 then
			if x > 0xE00000 then ph = 3 end
		else
			local b = c99
			if vx ~= 0 then vx = vx - 0x400 end
			c99 = (c99 + 1) & 0xFF
			if (b & 7) == 0 and a9 < 20 then a9 = a9 + 1 end
			if vx == 0 and a9 == 20 then return n end
		end
	end
	return -1
end

local function ib_stage1(a)
	local ph = rd8(a + 0x9F)
	local e
	if ph >= 5 then return 0 end
	if ph == 4 then return at_least0(9000 - be32(a + 0x8C)) end
	if ph == 0 then
		e = s1_entry(1, 0x400000, 0, rd8(a + 0xA9), rd8(a + 0x99))
		return e < 0 and -1 or 1 + e + 9000
	end
	e = s1_entry(ph, s32(be32(a + 0x24)), s32(be32(a + 0x2C)), rd8(a + 0xA9), rd8(a + 0x99))
	return e < 0 and -1 or e + 9000
end

-- stage 2 boss, type 2D: its tank, simulated to its removal
local function tank_read(a)
	local t = {
		x = s32(be32(a + 0x24)), y = s32(be32(a + 0x28)), vx = s32(be32(a + 0x2C)), vy = s32(be32(a + 0x30)),
		v = s32(be32(a + 0x8C)), acc = s32(be32(a + 0x90)), vt = s32(be32(a + 0x94)),
		ang = s16(be16(a + 0x86)), rate = s16(be16(a + 0x88)), angt = s16(be16(a + 0x8A)),
		ptr = be32(a + 0x4C), wait = be16(a + 0x54), loop = be16(a + 0x56), lidx = rd8(a + 0x58),
		ret = {}, a7 = rd8(a + 0xA7),
	}
	for i = 0, 3 do t.ret[i] = be32(a + 0x5C + 4 * i) end
	return t
end

local function tank_copy(t)
	local c = {}
	for k, v in pairs(t) do c[k] = v end
	c.ret = {[0] = t.ret[0], t.ret[1], t.ret[2], t.ret[3]}
	return c
end

local function tank_same(a, b)
	return a.x == b.x and a.y == b.y and a.vx == b.vx and a.vy == b.vy and a.v == b.v and a.acc == b.acc and
	       a.vt == b.vt and a.ang == b.ang and a.rate == b.rate and a.angt == b.angt and a.ptr == b.ptr and
	       a.wait == b.wait and a.loop == b.loop and a.lidx == b.lidx and a.a7 == b.a7
end

local function tank_trig(idx, m) -- SIN[idx & 0x1FF] * (m >> 4) >> 8, the product wrapped to 32 bits
	local sn = s32(be32(B.sin + 4 * (idx & 0x1FF)))
	return asr(w32(sn * asr(m, 4)), 8)
end

local function tank_script(t) -- one script op; false = an op it does not know
	local p, op, ok
	if t.wait ~= 0 then
		t.wait = t.wait - 1
		return true
	end
	op = s16(be16(t.ptr))
	if op == 0 then return true end
	p = t.ptr + 2
	if op == 3 then
		local arg = s16(be16(p))
		local d = arg - asr(t.x, 16)
		local sp = w16(asr(w32(t.vx + 0x8000), 16))
		p = p + 2
		ok = math.abs(d) <= 2 * math.abs(sp)
	elseif op == 4 then
		local arg = s16(be16(p))
		local d = t.y - arg * 0x10000
		p = p + 2
		ok = math.abs(d) < 0x20000 + math.abs(t.vy)
	elseif op == 5 then
		t.vt = s16(be16(p)) * 256
		t.acc = s16(be16(p + 2)) * 256
		p = p + 4
		ok = true
	elseif op == 6 then
		t.angt = s16(be16(p))
		t.rate = s16(be16(p + 2))
		p = p + 4
		ok = true
	elseif op == 0xE then
		if t.lidx > 3 then return false end
		t.loop = be16(p)
		p = p + 2
		t.ret[t.lidx] = p
		t.lidx = t.lidx + 1
		ok = true
	elseif op == 0xF then
		t.loop = (t.loop - 1) & 0xFFFF
		if t.loop ~= 0 then
			if t.lidx == 0 then return false end
			t.ptr = t.ret[t.lidx - 1]
			return true
		end
		if t.lidx == 0 then return false end
		t.lidx = t.lidx - 1
		ok = true
	else
		return false
	end
	if ok then t.ptr = p end
	return true
end

local function tank_physics(t)
	if t.v ~= t.vt then
		local d = w32(t.v - t.vt)
		if math.abs(d) < t.acc then
			t.v = t.vt
		else
			t.v = w32(t.v + ((d & 0xFFFFFFFF) < 0x80000001 and -t.acc or t.acc))
		end
	end
	if t.ang ~= t.angt then
		local d = (t.ang - t.angt) & 0x7FC0
		if d < t.rate then
			t.ang = t.angt
		else
			t.ang = w16(t.ang + (d < 0x4001 and -t.rate or t.rate))
		end
	end
	local a = asr(t.ang, 6)
	t.vx = tank_trig(w16(a) + 0x80, t.v)
	t.vy = tank_trig(a, t.v)
	t.x = w32(t.x + t.vx)
	t.y = w32(t.y + t.vy)
end

local function tank_step(t) -- 1 = removed in this frame, 0 = not, -1 = a script the model does not know
	t.x = w32(t.x - 0x8000)
	if t.x < -0x800000 then return 1 end
	if (t.a7 & 0x26) ~= 0 and (t.a7 & 0x62) ~= 0 then
		t.v = 0
		return 0
	end
	if not tank_script(t) then return -1 end
	tank_physics(t)
	return 0
end

local TK_BUDGET = 1024 -- steps a frame (bossclock.c: 4096; Lua is slower, the count comes a few frames later)
local tk = {last = nil, seen = false, left = -1, run = nil, running = false, run_n = 0, run_lag = 0, hold = -1}

bossclock_reset = function()
	tk.seen, tk.running = false, false
	tk.left, tk.hold = -1, -1
end

local function ib_tank(a)
	local t = tank_read(a)
	if be16(a + 0x3C) == 0 or t.ptr < B.tk_script0 or t.ptr > B.tk_script1 then
		tk.seen, tk.running = false, false
		tk.left, tk.hold = -1, -1
		return -1
	end
	if not tk.seen or not tank_same(t, tk.last) then
		local sim = tk.last and tank_copy(tk.last)
		if tk.seen and tank_step(sim) == 0 and tank_same(sim, t) then
			if tk.left > 0 then
				tk.left = tk.left - 1
			elseif tk.running then
				tk.run_lag = tk.run_lag + 1
				if tk.hold > 0 then tk.hold = tk.hold - 1 end
			end
		else
			if not tk.running then
				tk.hold = (tk.seen and t.a7 ~= tk.last.a7 and (t.a7 & tk.last.a7) == tk.last.a7 and tk.left > 0)
				          and tk.left - 1 or -1
			end
			tk.run = tank_copy(t)
			tk.running = true
			tk.run_n, tk.run_lag = 0, 0
			tk.left = -1
		end
		tk.last = t
		tk.seen = true
	end
	local i = 0
	while tk.running and i < TK_BUDGET do
		local st = tank_step(tk.run)
		if st ~= 0 or tk.run_n >= 60000 then
			tk.running = false
			tk.left = (st > 0 and tk.run_n >= tk.run_lag) and tk.run_n - tk.run_lag or -1
		else
			tk.run_n = tk.run_n + 1
		end
		i = i + 1
	end
	return tk.running and tk.hold or tk.left
end

-- stages 3 and 4: patterns of moves, a counter tested when one ends, then a dash
local function arrived(x, tx)
	return ((x - tx + 0x7FFFF) & 0xFFFFFFFF) <= 0xFFFFE
end

local function in_area(x)
	return math.abs(x - 0xA00000) <= 0x1E00000
end

local function dir_of(angle)
	local a = (angle + 0x80) & 0x1FF
	if a == 0 or a == 0x100 then return 0 end
	return a < 0x100 and 1 or -1
end

local function sim_dash(x, v, state, leg0, leg1, acc, cap, dec, have_angle, angle)
	local tgt = state < 13 and leg0 or leg1
	local dirn
	if have_angle then dirn = dir_of(angle) else dirn = tgt > x and 1 or -1 end
	for n = 1, 5000 do
		tgt = state < 13 and leg0 or leg1
		if state == 10 or state == 13 then
			dirn = tgt > x and 1 or -1
			state = state + 1
			x = x + dirn * v
		elseif state == 11 or state == 14 then
			if v <= cap then v = v + acc end
			if not in_area(x) then
				state = state + 1
			else
				if arrived(x, tgt) then state = state + 1 end
				dirn = tgt > x and 1 or -1
			end
			x = x + dirn * v
		else
			v = v - dec
			x = x + dirn * v
			if v == 0 then
				if state == 15 then return n end
				state = 13
			end
		end
	end
	return -1
end

local function limit_part(c, limit, tmin, exact)
	local lim = at_least0(limit + 1 - c)
	if exact >= 0 and c + exact > limit then
		return exact < lim + tmin and exact or lim + tmin
	end
	return lim + tmin
end

local function min_known(a, b)
	return (b >= 0 and b < a) and b or a
end

local function tail_min(a)
	local w = 29 - rd8(a + 0x98)
	return 3 + ((rd8(a + 0xA0) >= 4 and w > 0) and w or 0)
end

local function pattern_tail(a, moves)
	local a0 = rd8(a + 0xA0)
	if a0 == 8 then return 1 end
	if a0 ~= 7 or rd8(moves) ~= 4 then return -1 end
	local w = 29 - rd8(a + 0x98)
	return ceil_div(s32(be32(a + 0x8C)), 0x800) + 1 + (w > 0 and w or 0) + 1
end

local function dash_left(a, leg1, acc, cap, dec)
	return sim_dash(s32(be32(a + 0x24)), s32(be32(a + 0x8C)), rd8(a + 0xA0), 0x300000, leg1, acc, cap, dec, true,
	                s16(be16(a + 0x86)))
end

local function dash_min(x, leg1)
	return sim_dash(x, 0, 10, 0x300000, leg1, 0x800, 0xFFFF, 0x800, false, 0)
end

local s3_d1, s3_d4 = -1, -1
local function ib_stage3(a)
	local ph, a0 = rd8(a + 0x9F), rd8(a + 0xA0)
	local c = s32(be32(a + 0x50))
	if s3_d1 < 0 then
		s3_d1 = dash_min(0xE00000 - 0x80000 - 0xF8000, 0x1000000)
		s3_d4 = dash_min(0xE00000 - 0x80000 - 0xF8000, 0xE00000)
	end
	local p4 = 7201 + 240 + s3_d4
	if ph == 5 then return 0 end
	if ph == 0 then
		local p1 = 5401 + 3 + s3_d1 + p4
		if a0 == 0 then
			return at_least0(ceil_div(s32(be32(a + 0x24)) - 0x11FFFFF, 0x20000)) + 32 + 1 + p1
		end
		if a0 == 1 then return floor_div(s32(be32(a + 0x8C)), 0x1000) + p1 end
		return p1
	end
	if ph == 1 and rd8(a + 0xA8) == 0 then
		if a0 >= 10 then return min_known(s3_d1, dash_left(a, 0x1000000, 0x800, 0xFFFF, 0x800)) + p4 end
		return limit_part(c, 5400, tail_min(a), pattern_tail(a, B.s3_moves)) + s3_d1 + p4
	end
	if ph <= 3 then return at_least0(7201 - c) + 240 + s3_d4 end
	if ph == 4 then
		if a0 >= 10 then return min_known(s3_d4, dash_left(a, 0xE00000, 0x800, 0xFFFF, 0x800)) end
		return limit_part(c, 7200, 240, a0 == 9 and 240 - rd8(a + 0x99) or -1) + s3_d4
	end
	return -1
end

local m4_d = -1
local function ib_midboss4(a)
	local ph, a0 = rd8(a + 0x9F), rd8(a + 0xA0)
	local c = s32(be32(a + 0x50))
	if m4_d < 0 then m4_d = dash_min(0xC00000 - 0x80000 - 0xF8000, 0xE00000) end
	if ph >= 2 then return 0 end
	if ph == 0 then
		local p1 = 3601 + 3 + m4_d
		if a0 == 0 then
			return at_least0(ceil_div(0xE00001 - s32(be32(a + 0x24)), 0x8000)) + 64 + 1 + p1
		end
		return floor_div(s32(be32(a + 0x8C)), 0x200) + p1
	end
	if a0 >= 10 then return min_known(m4_d, dash_left(a, 0xE00000, 0x800, 0xFFFF, 0x800)) end
	return limit_part(c, 3600, tail_min(a), pattern_tail(a, B.s4m_moves)) + m4_d
end

local function s4_step_x(angle, v)
	return asr(s32(be32(B.sin + 4 * ((angle + 0x80) & 0x1FF))) * asr(v, 4), 8)
end

local function s4_close_sim(x, v, state, dirn, have_angle, angle)
	local n, tx, past13 = 0, state <= 12 and 0x400000 or 0xE00000, false
	while n < 5000 do
		if state == 13 and not past13 then
			past13 = true
			state = 16
			v = 0
			have_angle = false
		end
		n = n + 1
		if state == 10 or state == 16 then
			tx = state == 10 and 0x400000 or 0xE00000
			dirn = tx > x and 1 or -1
			state = state + 1
			x = x + dirn * v
		elseif state == 11 or state == 17 then
			if v <= 0x1FFFF then v = v + 0x1000 end
			if not in_area(x) then
				state = state + 1
			else
				if arrived(x, tx) then state = state + 1 end
				dirn = tx > x and 1 or -1
			end
			x = x + dirn * v
		else
			v = v - 0x1000
			if v > 0 then
				x = x + (have_angle and s4_step_x(angle, v) or dirn * v)
			else
				v = 0
				if state == 18 then return n end
				state = 13
			end
		end
	end
	return -1
end

local function s4_close(x, v, state, have_angle, angle)
	local dirn = have_angle and dir_of(angle) or -1
	if state >= 13 and state <= 15 then return s4_close_sim(x, 0, 16, 1, false, 0) end
	return s4_close_sim(x, v, state, dirn, have_angle and (state == 12 or state == 18), angle)
end

local s4_d1, s4_close_n = -1, -1
local function ib_stage4(a)
	local ph, a0 = rd8(a + 0x9F), rd8(a + 0xA0)
	local hp = s16(be16(a + 0x3C))
	local c, n0 = s32(be32(a + 0x50)), 0
	if s4_d1 < 0 then
		s4_d1 = dash_min(0xD00000 - 0x80000 - 0xF8000, 0xE00000)
		s4_close_n = s4_close(0xD00000 - 0x80000 - 0x1F0000, 0, 10, false, 0)
	end
	if ph >= 4 then return 0 end
	local p3 = 7201 + s4_close_n
	if ph == 3 then
		return limit_part(c, 7200, s4_close_n, a0 >= 10 and
		                  s4_close(s32(be32(a + 0x24)), s32(be32(a + 0x8C)), a0, true, s16(be16(a + 0x86))) or -1)
	end
	if ph == 2 then
		if a0 >= 10 or hp < s16(be16(B.s4_12)) or (rd8(a + 0xA7) & 8) ~= 0 then return p3 end
		return (c <= 3600 and at_least0(3601 - c) or 0) + p3
	end
	if ph == 0 then
		n0 = floor_div(s32(be32(a + 0x8C)), 0x800)
		c = 0
	elseif ph ~= 1 then
		return -1
	end
	if a0 >= 10 then
		return n0 + min_known(s4_d1, dash_left(a, 0xE00000, 0x800, 0xFFFF, 0x800)) + 3601 + p3
	end
	if hp < s16(be16(B.s4_34)) then return n0 + s4_d1 + 3601 + p3 end
	return n0 + (c <= 3600 and at_least0(3601 - c) or 0) + s4_d1 + 3601 + p3
end

-- stage 3 midboss, type 30 sub 00: it leaves when its world position reaches 11712 px
local M3_STEPS, M3_LEAVE = 5247, 0x2DC00000
local m3_pos = nil

local function m3_script()
	m3_pos = {}
	local p, k = 8833 << 16, 0
	m3_pos[k] = p
	k = k + 1
	local function add(sp)
		p = p + sp
		m3_pos[k] = p
		k = k + 1
	end
	add(0x30000)
	for i = 0, 190 do add(0x2FC00 - 0x400 * i) end
	for _ = 1, 123 do add(0) end
	for i = 0, 127 do add(0x200 * (i + 1)) end
	for _ = 1, 1675 do add(0x10000) end
	for i = 0, 127 do add(0x10000 + 0x400 * (i + 1)) end
	while k < M3_STEPS do add(0x30000) end
end

local function m3_index(sv) -- the first script frame with scroll sv, or -1
	local lo, hi = 0, M3_STEPS
	while lo < hi do
		local mid = (lo + hi) // 2
		if m3_pos[mid] < sv then lo = mid + 1 else hi = mid end
	end
	return (lo < M3_STEPS and m3_pos[lo] == sv) and lo or -1
end

local function m3_left3(ch)
	if ch == 0 then return 23 end
	local c0 = s32(be32(ch + 0x0C))
	if c0 >= 5 then return c0 + 14 end
	if c0 >= 1 then return 4 * c0 + 2 - rd8(ch + 0x99) end
	return rd8(ch + 0x9F) == 1 and 2 or 1
end

local function m3_left1(ch, rk, p1_len)
	local iv = 10 + ((10 * rk) >> 8)
	if ch == 0 then return p1_len end
	local c0 = s32(be32(ch + 0x0C))
	local w = iv - rd8(ch + 0x9B)
	if w < 1 then w = 1 end
	if c0 == 0 then return 16 + w + 5 end
	if c0 <= 4 then return (4 - c0) * 4 + (4 - rd8(ch + 0x99)) + w + 5 end
	if c0 == 5 then return w + 5 end
	return 10 - c0 + 1
end

local function ib_midboss3(a, ch)
	local ph = rd8(a + 0x9F)
	local rk = be32(B.rank) >> 16
	local p1_len, iv0 = 21 + 10 + ((10 * rk) >> 8), 10 + ((0x50 * rk) >> 8)
	if ph >= 4 then return 0 end
	if not m3_pos then m3_script() end
	local sv = s32(be32(B.layer + rd8(a + 0xB0) * 0x4C))
	local t0 = m3_index(sv)
	if t0 < 0 then return -1 end
	if t0 == 192 then
		local pick2 = 50 + 152 + p1_len
		local est = -1
		if ph == 2 then est = pick2 + rd8(a + 0x99)
		elseif ph == 1 then est = pick2 - m3_left1(ch, rk, p1_len)
		elseif ph == 0 then est = pick2 - p1_len - 1
		elseif ph == 3 then est = pick2 - p1_len - 1 - m3_left3(ch)
		end
		if est >= 0 then t0 = est < 192 and 192 or (est > 315 and 315 or est) end
	end
	local w = s32(be32(a + 0x24)) + sv
	local b9 = rd8(a + 0x9B)
	local tp
	-- phase 0 from frame t: until x <= 0x7FFFFF or the timer (+9B to iv0), then phase 1 (nil: past the script)
	local function after0(t, wpos)
		local d = 1
		while d < 400 do
			b9 = b9 + 1
			if b9 >= iv0 then
				b9 = 0
				break
			end
			if t0 + t + d >= M3_STEPS then return nil end
			if m3_pos[t0 + t + d] >= wpos - 0x7FFFFF then break end
			d = d + 1
		end
		return t + d + p1_len
	end
	if ph == 2 then
		local k = rd8(a + 0x99)
		local wend = w + (128 - k) * s32(be32(a + 0x2C))
		if wend >= M3_LEAVE then return (128 - k) + 24 end
		tp = after0((128 - k) + 23, wend)
		if not tp then return -1 end
	elseif ph == 3 then
		local l3 = m3_left3(ch)
		if w >= M3_LEAVE then return l3 + 1 end
		tp = after0(l3, w)
		if not tp then return -1 end
	elseif ph == 0 then
		if w >= M3_LEAVE then return 1 end
		tp = after0(0, w)
		if not tp then return -1 end
		if ch ~= 0 and be32(ch + 0x0C) == 0 then tp = tp + m3_left1(ch, rk, p1_len) - p1_len end
	else
		tp = m3_left1(ch, rk, p1_len)
	end
	while tp < 6000 do
		if t0 + tp >= M3_STEPS then return -1 end
		local sp = m3_pos[t0 + tp]
		if sp + (224 << 16) >= M3_LEAVE then return tp + 152 end
		tp = after0(tp + 128 + 23, sp + (255 << 16))
		if not tp then return -1 end
	end
	return -1
end

local function m3_child(body)
	local nx = body + IB_SIZE
	if nx < B.enemy + IB_PARTS * IB_SIZE and (be32(nx) & 0xC0000000) == 0xC0000000 and be32(nx + 4) == 0x30 then
		return nx
	end
	for k = 0, IB_PARTS - 1 do
		local c = B.enemy + k * IB_SIZE
		if (be32(c) & 0xC0000000) == 0xC0000000 and be32(c + 4) == 0x30 then return c end
	end
	return 0
end

-- stage 5 boss, type 41: form 1 (sub 00) and form 2 (sub 06)
local function ib_stage5(a, sub)
	local ph, st, c = rd8(a + 0x9F), rd8(a + 0xA0), rd8(a + 0x99)
	local g, k = s32(be32(B.s5_g)), s32(be32(B.s5_k))
	if sub == 0 then
		if ph == 0 then return 23310 end
		if ph == 1 then return 23309 - (g < 0 and 0 or (g > 3599 and 3599 or g)) end
		if ph == 2 then
			local e = k - g
			return 19709 - (e < 0 and 0 or (e > 505 and 505 or e))
		end
		if ph == 3 then
			if be16(a + 0x3C) == 0 then return 10924 end
			if st > 10 then return -1 end
			local rem = ((st & 1) ~= 0 and 240 or 30) - c
			for j = st + 1, 10 do rem = rem + ((j & 1) ~= 0 and 240 or 30) end
			local e = g + rem
			while e <= 7200 do e = e + 1380 end
			return e - g + 10923
		end
		return (ph == 4 and st == 0) and 10923 or -1
	end
	if be16(a + 0x3C) == 0 then return -1 end
	if ph == 1 then return at_least0(10922 - c) end
	if ph == 2 then return 10802 end
	if ph == 3 then return at_least0(10801 - k) end
	return ph >= 4 and 0 or -1
end

local function ib_midboss6(a)
	return rd8(a + 0x9F) >= 2 and 0 or at_least0(2101 - be32(a + 0x50))
end

local function ib_stage6(a)
	local ph, a0, c = rd8(a + 0x9F), rd8(a + 0xA0), rd8(a + 0x99)
	local v = be32(a + 0x50)
	local n
	if ph >= 2 then return 0 end
	if ph == 1 then
		if a0 == 0 then n = 1
		elseif a0 == 1 then n = (255 - c) + 255 + 255 + 1
		elseif a0 == 2 then n = (255 - c) + 255 + 1
		elseif a0 == 3 then n = (255 - c) + 1
		else return -1 end
	else
		local x = s32(be32(a + 0x24))
		n = floor_div(0xF00000 - x, 0x10000) + (a0 == 0 and 1 or 0) + 1
	end
	local t = v + n
	return t > 12600 and n or n + ceil_div(12601 - t, 766) * 766
end

local function first_over(t, limit, cycle)
	return t > limit and 0 or ceil_div(limit + 1 - t, cycle) * cycle
end

local function ib_last(a)
	local ph, a0, c = rd8(a + 0x9F), rd8(a + 0xA0), rd8(a + 0x99)
	local v = be32(a + 0x50)
	local p2 = 1 + first_over(1, 7200, 31)
	local n
	if ph >= 3 then return 0 end
	if ph == 2 then
		if a0 == 0 then n = 1
		elseif a0 == 1 then n = (30 - c) + 1
		else return -1 end
		return n + first_over(v + n, 7200, 31)
	end
	if ph == 1 then
		if a0 == 0 then n = 1
		elseif a0 == 1 then n = (120 - c) + 1 + 120 + 1 + 60 + 1
		elseif a0 == 2 then n = 1 + 120 + 1 + 60 + 1
		elseif a0 == 3 then n = (120 - c) + 1 + 60 + 1
		elseif a0 == 4 then n = 1 + 60 + 1
		elseif a0 == 5 then n = (60 - c) + 1
		else return -1 end
	else
		n = (120 - c) + 1
	end
	return n + first_over(v + n, 10800, 303) + p2
end

local function clock_ib(a)
	local fl, ty, sub, val = be32(a), be32(a + 4), be32(a + 8), be32(a + 0x40)
	if (fl & 0x80000000) == 0 then return -1 end
	local hp = be16(a + 0x3C)
	if ty == 0x05 then
		return (sub == 0 and val == 100000 and hp ~= 0) and ib_stage1(a) or -1
	elseif ty == 0x29 then
		return (sub == 0 and val == 50000 and hp ~= 0) and ib_midboss4(a) or -1
	elseif ty == 0x2A then
		return (sub == 0 and val == 100000 and hp ~= 0) and ib_stage4(a) or -1
	elseif ty == 0x2D then
		return (sub == 0 and val == 100000) and ib_tank(a) or -1
	elseif ty == 0x30 then
		return (sub == 0 and val == 50000 and (fl & 0x40000000) == 0 and hp ~= 0) and ib_midboss3(a, m3_child(a)) or -1
	elseif ty == 0x33 then
		return (sub == 0 and val == 100000 and hp ~= 0) and ib_stage3(a) or -1
	elseif ty == 0x41 then
		return ((sub == 0 or sub == 6) and val == 100000) and ib_stage5(a, sub) or -1
	elseif ty == 0x45 then
		return (sub == 0 and val == 50000 and hp ~= 0) and ib_midboss6(a) or -1
	elseif ty == 0x4A then
		if hp == 0 then return -1 end
		if sub == 0 and val == 100000 then return ib_stage6(a) end
		if sub == 2 and val == 300000 then return ib_last(a) end
	end
	return -1
end

bossclock = function(part)
	B = M.bc
	local v = clock_ib(part)
	if v >= 0 then return v end
	local ty = be32(part + 4) -- a part of a boss whose clock is another part (stage 2's helicopter and turret)
	for k = 0, IB_PARTS - 1 do
		local a = B.enemy + k * IB_SIZE
		if a ~= part and be32(a + 4) == ty then
			v = clock_ib(a)
			if v >= 0 then return v end
		end
	end
	return -1
end
end -- bossclock.c

-- ---- what the frame hook read (gadgets.c's s, pl, st) ------------------------------------------------------------

local s = {
	valid = false, rank = 0, rank_pct = 0, rank_hist = {}, rank_n = 0, fall = 0, fall_left = 0, side = 0,
	drop = 0, medal = 0, kind = 0, count = 0, streak = 0, bgm = 0, run = false, mode = -1, demo = false,
	p_streak = 0, bullets = 0, cand = -1, cand_val = 0, cand_n = 0, boss = -1, boss_hp = 0, boss_max = 0,
	boss_tier = 4, boss_val = 0, boss_left = -1, boss_on = false, port = {[0] = 0xFF, 0xFF}, last = {[0] = 0xFF, 0xFF},
	shown = {[0] = 0, 0}, ctl = 0, shot_logic = -1,
	boot = true, booted = false, -- test 89: the game still booting (its scene byte never left 0 since the reset)
	dip_red = false,             -- test 81: a game option not at its default (SCORE red)
	pilot = 0,                   -- the side whose START was pressed last (gd_input.pilot's stand-in: test 88's side rule)
	start_last = 0x30,           -- PORT_C's START bits last frame
}

local function new_player(side)
	local q = {side = side, score = 0, extend = 0, ship = 0, lives = 0, shot = 0, shot_p = 0, bombs = 0, frags = 0,
	           form = {}, opt = {}, flies = {}, weapon = 0xFF, owned = {}, hd_phase = 0, hd_left = 0, hd_count = 0,
	           tr_left = 0, tr_count = 0, tr_more = false, -- test 83: the Hadou's trail
	           inv = 0, inv_max = 0,
	           shot_hist = {}, shot_i = 0, shot_n = 0, shot_down = false, xtc = 0, xtc_left = 0,
	           xtc_hold = 0, xtc_glow = 0, xtc_opts = 0, xtc_hit = false,
	           shot_max = 0, state = 0, -- test 82: MANUAL (the highest shot_n while alive since the last death); +0's top byte
	           -- test 97 / 98 (gadgets.c bomb_read): the side's tap bomb: on screen, its first logic frame, its frames so
	           -- far (1 = the first), the last one's length (0 = none yet in this run), its blast_len, the full bombs and
	           -- fragments at the last read, each shot record's type at the last read (0xFF = free)
	           bm_on = false, bm_start = 0, bm_frames = 0, bm_last = 0, bm_len = 0, bm_pb = 0, bm_pf = 0, bm_type = {},
	           inrun = false, score_last = 0, continued = false} -- test 71 / 83: gadgets.c's in (the side has played in
	                                                             -- this run); a continue in it (SCORE red)
	for k = 0, 2 do q.form[k], q.opt[k], q.flies[k] = 0, 0xFF, false end
	for k = 0, 6 do q.owned[k] = false end
	for k = 0, 59 do q.shot_hist[k] = 0 end
	for k = 0, 127 do q.bm_type[k] = 0xFF end
	return q
end
local pl = {[0] = new_player(0), new_player(1)}
local P = pl[0] -- the player the plates show
local CSIDE = 0  -- the side whose controls (and RAPID) they show

local st = {idx = -1, start = 0, base = 0, score = {}, played = {}, cont = {}, last = 0, out = 0, zeroed = false, void = false} -- test 118: void = a save state was loaded (SCORE BREAKDOWN empty until a new run)
for i = 0, ST_N - 1 do st.score[i], st.played[i], st.cont[i] = 0, false, false end

-- the boss: the first tier that has one, the most valuable there (gadgets.c boss_find)
local function boss_find()
	local best, tier, bv = -1, 4, 0
	for k = 0, M.enemies - 1 do
		local a = M.enemy + k * M.enemy_size
		local fl = be32(a)
		if (fl & 0x8000C000) == 0x80008000 and be16(a + 0x3C) ~= 0 then
			local v = be32(a + 0x40)
			local t
			if (fl & 0x03000100) ~= 0 then
				t = v >= 100000 and 1 or (v >= 50000 and 2 or 4)
			else
				t = v >= 100000 and 3 or 4
			end
			if t < tier or (t == tier and v > bv) then
				tier, bv, best = t, v, k
			end
		end
	end
	if best >= 0 and tier > 3 then best = -1 end
	if not (best >= 0 and best == s.boss and bv == s.boss_val) then
		if best == s.cand and (best < 0 or bv == s.cand_val) then
			s.cand_n = s.cand_n + 1
		else
			s.cand, s.cand_val, s.cand_n = best, bv, 1
		end
		if s.boss >= 0 and s.cand_n < BOSS_SETTLE then
			local a = M.enemy + s.boss * M.enemy_size
			local alive = (be32(a) & 0x8000C000) == 0x80008000 and be32(a + 0x40) == s.boss_val
			local hp = alive and be16(a + 0x3C) or 0
			s.boss_hp = hp < s.boss_max and hp or s.boss_max
			return
		end
		s.cand_n = 0
		if best < 0 then
			s.boss = -1
			s.boss_left = -1
			return
		end
	end
	local a = M.enemy + best * M.enemy_size
	local hp = be16(a + 0x3C)
	local same = best == s.boss and bv == s.boss_val
	s.boss_tier = tier
	s.cand_n = 0
	if not same then
		s.boss, s.boss_val, s.boss_max = best, bv, hp
	elseif hp > s.boss_max then
		s.boss_max = hp
	end
	s.boss_hp = hp
	local left = bossclock(a)
	if same and left >= 0 and s.boss_left >= 0 and left > s.boss_left then left = s.boss_left end
	s.boss_left = left < -1 and 0 or (left > 99 * 3600 and 99 * 3600 or left)
end

-- the side's Hadou (gadgets.c hadou_read)
local HD_NONE, HD_CHARGING, HD_FLYING, HD_EXPLODING, HD_TOTAL = 0, 1, 2, 3, 512
local TR_TOTAL = 512

-- test 83: the trail = the records of the Hadou's type in phase 2, each living 512 updates of its own: frames left
-- 512 - 4a - (t & 3) (a = +C, t = +48); the trail's = the most of those; more come while the Hadou flies (tr_more)
-- (test 97: it also keeps each record's type, 0xFF = free, for bomb_read: one read of the table for both)
local function hadou_read(q, types)
	local tbl = M.shots + q.side * 0x2800
	q.hd_phase, q.hd_left, q.hd_count = HD_NONE, 0, 0
	q.tr_left, q.tr_count, q.tr_more = 0, 0, false
	for k = 0, 127 do
		local r = tbl + k * 0x50
		local fl = be32(r)
		local ty = fl ~= 0 and be32(r + 4) or 0xFF
		types[k] = ty
		if ty == q.side + 1 then
			local ph = be32(r + 8)
			if ph == 1 and (fl & 0x0C000000) ~= 0 then q.tr_more = true end
			if ph == 1 and q.hd_phase < HD_EXPLODING then
				q.hd_phase = (fl & 0x0C000000) ~= 0 and HD_FLYING or HD_CHARGING
			elseif ph == 2 then
				local a = be32(r + 0xC)
				local left = a < 0x80 and TR_TOTAL - 4 * a - (rd8(r + 0x48) & 3) or 0
				q.tr_count = q.tr_count + 1
				if left > q.tr_left then q.tr_left = left end
			elseif ph == 3 then
				local a = be32(r + 0xC)
				local idx = be16(r + 0x4C)
				local part = M.enemy + idx * M.enemy_size
				local t, c = rd8(r + 0x48), rd8(r + 0x49)
				local stuck = (fl & 0x4000) ~= 0 and idx < M.enemies and be32(part) ~= 0 and be16(part + 0x3C) ~= 0
				local steps
				if a >= 0x18 then
					steps = 0x20 - a
				else
					steps = (0x17 - a) + 9 + (stuck and 16 * ((c - 1) & 0xFF) or 0)
				end
				local left = ((t & 1) ~= 0 and 1 or 2) + 2 * (steps - 1)
				if left < 0 or a > 0x20 then left = 0 end
				q.hd_count = q.hd_count + 1
				if q.hd_phase < HD_EXPLODING or left > q.hd_left then q.hd_left = left end
				q.hd_phase = HD_EXPLODING
			end
		end
	end
end

-- test 97 / 98 (gadgets.c bomb_read, blast_table.h of work/g98/blast): a tap bomb's length is fixed by the ship's bomb
-- kind (ship byte & 7: Bond A-D 0-3, Dyne A-D 4-7; Kuro BL STRAIGHT / SPREAD A-D) and the power spent (40 for a full
-- bomb, else the gauge 1..39); hits never end its records. A bomb starts where the side's full bombs or fragments
-- dropped since the last read with a new flash (shot record type 9 / 10) and no new Hadou record (type 1 / 2), or,
-- with none shown, a new flash with a new bomb-kind record (types 3-8); the count runs to the length, then stays
local BLAST_CIRC = { -- circular bombs (kinds 3, 7): 4 x power + 71, cut where the 128-slot table fills (measured)
	[0] = {75, 79, 83, 87, 91, 95, 99, 103, 107, 111, 114, 114, 123, 127, 131, 135, 139, 143, 147, 151,
	       155, 159, 162, 162, 171, 175, 179, 183, 187, 191, 195, 199, 203, 207, 210, 210, 219, 223, 227, 231},
	[1] = {75, 79, 83, 87, 91, 92, 92, 92, 92, 92, 92, 119, 123, 127, 131, 135, 139, 140, 140, 140,
	       140, 140, 163, 140, 171, 175, 179, 183, 187, 188, 188, 188, 188, 188, 188, 215, 219, 223, 227, 231},
}

local function blast_len(blk, kind, power, side) -- blast_table.h's (game 0 ibara / ibarao, 1 Kuro BL)
	if power < 1 then power = 1 end
	if power > 40 then power = 40 end
	kind = kind & 7
	if kind == 0 or kind == 1 then -- pairs
		return 4 * (power < 2 and 2 or (power > 10 and 10 or power)) + 63
	elseif kind == 2 then -- two homing bombs
		return 4 * power + 67
	elseif kind == 3 or kind == 7 then -- circular: one parent, or two (Kuro BL kind 7; ibara's 2P side)
		local two
		if blk then two = (kind & 4) ~= 0 else two = (side & 1) ~= 0 end
		return BLAST_CIRC[two and 1 or 0][power]
	elseif kind == 4 or kind == 5 then -- shards, the largest delay
		return 3 * power + 82
	end
	return 5 * power + 79 -- 6: shards all round
end

local function blast_power(bombs, gauge) return (bombs > 0 or gauge >= 40) and 40 or gauge end

local SHOT_TYPES = {} -- the side's shot records' types this frame (hadou_read -> bomb_read)
local bm_sync = true -- the next bomb_read only records the types and the stock (a state load, the start)
local LOG_TAG = tostring({}):sub(-6) -- this copy of the layout's (the window's and the snapshot target's both read)

local function bomb_read(q, types, logic)
	local spent = q.bombs < q.bm_pb or (q.bombs == q.bm_pb and q.frags < q.bm_pf)
	local proj, flash, hadou = false, false, false
	local was_t = q.bm_type
	for k = 0, 127 do
		local t, was = types[k], was_t[k]
		if t >= 3 and t <= 8 and not (was >= 3 and was <= 8) then proj = true end
		if t >= 9 and t <= 10 and was ~= t then flash = true end
		if (t == 1 or t == 2) and was ~= t then hadou = true end
		was_t[k] = t > 0xFE and 0xFF or t
	end
	local power = blast_power(q.bm_pb, q.bm_pf)
	q.bm_pb, q.bm_pf = q.bombs, q.frags
	if bm_sync then return end
	if flash and not hadou and (spent or (proj and not q.bm_on)) then
		q.bm_on = true
		q.bm_start = logic
		q.bm_len = blast_len(M.xtc, q.ship & 7, power, q.side)
		if s.run then -- not the demos' (gadgets.c's log line; MAME prints it with -verbose)
			emu.print_verbose(string.format("GADGETS[%s]: BLAST %dP, KIND %d, POWER %d = %d GAME FRAMES (%s, LOGIC %d)",
			                                LOG_TAG, q.side + 1, q.ship & 7, power, q.bm_len,
			                                spent and "STOCK SPENT" or "RECORDS", logic))
		end
	end
	if not q.bm_on then return end
	q.bm_frames = ((logic - q.bm_start) & 0xFFFF) + 1
	if q.bm_frames >= q.bm_len then
		q.bm_on = false
		q.bm_last = q.bm_len
		if s.run then
			emu.print_verbose(string.format("GADGETS[%s]: BLAST %dP OVER AT LOGIC %d", LOG_TAG, q.side + 1, logic))
		end
	end
end

local function inv_read(q) -- frames of invincibility left (gadgets.c inv_read)
	local r = M.player + q.side * M.p2
	local c = rd8(r + M.inv)
	local v = 0
	if (be32(r) & 0xCC000000) == 0xCC000000 and c ~= 0 and not (M.inv_frozen ~= 0 and be32(M.inv_frozen) ~= 0) then
		v = c - 1
	end
	if v > q.inv then q.inv_max = v end
	q.inv = v
end

local function bullets_read() -- the enemy bullets on screen (gadgets.c bullets_read)
	if not s.run then return 0 end
	local cam = s32(be32(M.camera))
	local n = 0
	for k = 0, 255 do
		local a = M.bullets + k * 0x54
		if (be32(a) & 0x10004000) == 0x10000000 then
			local x = asr(s32(be32(a + 0x28)), 16)
			local y = asr(s32(be32(a + 0x2C)) - cam, 16)
			if x >= 0 and x < 320 and y >= 0 and y < 240 then n = n + 1 end
		end
	end
	return n
end

local function stages_frame() -- SCORE BREAKDOWN (gadgets.c stages_frame)
	local b = rd8(M.stage)
	local sc = pl[s.side].score
	local i = (b >= 2 and b < 8) and b - 2 or -1
	if M.opening ~= 0 and rd8(M.opening) == 0 then i = -1 end -- test 89: Kuro BL's opening
	if b >= 8 and b < 14 and M.modes and s.mode == 2 then i = b - 2 end
	if not s.run then
		if st.out < GD_RUN_GAP then
			st.out = st.out + 1
		else
			-- the run is over: test 71's in cleared; test 87 (user: "score breakdown should be zeroed out after a run
			-- is over"): the table emptied, the next run's start still a new run's (zeroed)
			pl[0].inrun, pl[1].inrun, pl[0].continued, pl[1].continued = false, false, false, false
			pl[0].bm_last, pl[1].bm_last, pl[0].bm_on, pl[1].bm_on = 0, 0, false, false -- test 97
			if st.idx >= 0 then
				for k = 0, ST_N - 1 do st.score[k], st.played[k], st.cont[k] = 0, false, false end
				st.idx = -1
				st.zeroed = true
			end
			st.void = false -- C 749: after GD_RUN_GAP, outside st.idx >= 0 if
		end
		return
	end
	if i < 0 then return end
	-- new-run block (C 757-765)
	if i < st.idx or (st.out >= GD_RUN_GAP and (st.idx >= 0 or st.zeroed)) then
		for k = 0, ST_N - 1 do st.score[k], st.played[k], st.cont[k] = 0, false, false end
		st.idx = -1
		st.zeroed = false
		if st.out >= GD_RUN_GAP then st.void = false end -- C 764-765: conditional
		pl[0].continued, pl[1].continued = false, false -- test 83: a new run
	end
	-- void block (C 767-776): placed right after new-run block, before st.out = 0
	if st.void then
		for k = 0, ST_N - 1 do st.score[k], st.played[k], st.cont[k] = 0, false, false end
		st.out = 0
		st.idx = i
		st.start, st.last = sc, sc -- Lua: no chained assignment
		st.base = 0
		return
	end
	st.out = 0
	if i ~= st.idx then
		st.idx, st.start, st.base = i, sc, 0
		st.played[i] = true
	elseif sc < st.last then -- a continue
		st.base = st.score[i]
		st.start = sc
		st.cont[i] = true
	end
	st.last = sc
	st.score[i] = st.base + (sc - st.start)
end

local port_d, port_l, port_c

-- MANUAL starts again from 0: the shot presses counted so far and the highest rate (test 82, user: "fix it to stay at
-- the maximum rate it has reached ... reset it to 0 after a death")
local function rapid_reset(q)
	q.shot_n, q.shot_max = 0, 0
	for k = 0, 59 do q.shot_hist[k] = 0 end
end

-- what gadgets_state_load forgets (gadgets.c): here at a MAME state load (the logic-frame counter jumps) or a reset
-- test 118: st.void is set at the load line in gadgets_frame
local function forget()
	s.rank_n, s.fall_left = 0, 0
	for p = 0, 1 do
		local q = pl[p]
		rapid_reset(q)
		q.state, q.inrun, q.continued, q.score_last = 0, false, false, 0
		q.bm_on = false -- test 97: the records are taken as they are
	end
	bm_sync = true
	s.boss, s.boss_left, s.cand, s.cand_n = -1, -1, -1, 0
	bossclock_reset()
end

-- test 81: a game option (the service menu's DIFFICULTY, EXTEND, PLAYER COUNTS) not at its factory default; read once
-- the game has booted (main.c dip_changed)
local function dip_changed()
	if rd8(M.scene) == 0 then return false end
	for i = 1, #M.dips, 2 do
		if rd8(M.dips[i]) ~= M.dips[i + 1] then return true end
	end
	return false
end

local function gadgets_frame(live)
	if not mem or not M then return end
	do -- one logic frame a vblank at most, none under slowdown: anything else is a state load
		local logic = be32(M.logic) >> 16
		if s.shot_logic >= 0 and ((logic - s.shot_logic) & 0xFFFF) > 2 then
			if live then st.void = true end -- test 118: a save-state load in the live copy (the snapshot copy only reads RAM at a snapshot, its counter always jumps)
			forget()
		end
	end
	s.booted = s.booted or rd8(M.scene) ~= 0 -- test 89
	s.boot = not s.booted
	s.dip_red = dip_changed()
	s.rank = be32(M.rank)
	s.rank_pct = s.rank >= 0x1000000 and 0 or ((0x1000000 - s.rank) * 1000000) >> 24
	do
		local have = s.rank_n >= GD_RANK_SPAN
		local d = have and s.rank_pct - s.rank_hist[(s.rank_n + GD_RANK_SPAN - 1) % GD_RANK_SPAN] or 0
		if d <= -10000 then -- a fall of 1% or more in one frame (a death)
			s.fall = d
			s.fall_left = GD_RANK_HOLD
		elseif s.fall_left > 0 then
			s.fall_left = s.fall_left - 1
		end
		s.rank_hist[s.rank_n % GD_RANK_SPAN] = s.rank_pct
		s.rank_n = s.rank_n + 1
	end
	local on = rd8(M.game_on)
	s.demo = rd8(M.consec) == 1
	-- test 82 (user: "the status gadget turns on and off occasionally during attract screens"): never in a demo
	s.run = on ~= 0 and on < 3 and (not M.run_stage or rd8(M.stage) ~= 0) and not s.demo
	local logic16 = be32(M.logic) >> 16 -- gd_input.logic
	local types = SHOT_TYPES
	for p = 0, 1 do
		local q = pl[p]
		local r = M.player + p * M.p2
		q.score = be32(M.score + p * M.p2)
		q.extend = be32(r + M.extend)
		q.lives = rd8(r + M.lives)
		q.shot = rd8(r + M.shot)
		q.shot_p = rd8(r + M.shot_p)
		q.bombs = rd8(r + M.bombs)
		q.frags = rd8(r + M.frags)
		q.ship = rd8(M.ship + p * M.p2)
		if M.options then
			for k = 0, 2 do
				q.form[k] = rd8(r + M.form + k)
				q.opt[k] = rd8(r + M.opts + k)
				q.flies[k] = q.opt[k] ~= 0xFF and be32(M.pods + p * 0x90 + k * 0x30) ~= 0
			end
		end
		if M.stock ~= 0 then
			q.weapon = rd8(r + M.weapon)
			for k = 0, 6 do q.owned[k] = be32(M.stock + k * 4) ~= 0 end
		end
		if M.xtc then
			q.xtc = asr(s32(be32(r + XTC_RAW)), 2)
			q.xtc_left = be16(r + XTC_LEFT)
			q.xtc_hold = rd8(r + XTC_HOLD)
			q.xtc_glow = rd8(r + XTC_GLOW)
			q.xtc_opts = rd8(r + XTC_OPTS)
			q.xtc_hit = (be32(r) & 0x04000000) ~= 0
		end
		-- in the run: its ship seen in play (alive or flying in) outside a demo; until the run ends
		if s.run and (be32(r) & 0xCC000000) == 0xCC000000 then q.inrun = true end
		-- test 83: a continue starts the score again from the continue count, so a fall of a side's score while it is
		-- in the run is its continue (SCORE red until the run ends)
		if s.run and q.inrun and q.score < q.score_last then q.continued = true end
		q.score_last = q.score
		-- test 82: the ship hit (+0 DC000000 alive -> E0000000 hit -> A0000000 waiting): MANUAL starts again
		do
			local stt = be32(r) >> 24
			if q.state == 0xDC and (stt == 0xE0 or stt == 0xA0) then rapid_reset(q) end
			q.state = stt
		end
		hadou_read(q, types)
		bomb_read(q, types, logic16) -- test 97
		inv_read(q)
	end
	bm_sync = false
	-- the side whose START was pressed last (PORT_C bits 4 / 5, low = down): the run's pilot before either side is in
	do
		local c = port_c and (port_c:read() & 0x30) or 0x30
		local down = ~c & s.start_last & 0x30 -- went down this frame
		if (down & 0x10) ~= 0 then s.pilot = 0 elseif (down & 0x20) ~= 0 then s.pilot = 1 end
		s.start_last = c
	end
	-- the side shown (test 88): in a run the side in it alone; neither yet (the ship select, the stage's first frames)
	-- the run's pilot; both (co-op) or outside a run, 2P when its score is ahead (a game on the 2P side alone)
	if s.run and pl[0].inrun ~= pl[1].inrun then
		s.side = pl[1].inrun and 1 or 0
	elseif s.run and not pl[0].inrun then
		s.side = s.pilot
	else
		s.side = pl[1].score > pl[0].score and 1 or 0
	end
	s.drop = rd8(M.drop) % 25
	s.medal = rd8(M.medal)
	local cons = rd8(M.consec) & 7
	s.kind, s.count, s.streak = 0, 0, 0
	for k = 0, 3 do
		local c = rd8(M.pickups + k + 8 * cons)
		if c ~= 0 then
			s.kind = k + 1
			s.count = c > 5 and 6 or c
			s.streak = c
			break
		end
	end
	s.p_streak = rd8(M.pickups + 8 * cons)
	s.bgm = rd8(M.bgm)
	s.mode = M.modes and rd8(M.mode) or -1
	boss_find()
	stages_frame()
	s.bullets = bullets_read()
	s.boss_on = M.boss_music(s.bgm)
	s.port[0] = port_d:read() & 0xFF
	s.port[1] = port_l:read() & 0xFF
	for p = 0, 1 do
		if s.port[p] ~= s.last[p] then
			s.last[p] = s.port[p]
			s.shown[p] = GD_INPUT_SHOW + GD_INPUT_FADE
			s.ctl = p -- the side last touched
		elseif s.shown[p] > 0 then
			s.shown[p] = s.shown[p] - 1
		end
	end
	-- the shot button as the game read it, once per logic frame: its presses over the last 60 logic frames
	local logic = be32(M.logic) >> 16
	if logic ~= s.shot_logic then
		s.shot_logic = logic
		for p = 0, 1 do
			local q = pl[p]
			-- test 82: a press counts only with the ship alive in a run; MANUAL = the highest count reached then
			local alive = s.run and q.state == 0xDC
			local down = (s.port[p] & 0x10) == 0
			local press = (down and not q.shot_down and alive) and 1 or 0
			q.shot_down = down
			q.shot_n = q.shot_n + press - q.shot_hist[q.shot_i]
			q.shot_hist[q.shot_i] = press
			q.shot_i = (q.shot_i + 1) % 60
			if alive and q.shot_n > q.shot_max then q.shot_max = q.shot_n end
		end
	end
	s.valid = true
end

-- ---- quads (the drawing in a block of its own, for the 200 locals) -------------------------------------------------

local nq = 0
local QS, QX0, QY0, QX1, QY1, QC = {}, {}, {}, {}, {}, {} -- each quad's sprite, canvas box, tint
local draw_all
do
local function C(r, g, b, a) return {r, g, b, a or 1} end
local WHITE, YELLOW, CYAN, GREY = C(1, 1, 1), C(1, 1, 0.38), C(0.38, 1, 1), C(0.67, 0.67, 0.67)
local RED, GREEN, MAGENTA = C(1, 0.32, 0.32), C(0.4, 1, 0.4), C(1, 0.45, 1)
local DARK, GOLD, DIM = C(0.25, 0.22, 0.25), C(0.95, 0.78, 0.15), C(0.4, 0.37, 0.4)
local GOLD_BG, RANK_RED, HADOU_RED = C(0.45, 0.32, 0.06), C(0.9, 0.08, 0.08), C(1, 0.35, 0.1)
local TRAIL_BLUE = C(0.3, 0.75, 1)
local BLAST_ON, BLAST_DIM = C(1, 0.75, 0.2), C(0.5, 0.42, 0.3) -- test 97 / 98: BLAST's bar while it lasts, after

local function fade(c, a) return {c[1], c[2], c[3], c[4] * a} end

local t_ox, t_oy, t_nx, t_ny, t_kx, t_ky = 0, 0, 0, 0, 1, 1

local function tx_set(ox, oy, nx, ny, kx, ky)
	t_ox, t_oy, t_nx, t_ny, t_kx, t_ky = ox, oy, nx, ny, kx, ky
end

local function tx_none() tx_set(0, 0, 0, 0, 1, 1) end

local function quad(id, x0, y0, x1, y1, c)
	if nq >= POOL or c[4] <= 0 then return end
	nq = nq + 1
	QS[nq] = id
	QX0[nq] = t_nx + (x0 - t_ox) * t_kx
	QX1[nq] = t_nx + (x1 - t_ox) * t_kx
	QY0[nq] = t_ny + (y0 - t_oy) * t_ky
	QY1[nq] = t_ny + (y1 - t_oy) * t_ky
	QC[nq] = c
end

local function spr(id, x, y, w, h, c) -- sprite id at x, y, w x h (0 = its own size)
	if w <= 0 then w = SW[id] end
	if h <= 0 then h = SH[id] end
	quad(id, x, y, x + w, y + h, c)
end

local function box(x, y, w, h, c)
	if w > 0 and h > 0 then quad(CS.WHITE, x, y, x + w, y + h, c) end
end

local function frame(x, y, w, h, t, c)
	box(x, y, w, t, c)
	box(x, y + h - t, w, t, c)
	box(x, y + t, t, h - 2 * t, c)
	box(x + w - t, y + t, t, h - 2 * t, c)
end

local function text(x, y, t, c, k, advance) -- the game's font at k x 8 pixels; returns the width
	local x0 = x
	if k == 2 and advance == 14 and LABEL[t] then -- a text with a picture of its own (mkmame.py): one item
		quad(LABEL[t], x, y, x + 14 * (#t - 1) + 16, y + 16, c)
		return 14 * #t
	end
	for i = 1, #t do
		local ch = t:byte(i)
		if ch > 0x20 and ch < 0x80 then spr(CS.FONT_00 + ch, x, y, 8 * k, 8 * k, c) end
		x = x + advance
	end
	return x - x0
end

local function TEXT2(x, y, t, c) return text(x, y, t, c, 2, 14) end

local function digits(base, x1, y, n, min, advance, c) -- the artwork's digits, right-aligned to x1
	local i = 0
	repeat
		x1 = x1 - advance
		spr(base + n % 10, x1, y, 0, 0, c)
		n = n // 10
		i = i + 1
	until not (i < min or n ~= 0)
end

local plate_dx, plate_dy = 0, 0 -- added to the next plates' places (test 70 / 83: under a shorter WEAPON; test 88:
                                -- CONTROLS' text plate under MUSIC with XTC FULL)

local function plate(p) -- plate p at its place, one atlas pixel per canvas pixel; the transform for its values
	if not p then return false end
	local x, y = p.x + plate_dx, p.y + plate_dy
	tx_none()
	spr(p.sprite, x, y, SW[p.sprite], SH[p.sprite], WHITE)
	tx_set(p.ox, p.oy, x, y, p.k, p.k)
	return true
end

-- test 89 (user: "during the initial rom loading, medals are at 4000"): MEDALS and BOSS only in a run or a demo
local function run_or_demo() return not s.boot and (s.run or s.demo) end

-- ---- the plates' values (gadgets.c, the 16:9 view's branches) ------------------------------------------------------

local function draw_rank()
	local R = CL.RANK
	local pct = s.rank_pct
	local whole, frac = pct // 10000, pct % 10000
	if s.boot then return end -- test 89: the boot's RAM
	box(R.x + 2, R.y + 5, (R.w - 4) * pct / 1000000, R.h - 10, RANK_RED)
	if whole >= 100 then spr(CS.DIGIT_L0 + 1, 1114, 29, 0, 0, WHITE) end
	spr(CS.DIGIT_L0 + (whole // 10) % 10, 1133, 29, 0, 0, WHITE)
	spr(CS.DIGIT_L0 + whole % 10, 1152, 29, 0, 0, WHITE)
	text(1170, 52, ".", WHITE, 1, 8)
	spr(CS.DIGIT_S0 + frac // 1000, 1175, 40, 0, 0, WHITE)
	spr(CS.DIGIT_S0 + (frac // 100) % 10, 1187, 40, 0, 0, WHITE)
	spr(CS.DIGIT_S0 + (frac // 10) % 10, 1199, 40, 0, 0, WHITE)
	spr(CS.DIGIT_S0 + frac % 10, 1211, 40, 0, 0, WHITE)
	text(1228, 49, "%", WHITE, 2, 14)
	-- its change over the last second (up = harder, red), or a fall of 1% or more (a death) for 3 s
	local d = 0
	if s.fall_left > 0 then
		d = s.fall
	elseif s.rank_n > GD_RANK_SPAN then
		d = s.rank_pct - s.rank_hist[s.rank_n % GD_RANK_SPAN]
	end
	if d ~= 0 then
		local a = math.abs(d)
		local t = string.format("%s%d.%04d", d < 0 and "-" or "+", a // 10000, a % 10000)
		TEXT2(R.x + R.w - 14 * #t - 4, R.y + R.h + 8, t, d > 0 and RED or GREEN)
	end
end

local DROP_CYCLE = {[0] = CS.DROP_SHOT, CS.DROP_MEDAL, CS.DROP_SHOT, CS.DROP_MEDAL, CS.DROP_OPTION}
local function drop_sprite(i)
	return i == 24 and CS.DROP_SHOT_LARGE or DROP_CYCLE[i % 5]
end

local function draw_drop()
	if s.boot then return end -- test 89
	for k = 0, 5 do
		local id = drop_sprite((s.drop + k) % 25)
		spr(id, 1008 + 40 * k + (33 - SW[id]) / 2, 283 + (33 - SH[id]) / 2, 0, 0, WHITE)
	end
end

local MEDAL_VALUE = {[0] = 100, 200, 300, 400, 500, 600, 700, 800, 900, 1000, 2000, 3000, 4000, 5000, 6000, 7000, 8000,
                     9000, 10000}

local function draw_medal()
	local R = CL.MEDALS
	if s.medal >= 19 or not run_or_demo() then return end
	local h = R.h - 4
	spr(CS.MEDAL_100 + s.medal, R.x + 4, R.y + 2, h, h, WHITE)
	digits(CS.DIGIT_M0, R.x + R.w - 8, R.y + (R.h - 27) / 2, MEDAL_VALUE[s.medal], 1, 15, WHITE)
end

local MODE_NAMES = {[0] = "NORMAL", "HARDER", "EXTENDED"}

local function ext_left() return P.extend > P.score and P.extend - P.score or 0 end
local function has_ext() return P.extend ~= 0 and P.extend < M.ext_none end

local function status_ship(x, y, k, adv)
	local m
	if s.mode >= 0 then
		m = s.mode < 3 and MODE_NAMES[s.mode] or ""
	elseif M.kind_bit ~= 0 then
		m = (P.ship & M.kind_bit) ~= 0 and "SPREAD" or "STRAIGHT"
	else
		m = ""
	end
	x = x + text(x, y, (P.ship & M.side_bit) ~= 0 and "DYNE" or "BOND", YELLOW, k, adv) + adv
	x = x + text(x, y, "TYPE " .. string.char(65 + (P.ship & 3)), WHITE, k, adv) + adv
	return x + text(x, y, m, GREY, k, adv)
end

local function status_bombs(x, y)
	TEXT2(x, y, "BOMB", CYAN)
	TEXT2(x + 14 * 5, y, tostring(P.bombs), WHITE)
	-- the 40 fragment bars (gadgets.c: a box each, GOLD lit, DARK not) as one picture per count (mkmame.py); test 97:
	-- in WEAPON (above BLAST), no longer in STATUS
	quad(FRAG0 + (P.frags > 40 and 40 or P.frags), x + 14 * 7, y + 2, x + 14 * 7 + 163, y + 14, WHITE)
end

local function status_lives(x, y)
	TEXT2(x, y, "LIVES", CYAN)
	TEXT2(x + 14 * 6, y, tostring(P.lives), WHITE)
	if has_ext() then
		TEXT2(x + 106, y, "EXTEND", CYAN)
		TEXT2(x + 200, y, tostring(ext_left()), WHITE)
	end
end

local function inv_text()
	return P.inv > 0 and tostring(P.inv > 999 and 999 or P.inv) or "-"
end

local function draw_status()
	local x, y = CL.STATUS.x + 6, CL.STATUS.y + 6
	if not s.run then return end
	-- test 97 (user: "move the bomb count gadget" to WEAPON): three rows
	status_ship(x, y, 2, 14)
	status_lives(x, y + 20)
	TEXT2(x, y + 40, "INVINCIBLE", CYAN)
	TEXT2(x + 14 * 11, y + 40, inv_text(), P.inv > 0 and YELLOW or GREY)
	if P.inv > 0 and P.inv_max > 0 then
		box(x + 14 * 15, y + 42, 108, 12, DARK)
		box(x + 14 * 15, y + 42, 108 * (P.inv < P.inv_max and P.inv or P.inv_max) / P.inv_max, 12, CYAN)
	end
end

local function draw_score()
	local R = CL.SCORE
	if s.boot then return end -- test 89: the boot's RAM (1034707410 on the user's picture)
	-- red (test 81) with a game option not at its default, (test 83) after a continue in this run; the 360's restarts
	-- and training runs have no MAME counterpart
	digits(CS.DIGIT_L0, R.x + R.w - 10, R.y + (R.h - 40) / 2, P.score, 1, 19, (s.dip_red or P.continued) and RED or WHITE)
end

local function draw_bullets()
	local R = CL.BULLETS
	if not s.run then return end
	digits(CS.DIGIT_L0, R.x + R.w - 10, R.y + (R.h - 40) / 2, s.bullets, 1, 19, WHITE)
end

local OPT_NAMES = {[0] = "ROCKET", "BURNER", "GATLING", "HOMING", "NAPALM", "M.GUN", "5WAY"}
local function opt_name(v)
	return OPT_NAMES[v >> 1] or "-"
end

local function form_name() -- the special formation the first slot flying an option has
	for k = 0, 2 do
		local f = P.flies[k] and P.form[k] or 0
		if f == 1 then return "SEARCH"
		elseif f == 2 then return "WIDE"
		elseif f == 3 or f == 4 then return "ROLLING"
		elseif f == 5 then return "BACK" end
	end
	return nil
end

local function draw_stock(x, y) -- Kuro BL's seven weapons, owned ones lit, the current one yellow on gold
	local order = {[0] = 5, 6, 2, 0, 1, 4, 3}
	frame(x - 3, y - 3, 14 * 21 + 6, 3 * 20 + 2, 1, GREY)
	for k = 0, 6 do
		local w = order[k]
		local cx, cy = x + 14 * 7 * (k % 3), y + 20 * (k // 3)
		local n = opt_name(w * 2)
		local cur = w == P.weapon and P.owned[w]
		if cur then box(cx - 2, cy - 2, 14 * #n + 4, 20, GOLD_BG) end
		TEXT2(cx, cy, n, cur and YELLOW or (P.owned[w] and WHITE or DIM))
	end
end

local function draw_hadou(x, y)
	TEXT2(x, y, "HADOU", CYAN)
	if P.hd_phase == HD_EXPLODING then
		box(x + 14 * 7, y + 2, 140, 12, DARK)
		box(x + 14 * 7, y + 2, 140 * (P.hd_left > HD_TOTAL and HD_TOTAL or P.hd_left) / HD_TOTAL, 12, HADOU_RED)
		TEXT2(x + 14 * 7 + 148, y, tostring(P.hd_left), YELLOW)
		if P.hd_count > 1 then TEXT2(x + 14 * 7 + 148 + 14 * 3 + 4, y, "X2", WHITE) end
	elseif P.hd_phase == HD_FLYING then
		TEXT2(x + 14 * 7, y, "FLYING", WHITE)
	elseif P.hd_phase == HD_CHARGING then
		TEXT2(x + 14 * 7, y, "CHARGE", GREY)
	else
		TEXT2(x + 14 * 7, y, "-", GREY)
	end
end

-- test 83 (user: "a hadou trail duration gadget, directly below the first hadou gadget"): the frames until the side's
-- last trail piece goes, a bar of its 512 and the number as HADOU's; "+" while the Hadou still flies; "-" with none
local function draw_trail(x, y)
	TEXT2(x, y, "TRAIL", CYAN)
	if P.tr_count == 0 then
		TEXT2(x + 14 * 7, y, "-", GREY)
		return
	end
	box(x + 14 * 7, y + 2, 140, 12, DARK)
	box(x + 14 * 7, y + 2, 140 * (P.tr_left > TR_TOTAL and TR_TOTAL or P.tr_left) / TR_TOTAL, 12, TRAIL_BLUE)
	TEXT2(x + 14 * 7 + 148, y, tostring(P.tr_left), YELLOW)
	if P.tr_more then TEXT2(x + 14 * 7 + 148 + 14 * 3 + 4, y, "+", WHITE) end
end

-- test 97 (user: "a bomb frame duration gadget under weapon (above hadou bar)"): the side's bomb in game frames,
-- counting up from its first frame (yellow; test 98: the bar over its blast_len), then the last one's length (white
-- on a dim full bar); "-" before the run's first
local function draw_blast(x, y)
	local n = P.bm_on and P.bm_frames or P.bm_last
	TEXT2(x, y, "BLAST", CYAN)
	if n == 0 then
		TEXT2(x + 14 * 7, y, "-", GREY)
		return
	end
	box(x + 14 * 7, y + 2, 140, 12, DARK)
	box(x + 14 * 7, y + 2, (P.bm_on and P.bm_len > 0) and 140 * n / P.bm_len or 140, 12, P.bm_on and BLAST_ON or BLAST_DIM)
	TEXT2(x + 14 * 7 + 148, y, tostring(n), P.bm_on and YELLOW or WHITE)
end

-- RAPID (ibara): MANUAL (gadgets.c's NOW; user 2026-10-26: "rename "now" in controls gadgets to "rapid rate"", then
-- "rename "rapid rate" to "manual" as well") = the most shot button presses the game read in 60 logic frames since the
-- last respawn (0 while the ship is dead; gadgets.c's NOW showed the last 60; its AUTO is the 360 pad's AUTO SHOT: no
-- such thing here)
local function draw_rapid(x, y)
	local n = pl[CSIDE].shot_max
	TEXT2(x, y, "MANUAL", CYAN)
	TEXT2(x + 14 * 7, y, string.format("%dHZ", n), n > 0 and WHITE or GREY)
end

local function ON(name) return SHOW[name] end

-- test 149: RAPID's row on WEAPON in 16:9 always (ibara only, since M.own_plates)
local function rapid_on_weapon_row()
	return M.own_plates
end

local function draw_weapon()
	local x = CL.WEAPON5.x + 6
	local y = CL.WEAPON5.y + 6
	if not s.run then return end
	TEXT2(x, y, "SHOT", CYAN)
	for k = 0, 6 do box(x + 14 * 5 + 15 * k, y + 2, 12, 12, k <= P.shot and GOLD or DARK) end
	if P.shot <= M.shot_top then
		TEXT2(x + 14 * 5 + 15 * 7 + 6, y, string.format("+%d/%d", P.shot_p, P.shot + 1), WHITE)
	end
	if M.secret and P.shot ~= 6 then -- the full-power secret: small P picked up in a row, of 5
		local sx = x + 14 * 5 + 15 * 7 + 6 + 14 * 5
		spr(CS.POWERUP_1, sx, y, 16, 16, s.p_streak <= 5 and WHITE or fade(WHITE, 0.4))
		if s.p_streak == 5 then
			TEXT2(sx + 18, y, "MAX", YELLOW)
		elseif s.p_streak < 5 then
			TEXT2(sx + 18, y, string.format("%d/5", s.p_streak), WHITE)
		else
			TEXT2(sx + 18, y, "-", GREY)
		end
	end
	if M.options then -- ibara's options, a slot's while it flies
		local f = form_name()
		y = y + 20
		TEXT2(x, y, "L", CYAN)
		TEXT2(x + 14 * 2, y, P.flies[0] and opt_name(P.opt[0]) or "-", P.flies[0] and WHITE or GREY)
		TEXT2(x + 14 * 11, y, "R", CYAN)
		TEXT2(x + 14 * 13, y, P.flies[1] and opt_name(P.opt[1]) or "-", P.flies[1] and WHITE or GREY)
		y = y + 20
		TEXT2(x, y, "B", CYAN)
		TEXT2(x + 14 * 2, y, P.flies[2] and opt_name(P.opt[2]) or "-", P.flies[2] and WHITE or GREY)
		if f and not ON("special_formations") then TEXT2(x + 14 * 11, y, f, MAGENTA) end
	elseif M.stock ~= 0 then -- Kuro BL's weapon box, three rows
		draw_stock(x + 3, y + 23)
		y = y + 60
	end
	-- test 97: the bombs (STATUS's row before) and the bomb's length, above HADOU
	y = y + 20
	status_bombs(x, y)
	y = y + 20
	draw_blast(x, y)
	y = y + 20
	draw_hadou(x, y)
	y = y + 20
	draw_trail(x, y) -- test 83
	-- test 149: RAPID on WEAPON in 16:9 always (ibara: own_plates; MAME has no stick CONTROLS)
	if rapid_on_weapon_row() then draw_rapid(x, y + 20) end
end

local FORM_NAMES = {[0] = "SEARCH", "WIDE", "ROLLING", "BACK"}
local FORM_KINDS = {[0] = 2, 1, 3, 0} -- their items: fragment, option, medal, small P
local FORM_CODES = {[0] = {[0] = 1, 1, 1}, {[0] = 2, 2, 0}, {[0] = 3, 4, 0}, {[0] = 5, 5, 5}}
local SLOT = {[0] = "L", "R", "B"}

local function draw_formation() -- ibara's SPECIAL FORMATIONS: a row per formation and its condition
	local x = CL.FORM.x + 6
	if not s.run or s.demo then return end
	for i = 0, 3 do
		local y = CL.FORM.y + 4 + 20 * i
		local want = FORM_CODES[i]
		local mine = s.kind == FORM_KINDS[i] + 1
		local lit = mine and s.streak >= 1 and s.streak <= 5
		local already = P.flies[0] and P.flies[1] and P.flies[2] and P.form[0] == want[0] and P.form[1] == want[1] and
		                P.form[2] == want[2]
		local on = false
		for k = 0, 2 do
			if want[k] ~= 0 and P.flies[k] and P.form[k] == want[k] then on = true end
		end
		if lit then box(x - 3, y - 2, CL.FORM.w - 6, 20, GOLD_BG) end
		TEXT2(x, y, FORM_NAMES[i], lit and YELLOW or (on and MAGENTA or WHITE))
		spr(CS.POWERUP_1 + FORM_KINDS[i], x + 104, y - 1, 18, 18, lit and WHITE or fade(WHITE, 0.55))
		local t = (mine and s.streak > 5) and "-" or string.format("%d/5", mine and s.streak or 0)
		TEXT2(x + 126, y, t, lit and (s.streak == 5 and YELLOW or WHITE) or DIM)
		TEXT2(x + 175, y, "+", lit and WHITE or DIM)
		spr(CS.POWERUP_2, x + 191, y - 1, 18, 18, lit and WHITE or fade(WHITE, 0.55))
		if mine and s.streak == 5 then
			TEXT2(x + 217, y, already and "ALREADY" or "+OPTION", already and GREY or YELLOW)
		elseif mine and s.streak > 5 then
			TEXT2(x + 217, y, "MISSED", RED)
		elseif on then
			TEXT2(x + 217, y, "ON", MAGENTA)
			for k = 0, 2 do
				if want[k] ~= 0 then
					TEXT2(x + 217 + 35 + 14 * k, y, SLOT[k], (P.flies[k] and P.form[k] == want[k]) and WHITE or DIM)
				end
			end
		end
	end
end

-- Kuro BL's XTC: the graze window's half sizes with A held n frames at the rank now
local function xtc_half(n)
	local inv = s.rank < 0x1000000 and 0x1000000 - s.rank or 0
	local e = (((inv >> 3) * n) >> 3) / 65536
	return 20 + e, 15 + e
end

local function xtc_tint() -- the game's tint of its sphere: blue -> green -> red
	local q = s.rank < 0xFFFFFF and ((0xFFFFFF - s.rank) >> 16) * 2 or 0
	local r = q > 255 and q - 255 or 0
	local g = q <= 255 and q or 510 - q
	local b = q < 255 and 255 - q or 0
	return C(r / 255, g / 255, b / 255)
end

local XTC_G = 0.85
local XTC_GREEN = C(0x30 / 255, 0xF0 / 255, 0x60 / 255) -- the game's "+XTC" popup

-- test 88 (user: "update the gadget to display the center of the ship's hitbox"): the ship's hitbox against enemy
-- bullets per ship (Bond / Dyne x straight / spread), game pixels: half sizes and its centre from the player's place
-- (work/g88/blkhit/REPORT.md: 2 x 2, 2 pixels up for Bond, down for Dyne)
local XTC_HB = {[0] = {2, 2, 0, -2}, {2, 2, 0, -2}, {2, 2, 0, 2}, {2, 2, 0, 2}}

local function xtc_ship_ix()
	return ((P.ship & M.side_bit) ~= 0 and 2 or 0) + ((P.ship & M.kind_bit) ~= 0 and 1 or 0)
end

local function xtc_state() -- what the window does (SMALL's and FULL's last row) and its colour
	if not P.xtc_hit then return "-", DIM end
	if P.xtc_opts == 0 then return "NO OPTIONS", DIM end
	if P.xtc_hold <= 4 then return "HOLD SHOT", DIM end
	if P.xtc_glow ~= 0 then return "SCRATCHING", xtc_tint() end
	return "READY", WHITE
end

-- the graph at k design pixels a game pixel around the player's place gx, gy: the graze window (its fill while it
-- glows, its frame live or dim), the ship, then (test 88) the hitbox (FULL: hb_box) and its centre
local function xtc_graph(gx, gy, k, hb_box)
	local active = P.xtc_hit and P.xtc_opts ~= 0 and P.xtc_hold > 4
	local ix = xtc_ship_ix()
	local id = CS.SHIP_BOND_ST + ix
	local c = xtc_tint()
	local hb = XTC_HB[ix]
	local cx, cy, dot = gx + hb[3] * k, gy + hb[4] * k, k < 1.5 and 2 or k
	local hw, hh = xtc_half(active and P.xtc_hold or 8)
	if P.xtc_glow ~= 0 then
		box(gx - hw * k, gy - hh * k, 2 * hw * k, 2 * hh * k, fade(c, 0.45 * (P.xtc_glow > 0xC0 and 1 or P.xtc_glow / 192)))
	end
	-- the ship's centre is its picture's 20, 16 (the player's place)
	spr(id, gx - 20 * k, gy - 16 * k, SW[id] * k, SH[id] * k, P.xtc_hit and WHITE or fade(WHITE, 0.5))
	frame(gx - hw * k, gy - hh * k, 2 * hw * k, 2 * hh * k, 2, active and c or fade(c, 0.4))
	if hb_box and hb[1] > 0 then frame(cx - hb[1] * k, cy - hb[2] * k, 2 * hb[1] * k, 2 * hb[2] * k, 1, RED) end
	box(cx - dot / 2, cy - dot / 2, dot, dot, YELLOW)
end

local function xtc_size_text(x, y)
	local active = P.xtc_hit and P.xtc_opts ~= 0 and P.xtc_hold > 4
	local hw, hh = xtc_half(active and P.xtc_hold or 8)
	local w = TEXT2(x, y, string.format("%dX%d", math.floor(2 * hw + 0.5), math.floor(2 * hh + 0.5)), active and WHITE or GREY)
	TEXT2(x + 14 + w, y, "PX", GREY)
end

-- test 147/148: XTC timer gauges
-- XTC timer colours: blue at empty (t=0) to cyan at full (t=1)
local function xtc_grad(t)
	local c = {}
	c[1] = 0.15 + (0.40 - 0.15) * t -- r
	c[2] = 0.35 + (1.00 - 0.35) * t -- g
	c[3] = 1.00                      -- b
	c[4] = 1                         -- a
	return c
end

local function xtc_frac()
	return P.xtc_left >= XTC_TIMER and 1.0 or P.xtc_left / XTC_TIMER
end

-- gauge track: 1px outline around near-black backing
local function xtc_track(x0, y0, w, h)
	local dark = {0.10, 0.08, 0.10, 1}
	box(x0 - 1, y0 - 1, w + 2, h + 2, dark)
	frame(x0 - 1, y0 - 1, w + 2, h + 2, 1, fade(GREY, 0.6)) -- GREY at 0.6 alpha
end

-- frame count "%dF" centred in gauge width at y: white with 1px black outline
local function xtc_frames_label(x0, w, y)
	local black = {0, 0, 0, 1}
	local t = string.format("%dF", P.xtc_left)
	local x = math.floor(x0 + (w - 14 * #t) / 2)
	TEXT2(x - 1, y, t, black)
	TEXT2(x + 1, y, t, black)
	TEXT2(x, y - 1, t, black)
	TEXT2(x, y + 1, t, black)
	TEXT2(x, y, t, WHITE)
end

-- SMALL: horizontal gauge in number's row, drained right to left
-- Fill anchored at left; colour runs from xtc_grad(1) at x0 to xtc_grad(1 - fill/w) at x0+fill (left to right)
-- N = 8 vertical strips of fill/N width; strip j's colour = xtc_grad(1 - (fill/w) * (j + 0.5) / N)
local function draw_gauge_h(x0, y0, w, h)
	local frac = xtc_frac()
	local fill = math.floor(w * frac + 0.5)
	xtc_track(x0, y0, w, h)
	if fill > 0 then
		local N = 8
		local strip_w = fill / N
		for j = 0, N - 1 do
			local t = 1.0 - (fill / w) * (j + 0.5) / N
			local c = xtc_grad(t)
			local strip_x = x0 + j * strip_w
			box(strip_x, y0, strip_w, h, c)
		end
		-- Caller draws xtc_frames_label
	end
end

-- FULL: vertical gauge filled from bottom
-- Fill from bottom; colour runs blue xtc_grad(0) at bottom edge (y0+h) to xtc_grad(fill/h) at fill's top (y0+h-fill)
-- N = 8 horizontal strips of fill/N height, strip j counted from BOTTOM:
-- y = y0 + h - (j+1)*fill/N, colour xtc_grad((fill/h) * (j + 0.5) / N)
local function draw_gauge_v(x0, y0, w, h)
	local frac = xtc_frac()
	local fill = math.floor(h * frac + 0.5)
	xtc_track(x0, y0, w, h)
	if fill > 0 then
		local N = 8
		local strip_h = fill / N
		for j = 0, N - 1 do
			local t = (fill / h) * (j + 0.5) / N
			local c = xtc_grad(t)
			local strip_y = y0 + h - (j + 1) * strip_h
			box(x0, strip_y, w, strip_h, c)
		end
		-- Caller draws xtc_frames_label
	end
end

local function draw_xtc()
	local R = CL.XTC
	local wx, wy, ww, wh = R.x, R.y, R.w, R.h
	local gx, gy, tx = wx + 54, wy + wh / 2, wx + 112
	if not s.run or s.demo then return end
	xtc_graph(gx, gy, XTC_G, false)
	digits(CS.DIGIT_L0, wx + ww - 16, wy + 2, P.xtc > 0 and P.xtc or 0, 1, 17, P.xtc > 0 and XTC_GREEN or DIM) -- test 147: 4 digits, 17px advance
	-- test 147: SMALL's timer, horizontal gauge in the number's row, 6px right of red box, 6px left of number
	if P.xtc > 0 then
		draw_gauge_h(wx + 104, wy + 9, 133, 26)
		xtc_frames_label(wx + 104, 133, wy + 14)
	end
	xtc_size_text(tx, wy + 49) -- test 88
	local stt, sc = xtc_state()
	TEXT2(tx, wy + 69, stt, sc)
end

-- test 88 (user: "make a toggle to display the ship's full scale sprite, hitbox and scratching area, instead of a
-- smaller approximation"): XTC FULL, its 12-row plate to the left column's bottom; the graph at the game picture's own
-- scale (GAME_K canvas pixels a game pixel, through the plate's CARD_KS): the ship, the graze window, the hitbox and
-- its centre; the counter and its bar at the graph's right, the window's size and what it does under it
local function draw_xtc_full()
	local R = CL.XTCFULL
	local wx, wy, ww = R.x, R.y, R.w
	local k = GAME_K / CARD_KS -- design pixels a game pixel
	local gx, gy = wx + 2 + 52 * k, wy + 4 + 47 * k -- test 147: 2px from left edge
	local ty = wy + 12 + 94 * k
	if not s.run or s.demo then return end
	xtc_graph(gx, gy, k, true)
	-- test 147: number 6px clear of red box's right edge (4 digits); vertical gauge from 8px right of that edge to 6px in from window's right
	digits(CS.DIGIT_L0, wx + ww - 11, wy + 2, P.xtc > 0 and P.xtc or 0, 1, 17, P.xtc > 0 and XTC_GREEN or DIM)
	if P.xtc > 0 then
		local gxl = wx + 2 + 104 * k + 8
		local gxr = wx + ww - 6
		draw_gauge_v(gxl, wy + 48, gxr - gxl, 174)
		xtc_frames_label(gxl, gxr - gxl, wy + 52)
	end
	xtc_size_text(wx + 6, ty)
	local stt, sc = xtc_state()
	TEXT2(wx + 6 + 14 * 11, ty, stt, sc)
end

local function draw_music()
	local n = M.bgm_name(s.bgm)
	local x, y = CL.MUSIC.x + 6, CL.MUSIC.y + 5
	if not n or s.boot then return end -- test 89
	TEXT2(x, y, "$", MAGENTA) -- the font's 0x24 is the game's note
	TEXT2(x + 14, y, n, MAGENTA)
	if M.composer then TEXT2(x, y + 22, M.composer, GREY) end
end

local function draw_stages() -- SCORE BREAKDOWN: the loop's six stages in two columns
	local x0, y0 = CL.STAGES.x + 4, CL.STAGES.y + 4
	local loop = st.idx >= 6 and 1 or 0
	local top = 1
	for k = 0, 5 do
		local i = loop * 6 + k
		if st.played[i] and st.score[i] > top then top = st.score[i] end
	end
	for k = 0, 5 do
		local i = loop * 6 + k
		local x, y = x0 + 154 * (k // 3), y0 + 20 * (k % 3)
		local bx = loop == 1 and 46 or 18
		local name = loop == 1 and string.format("2-%d", k + 1) or tostring(k + 1)
		TEXT2(x, y, name, not st.played[i] and GREY or (st.cont[i] and RED or (loop == 1 and MAGENTA or CYAN)))
		if not st.played[i] then
			TEXT2(x + 14 * 9, y, "-", GREY)
		else
			box(x + bx, y + 1, (140 - bx) * st.score[i] / top, 14, GOLD_BG)
			local t = tostring(st.score[i])
			TEXT2(x + 14 * 10 - 14 * #t, y, t, st.cont[i] and RED or (i == st.idx and YELLOW or WHITE))
		end
	end
end

local function draw_boss()
	local R = CL.BOSS
	local tc = (s.boss_left >= 0 and s.boss_left < 30 * 60) and RED or WHITE
	local fighting = s.boss_tier < 3 or s.boss_on
	if not run_or_demo() then return end -- test 89
	if s.boss >= 0 and s.boss_max > 0 and fighting then
		local pct = (s.boss_hp * 100 + s.boss_max - 1) // s.boss_max
		local bx = R.x + 4 + 14 * 4 + 6
		local t = string.format("%d%%", pct)
		TEXT2(R.x + 4 + 14 * 4 - 14 * #t, R.y + 5, t, WHITE)
		box(bx, R.y + 5, (R.x + R.w - 2 - bx) * s.boss_hp / s.boss_max, R.h - 10, GOLD)
	end
	if s.boss >= 0 and s.boss_left >= 0 and fighting then -- MM:SS.mmm of the frames left / 60
		local ms = s.boss_left * 1000 // 60
		local sec, frac = ms // 1000, ms % 1000
		local x = 1115
		digits(CS.DIGIT_M0, x + 28, 450, (sec // 60) % 100, 2, 14, tc)
		TEXT2(x + 28, 458, ":", WHITE)
		digits(CS.DIGIT_M0, x + 28 + 12 + 28, 450, sec % 60, 2, 14, tc)
		TEXT2(x + 28 + 12 + 28 - 2, 458, ".", WHITE)
		digits(CS.DIGIT_S0, x + 28 + 12 + 28 + 7 + 36, 452, frac, 3, 12, tc)
	end
end

-- CONTROLS as text: the side's inputs as the game reads them, yellow while down; ibara's second row is RAPID's
local DIRS = {[0] = {4, 0x1D}, {1, 0x1E}, {2, 0x1F}, {8, 0x1C}} -- < ^ v >

local function draw_ctl_text()
	local v = ~s.port[CSIDE] & 0xFF
	local x, y = CL.CTLTEXT.x + 6, CL.CTLTEXT.y + 6
	for k = 0, 3 do
		spr(CS.FONT_00 + DIRS[k][2], x + 20 * k, y, 16, 16, (v & DIRS[k][1]) ~= 0 and YELLOW or DIM)
	end
	TEXT2(x + 98, y, "SHOT", (v & 0x10) ~= 0 and YELLOW or DIM)
	TEXT2(x + 98 + 14 * 5, y, "BOMB", (v & 0x20) ~= 0 and YELLOW or DIM)
	if M.own_plates then
		draw_rapid(x, y + 20)
		return
	end
	TEXT2(x, y + 20, "RAPID", (v & 0x40) ~= 0 and YELLOW or DIM)
	TEXT2(x + 98, y + 20, M.stock ~= 0 and "WEAPON" or "B4", (v & 0x80) ~= 0 and YELLOW or DIM)
end

-- test 97 (gadgets.c spr_rows, plate_rows_h / _at): a plate drawn rows rows tall (its sprite has base): 20 design
-- pixels a row more or less; mkmame.py made the picture of each height used (ROWPIC: the sprite's top and bottom
-- rows kept, the plain rows between repeated or cut); returns its height
local function rows_h(p, base, rows)
	return SH[p.sprite] + (rows - base) * 20 * p.k
end

local function plate_rows_at(p, base, rows, xr, y) -- its top right at xr, y; the transform for its values (plate's)
	local id = p.sprite
	local w, h = SW[id], rows_h(p, base, rows)
	local x = xr - w
	local pic = ROWPIC[id] and ROWPIC[id][rows]
	tx_none()
	if pic and math.abs(h - SH[id]) >= 0.5 then quad(pic, x, y, x + w, y + h, WHITE) else spr(id, x, y, w, h, WHITE) end
	tx_set(p.ox, p.oy, x, y, p.k, p.k)
	return h
end

-- WEAPON's rows: SHOT; ibara's L / R and B (2), Kuro BL's weapon box (3); BOMB, BLAST (test 97), HADOU, TRAIL; ibara's
-- RAPID unless CONTROLS' text plate has it
local function weapon_rows()
	local n = 1 + 4
	if M.options then n = n + 2 elseif M.stock ~= 0 then n = n + 3 end
	-- test 149: RAPID on WEAPON in 16:9 always (ibara: own_plates; MAME has no stick CONTROLS)
	if rapid_on_weapon_row() then n = n + 1 end
	return n
end

draw_all = function() -- gadgets_draw's 16:9 one-player branch
	P = pl[s.side]
	CSIDE = s.ctl
	if ON("rank") and plate(PLATES.RANK) then draw_rank() end
	if ON("next_drop") and plate(PLATES.DROP) then draw_drop() end
	if ON("medals") and plate(PLATES.MEDALS) then draw_medal() end
	if ON("bullets") and plate(PLATES.BULLETS) then draw_bullets() end
	-- test 97 / 147 (gadgets.c wide_col): SCORE, STATUS (three rows) and WEAPON (its rows) down the left column, 2 apart, then
	-- SPECIAL FORMATIONS / XTC under WEAPON; places for every gadget on (one turned off leaves its room to the
	-- artwork). XTC FULL (test 88): no gaps, its plate ending at the canvas's bottom, the column moved up as much as it
	-- needs (SCORE too, at most to the top)
	-- test 147/148: same rows in SMALL and FULL; xtc = M.xtc (Kuro BL XTC on); OFF uses SMALL's places
	local gap = 2 -- WIDE_GAP = 2 ALWAYS (test 147 removed "xfull ? 0")
	local xfull = M.xtc and ON("xtc") and ON("xtc_full") -- only for choosing draw_xtc_full vs draw_xtc
	local sr = PLATES.STATUS.x + SW[CS.PLATE_STATUS]
	local status_y = PLATES.STATUS.y
	local weapon_y = status_y + rows_h(PLATES.STATUS, 4, 3) + gap
	local wrows = weapon_rows()
	local below_y = weapon_y + rows_h(PLATES.WEAPON6, 6, wrows) + gap
	-- test 148: lift for both SMALL and FULL (M.xtc, whether or not ON("xtc"))
	local over = M.xtc and below_y + SH[CS.PLATE_XTCFULL] - H or 0
	if over > 0 then
		local dy = -(over > PLATES.SCORE.y and PLATES.SCORE.y or over)
		plate_dy = dy
		status_y, weapon_y, below_y = status_y + dy, weapon_y + dy, below_y + dy
	end
	if ON("score") and plate(PLATES.SCORE) then draw_score() end
	plate_dy = 0
	if ON("status") then
		plate_rows_at(PLATES.STATUS, 4, 3, sr, status_y)
		draw_status()
	end
	if ON("weapon") then
		plate_rows_at(PLATES.WEAPON6, 6, wrows, sr, weapon_y)
		draw_weapon()
	end
	if ON("boss") and plate(PLATES.BOSS) then draw_boss() end
	if ON("score_breakdown") and plate(PLATES.STAGES) then draw_stages() end
	if ON("music") and plate(PLATES.MUSIC) then draw_music() end
	plate_dy = below_y - PLATES.FORM.y
	if M.own_plates and ON("special_formations") and plate(PLATES.FORM) then draw_formation() end
	-- XTC FULL/SMALL at column bottom
	if xfull and plate(PLATES.XTCFULL) then
		draw_xtc_full()
	elseif M.xtc and ON("xtc") and plate(PLATES.XTC) then
		draw_xtc()
	end
	plate_dy = 0
	-- CONTROLS text plate placement (C's text-plate path):
	-- if M.xtc then plate_dx/plate_dy = CTL_UNDER_MUSIC_X/Y - PLATES.CTLTEXT.x/y end
	-- if ON("controls") and plate(PLATES.CTLTEXT) then draw_ctl_text() end
	-- plate_dx, plate_dy = 0, 0
	if M.xtc then
		plate_dx = CTL_UNDER_MUSIC_X - PLATES.CTLTEXT.x
		plate_dy = CTL_UNDER_MUSIC_Y - PLATES.CTLTEXT.y
	end
	if ON("controls") and plate(PLATES.CTLTEXT) then draw_ctl_text() end
	plate_dx, plate_dy = 0, 0
	tx_none()
end
end -- the drawing

-- ---- MAME: the pool, the hooks ------------------------------------------------------------------------------------

local view, bg
local items = {}
local IS, IB, IC = {}, {}, {}        -- each item's state, bounds and colour objects (what its callbacks return)
local bounds_cb, color_cb = {}, {}   -- and the callbacks
local IX0, IY0, IX1, IY1 = {}, {}, {}, {} -- the canvas box its bounds object holds
local used = 0                        -- items holding a quad at the last draw
-- MAME loads the layout once per render target (the window's, the hidden one snapshots use): each copy reads RAM only
-- while its view is drawn (a draw after a gap reads once first)
local frames, drawn = 0, -1000
local DRAWN_GAP = 120
local HIDDEN, CLEAR
local colours = {}
local norm = {x = 0, y = 0, sx = 1 / W, sy = 1 / H}

local function colour(c) -- one render_color object per tint (quantised to 1/255), kept on the tint's table too
	if c.o then return c.o end
	local r, g, b, a = math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5),
	                   math.floor(c[4] * 255 + 0.5)
	local key = ((a * 256 + r) * 256 + g) * 256 + b
	local o = colours[key]
	if not o then
		o = emu.render_color(a / 255, r / 255, g / 255, b / 255)
		colours[key] = o
	end
	c.o = o
	return o
end

local function flush()
	local b = bg.bounds -- the background covers the canvas: design pixels -> the view's normalised space
	local nx, ny, sx, sy = b.x0, b.y0, (b.x1 - b.x0) / W, (b.y1 - b.y0) / H
	local moved = nx ~= norm.x or ny ~= norm.y or sx ~= norm.sx or sy ~= norm.sy
	if moved then norm.x, norm.y, norm.sx, norm.sy = nx, ny, sx, sy end
	for i = 1, nq do
		local x0, y0, x1, y1 = QX0[i], QY0[i], QX1[i], QY1[i]
		if moved or x0 ~= IX0[i] or y0 ~= IY0[i] or x1 ~= IX1[i] or y1 ~= IY1[i] then
			IX0[i], IY0[i], IX1[i], IY1[i] = x0, y0, x1, y1
			IB[i] = emu.render_bounds(nx + x0 * sx, ny + y0 * sy, nx + x1 * sx, ny + y1 * sy)
		end
		IC[i] = colour(QC[i])
		if IS[i] ~= QS[i] then
			IS[i] = QS[i]
			items[i]:set_state(QS[i])
		end
	end
	-- only the items holding a quad have callbacks (MAME calls each item's every frame): given as the count grows,
	-- taken back (the item blank at its 1x1 place) as it shrinks
	for i = used + 1, nq do
		items[i]:set_bounds_callback(bounds_cb[i])
		items[i]:set_color_callback(color_cb[i])
	end
	for i = nq + 1, used do
		local it = items[i]
		IX0[i] = nil
		it:set_bounds_callback(nil)
		it:set_color_callback(nil)
		IS[i] = CS_BLANK
		it:set_state(CS_BLANK)
	end
	used = nq
end

file:set_resolve_tags_callback(function()
	local name = machine.system.name
	view = file.views["GADGETS"]
	if not view then return end
	bg = view.items["bg"]
	local warn = view.items["warn"]
	M = MAPS[name]
	if not M or (GAME_ART == "ibarablk") ~= (M == map_blk) then
		M = nil
		warn:set_state(2) -- a set this artwork has no addresses for (ibarablka, ...)
		return
	end
	warn:set_state(0)
	emu.print_verbose("GADGETS: " .. name .. " (" .. GAME_ART .. "'s artwork)")
	mem = machine.devices[":maincpu"].spaces["program"]
	port_d = machine.ioport.ports[":PORT_D"]
	port_l = machine.ioport.ports[":PORT_L"]
	port_c = machine.ioport.ports[":PORT_C"]
	HIDDEN = emu.render_bounds(0, 0, 0, 0)
	CLEAR = emu.render_color(0, 0, 0, 0)
	for i = 1, POOL do
		local it = view.items["q" .. (i - 1)]
		items[i] = it
		IS[i], IB[i], IC[i] = CS_BLANK, HIDDEN, CLEAR
		it:set_state(CS_BLANK)
		bounds_cb[i] = function() return IB[i] end
		color_cb[i] = function() return IC[i] end
	end
	view:set_prepare_items_callback(function()
		if frames - drawn > DRAWN_GAP then gadgets_frame(false) end
		drawn = frames
		nq = 0
		if s.valid then draw_all() end
		flush()
	end)
end)

return {
	frame = function()
		frames = frames + 1
		if frames - drawn <= DRAWN_GAP then gadgets_frame(true) end
	end,
	reset = function()
		s.valid = false
		s.shot_logic = -1
		s.booted, s.pilot = false, 0
		st.idx, st.out, st.zeroed = -1, 0, false
		st.void = false
		forget()
	end,
}
