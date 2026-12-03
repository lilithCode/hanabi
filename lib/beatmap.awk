# Turns raw audio into a hanabi map.
# Input: lines of "low mid high" samples at 11000 Hz (from ffmpeg + od).
# Vars: title, artist, audio
# Finds the tempo, then places notes on the beat grid where the drums hit.

BEGIN { W = 110 } # 10 ms windows

{
	i = int((NR - 1) / W)
	E[1, i] += $1 * $1
	E[2, i] += $2 * $2
	E[3, i] += $3 * $3
}

function qsort(A, V, lo, hi,    i, last, t) {
	if (lo >= hi) return
	last = lo
	for (i = lo + 1; i <= hi; i++)
		if (V[A[i]] > V[A[lo]]) { last++; t = A[last]; A[last] = A[i]; A[i] = t }
	t = A[lo]; A[lo] = A[last]; A[last] = t
	qsort(A, V, lo, last - 1)
	qsort(A, V, last + 1, hi)
}

# onset strength near frame t (allows 1 frame of slop)
function at(t,    r, v) {
	r = int(t + .5)
	v = C[r]
	if (C[r - 1] > v) v = C[r - 1]
	if (C[r + 1] > v) v = C[r + 1]
	return v
}

# How well the onset peaks line up with a beat grid at this tempo.
# Sums the peaks as unit vectors around a circle (one turn per beat),
# plus the same for 8th notes. Sets ANG to the beat phase.
function phase(bpm,    k, w, a, c1, s1, c2, s2, p) {
	p = 6000 / bpm
	w = 2 * 3.14159265 / p
	c1 = s1 = c2 = s2 = 0
	for (k = 1; k <= np; k++) {
		a = pt[k] * w
		c1 += pw[k] * cos(a); s1 += pw[k] * sin(a)
		c2 += pw[k] * cos(2 * a); s2 += pw[k] * sin(2 * a)
	}
	ANG = atan2(s1, c1)
	return sqrt(c1 * c1 + s1 * s1) + .5 * sqrt(c2 * c2 + s2 * s2)
}

# move a grid time onto the strongest real hit within 4 frames (40 ms)
function snap(t,    r, k, m, d) {
	r = int(t + .5); m = r
	for (k = r - 4; k <= r + 4; k++) if (C[k] > C[m]) m = k
	if (C[m] < CMEAN * 2.5) return t
	d = C[m - 1] - 2 * C[m] + C[m + 1]
	return m + (d ? .5 * (C[m - 1] - C[m + 1]) / d : 0)
}

function band(b, s,    t, r, k, v) {
	t = PH + s * P / 4
	r = int(t + .5)
	v = 0
	for (k = r - 2; k <= r + 2; k++) if (O[b, k] > v) v = O[b, k]
	return v
}

function place(name, grid, nps, gap, chords,    s, n, cnt, want, k, j, ok, lane, prev, lastS, d, best, sc, t) {
	delete pickd
	n = 0
	for (s = S0; s <= S1; s++) if (s % grid == 0 && ST[s] > 0) ord[++n] = s
	qsort(ord, ST, 1, n)
	want = int(nps * (N / 100))
	cnt = 0
	for (k = 1; k <= n && cnt < want; k++) {
		s = ord[k]
		ok = 1
		for (j = s - gap + 1; j < s + gap; j++) if (j in pickd) { ok = 0; break }
		if (ok) { pickd[s] = 1; cnt++ }
	}
	print "[" name "]"
	prev = -1; lastS = -99
	for (k = 0; k < 4; k++) recent[k] = 0
	for (s = S0; s <= S1; s++) {
		if (!(s in pickd)) continue
		# bass leans left, hi-hats lean right, but lanes used lately cost more
		d = DOM[s]
		best = 1e9
		for (k = 0; k < 4; k++) {
			sc = recent[k]
			if (d == 1 && k > 1) sc += 1.1
			if (d == 2 && (k == 0 || k == 3)) sc += .6
			if (d == 3 && k < 2) sc += 1.1
			if (k == prev) sc += (s - lastS <= 1) ? 100 : 1.5
			sc += ((s * 31 + k * 17) % 7) / 10
			if (sc < best) { best = sc; lane = k }
		}
		for (k = 0; k < 4; k++) recent[k] *= .7
		recent[lane] += 1
		t = snap(PH + s * P / 4)
		printf "%d %d\n", t * 10, lane
		if (chords && s % 16 == MEASURE && ST[s] >= HIGH && 3 - lane != lane)
			printf "%d %d\n", t * 10, 3 - lane
		prev = lane; lastS = s
	}
}

