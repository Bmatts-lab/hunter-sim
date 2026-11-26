import miniaudio, array, math, wave, random, os
SR = 32000
OUT = "../project/assets/sounds/"
def load(f):
    d = miniaudio.decode_file(f, output_format=miniaudio.SampleFormat.SIGNED16, nchannels=1, sample_rate=SR)
    return [x / 32768.0 for x in d.samples]
def fade(a, fin, fout):
    n = len(a); ni = int(fin * SR); no = int(fout * SR)
    for i in range(min(ni, n)): a[i] *= i / ni
    for i in range(min(no, n)): a[n - 1 - i] *= i / no
    return a
def norm(a, peak=0.9):
    m = max(1e-6, max(abs(x) for x in a)); return [x * peak / m for x in a]
def rmsnorm(a, target_db):
    r = math.sqrt(sum(x * x for x in a) / len(a)) + 1e-9; g = 10 ** (target_db / 20) / r
    return [max(-0.98, min(0.98, x * g)) for x in a]
def hp(a, fc):
    c = math.exp(-2 * math.pi * fc / SR); y = 0.0; p = 0.0; o = []
    for x in a: y = c * (y + x - p); p = x; o.append(y)
    return o
def lp(a, fc):
    k = 1 - math.exp(-2 * math.pi * fc / SR); y = 0.0; o = []
    for x in a: y += k * (x - y); o.append(y)
    return o
def save(name, a):
    w = wave.open(OUT + name + ".wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(array.array("h", [int(max(-1, min(1, x)) * 32767) for x in a]).tobytes()); w.close()
    print("%-16s %.1fs" % (name, len(a) / SR))
def clip(src, t0, t1, name, fin=0.05, fout=0.25, hpf=120, peak=0.9):
    a = load(src)[int(t0 * SR):int(t1 * SR)]
    if hpf: a = hp(a, hpf)
    save(name, norm(fade(a, fin, fout), peak))
def loop(src, t0, t1, name, db, xf=2.0, hpf=80, lpf=0):
    a = load(src)[int(t0 * SR):int(t1 * SR)]
    if hpf: a = hp(a, hpf)
    if lpf: a = lp(a, lpf)
    n = int(xf * SR); body = a[n:]
    for i in range(n):           # crossfade the head into the tail so the loop point is seamless
        t = i / n; body[len(body) - n + i] = body[len(body) - n + i] * (1 - t) + a[i] * t
    save(name, rmsnorm(body, db))
def steps(src, prefix, count, win=0.34):
    a = hp(load(src), 150)
    hop = SR // 200
    env = [math.sqrt(sum(x * x for x in a[i:i + hop]) / hop) for i in range(0, len(a) - hop, hop)]
    sm = [sum(env[max(0, i - 2):i + 3]) / 5 for i in range(len(env))]
    srt = sorted(sm); thr = srt[len(srt) // 3] + (srt[int(len(srt) * 0.97)] - srt[len(srt) // 3]) * 0.35
    ons = []; i = 0
    while i < len(sm):
        if sm[i] > thr: ons.append(i); i += 90
        else: i += 1
    cand = []
    for o in ons:
        s0 = max(0, o * hop - int(0.02 * SR)); seg = a[s0:s0 + int(win * SR)]
        if len(seg) < int(win * SR): continue
        e = math.sqrt(sum(x * x for x in seg) / len(seg)); pk = max(abs(x) for x in seg)
        cand.append((e, pk / e, seg))
    cand.sort(key=lambda c: c[0]); mid = len(cand) // 2
    pick = sorted(cand[max(0, mid - count):mid + count], key=lambda c: c[1])[:count]   # typical loudness, least "snappy"
    for k, (e, cr, seg) in enumerate(pick):
        save("%s%d" % (prefix, k), rmsnorm(fade(seg, 0.008, 0.14), -22))
    print(prefix, len(ons), "onsets")

steps("raw3/walk_grass.wav", "step_grass_", 8)
steps("raw3/walk_leaves.wav", "step_leaf_", 5)
N = "raw/yell-"
clip(N + "ElkBugle1.mp3", 2.6, 9.2, "elk_bugle_0")
clip(N + "ElkBugle2.mp3", 1.9, 5.2, "elk_bugle_1")
clip(N + "ElkBugle2.mp3", 12.6, 16.4, "elk_bugle_2")
clip(N + "YELLElkBullandCows20151018T012.mp3", 116.6, 122.2, "elk_bugle_3")
clip(N + "YELLElkBullandCows20151018T012.mp3", 154.6, 160.2, "elk_bugle_4")
clip(N + "YELLMJ23ElkCalf20051116.mp3", 0.15, 2.3, "elk_mew_0")
clip(N + "YELLMJ23ElkCalf20051116.mp3", 3.3, 5.7, "elk_mew_1")
clip(N + "Coyotes.mp3", 9.0, 31.5, "coyote", 1.0, 2.5)
clip(N + "YELLMJ23200837redfox.mp3", 0.35, 1.3, "fox_0")
clip(N + "YELLMJ23200837redfox.mp3", 7.3, 8.3, "fox_1")
clip(N + "YELLWolvesDec252013.mp3", 0.3, 10.5, "wolves_0", 0.5, 2.0)
clip(N + "YELLWolvesDec252013.mp3", 15.5, 23.5, "wolves_1", 0.5, 2.0)
clip(N + "YELLSGYredsquirrel2004320.mp3", 2.3, 7.2, "squirrel", 0.05, 0.4, 400)
clip(N + "YELLTSOL20160506SM3.mp3", 2.0, 8.2, "solitaire", 0.2, 0.5, 800)
clip("raw2/owl_barred.mp3", 1.7, 4.0, "owl", 0.3, 0.6, 150)
clip("raw2/raven.mp3", 3.7, 9.2, "raven", 0.2, 0.5, 300)
clip("raw2/grouse_drum.mp3", 3.6, 11.6, "grouse", 0.3, 0.6, 0)
clip("raw2/woodpecker.ogg", 0.5, 4.2, "woodpecker", 0.1, 0.3, 300)
clip("raw2/robin.mp3", 32.4, 35.7, "robin", 0.15, 0.4, 800)
clip("raw3/turkey.ogg", 4.7, 7.3, "turkey", 0.1, 0.4, 300)
clip(N + "040201LowerGeyserBasinWindInTreesBinaural01011.mp3", 88.0, 122.0, "wind_gust", 8.0, 10.0, 60)
loop(N + "YELLDawnChorus.mp3", 0.5, 61.5, "amb_dawn", -30, 2.0, 500)
loop(N + "030401GeyserHillStreamOffBoardwalkBackgroundGeyserRumblesAndWindBinaural0101.mp3", 1.0, 41.0, "amb_stream", -26, 2.0, 200)

# rifle shot: recorded muzzle crack (slowed 18% for a heavier report) + low boom + valley echo tail
g = load("raw3/gun9mm.wav"); slow = []
for i in range(int(len(g) * 1.18) - 2):
    p = i / 1.18; j = int(p); f = p - j; slow.append(g[j] * (1 - f) + g[j + 1] * f)
random.seed(4); n = int(3.2 * SR); out = [0.0] * n; y1 = 0.0; y2 = 0.0
for i in range(n):
    t = i / SR
    cut = 3500 * math.exp(-t * 2.2) + 160; k = 1 - math.exp(-2 * math.pi * cut / SR)
    y1 += k * (random.uniform(-1, 1) - y1); y2 += k * (y1 - y2)
    boom = math.sin(2 * math.pi * (38 + 40 * math.exp(-t * 9)) * t) * math.exp(-t * 6.5) * 0.55
    tail = y2 * 1.6 * (math.exp(-t * 2.0) * min(1, t / 0.02) + (0.45 * math.exp(-(t - 0.42) * 1.6) if t > 0.42 else 0) + (0.25 * math.exp(-(t - 1.05) * 1.5) if t > 1.05 else 0))
    out[i] = (slow[i] * 1.2 if i < len(slow) else 0.0) + boom + tail * 0.5
save("gunshot", norm(fade(out, 0.0005, 0.6), 0.97))