END {
	N = i + 1
	if (N < 500) { print "song too short" > "/dev/stderr"; exit 1 }

	# onset strength per band: rise in log energy over the last few frames
	for (b = 1; b <= 3; b++) {
		m = 0
		for (t = 0; t < N; t++) m += E[b, t]
		m = m / N + 1
		for (t = 0; t < N; t++) Lg[t] = log(E[b, t] + m * .01)
		sum = 0
		for (t = 3; t < N; t++) {
			v = Lg[t] - (Lg[t - 1] + Lg[t - 2] + Lg[t - 3]) / 3
			O[b, t] = v > 0 ? v : 0
			sum += O[b, t]
		}
		sum = sum / N + 1e-9
		for (t = 0; t < N; t++) O[b, t] /= sum
	}
	for (t = 0; t < N; t++) C[t] = O[1, t] * 1.2 + O[2, t] + O[3, t] * .8

	# onset peaks with sub-frame timing, used for the exact tempo
	m = 0
	for (t = 0; t < N; t++) m += C[t]
	m /= N
	CMEAN = m
	np = 0
	for (t = 2; t < N - 2; t++) {
		if (C[t] > m * 1.5 && C[t] >= C[t - 1] && C[t] > C[t + 1]) {
			d = C[t - 1] - 2 * C[t] + C[t + 1]
			pt[++np] = t + (d ? .5 * (C[t - 1] - C[t + 1]) / d : 0)
			pw[np] = C[t]
		}
	}

	# tempo: scan 70 to 200 bpm for where the peaks line up best,
	# leaning a little towards common tempos. "bpm" can be passed in to skip this.
	if (bpm + 0 > 0) BPM = bpm + 0
	else {
		best = -1
		for (t = 70; t <= 200; t += .1) {
			x = log(t / 130) / log(2) / .9
			s = phase(t) * exp(-.5 * x * x)
			if (s > best) { best = s; BPM = t }
		}
		lo = BPM - .15; hi = BPM + .15; best = -1
		for (t = lo; t <= hi; t += .005) { s = phase(t); if (s > best) { best = s; BPM = t } }
	}
	if (probe != "") { n = split(probe, pb, " "); for (k = 1; k <= n; k++) printf "probe %s %.1f\n", pb[k], phase(pb[k]) > "/dev/stderr" }
	best = phase(BPM)
	# music is usually made at a round tempo
	r = int(BPM + .5)
	if (phase(r) >= best * .96) BPM = r
	else if (phase(int(BPM * 2 + .5) / 2) >= best * .96) BPM = int(BPM * 2 + .5) / 2
	phase(BPM)
	P = 6000 / BPM
	PH = ANG / (2 * 3.14159265) * P
	while (PH < 0) PH += P
	while (PH >= P) PH -= P

	# which of the 4 beats is the first of the bar: the one with most kick
	best = -1
	for (k = 0; k < 4; k++) {
		s = 0
		for (t = PH + k * P; t < N - 2; t += 4 * P) s += O[1, int(t + .5)]
		if (s > best) { best = s; MEASURE = k * 4 }
	}

	# strength of every 16th-note slot, with a bonus for strong beats
	S0 = int((150 - PH) / (P / 4)) + 1 # skip the first 1.5 s
	S1 = int((N - 80 - PH) / (P / 4))
	n = 0
	for (s = S0; s <= S1; s++) {
		bl = band(1, s) * 1.2; bm = band(2, s); bh = band(3, s) * .8
		v = bl + bm + bh
		w = (s % 4 == 0) ? 1.25 : (s % 2 == 0) ? 1.1 : .85
		ST[s] = v * w
		DOM[s] = (bl >= bm && bl >= bh) ? 1 : (bm >= bh) ? 2 : 3
		all[++n] = s
	}
	qsort(all, ST, 1, n)
	HIGH = ST[all[int(n * .12) + 1]]

	printf "title %s\nartist %s\naudio %s\n", title, artist, audio
	printf "bpm %g\noffset %d\nlength %d\n", BPM, PH * 10, N * 10
	place("easy", 2, 1.7, 3, 0)
	place("normal", 2, 3.0, 2, 1)
	place("hard", 1, 4.8, 1, 1)
}
