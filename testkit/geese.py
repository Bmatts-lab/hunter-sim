import aud, numpy as np, wave
s = aud.Sound("E:/Claude/hunter-godot/downloads/geese/geese.mp3")
rate = int(s.specs[0]); a = np.asarray(s.data(), dtype=np.float64); a = a.mean(axis=1)
t = np.arange(0, len(a) / rate, 1 / 32000.0); a = np.interp(t, np.arange(len(a)) / rate, a)      # to 32 kHz
F = np.fft.rfft(a); f = np.fft.rfftfreq(len(a), 1 / 32000.0); F *= np.clip((f - 180) / 160, 0, 1)           # wind rumble out
a = np.fft.irfft(F, len(a))
print("rate", rate, "secs", len(a) / 32000.0)
env = [np.sqrt(np.mean(a[i * 32000:(i + 1) * 32000] ** 2)) for i in range(len(a) // 32000)]
print("loudness by second:", " ".join("%.0f" % (e * 1000) for e in env))
N = 14; best = max(range(1, len(env) - N), key=lambda i: np.percentile(env[i:i + N], 35))
b = a[best * 32000:(best + N) * 32000]
n = 32000; r = np.linspace(0, 1, n); loop = b[:-n].copy(); loop[:n] = b[:n] * r + b[-n:] * (1 - r)                  # joins up with its own start
loop *= 0.85 / np.abs(loop).max()
w = wave.open("E:/Claude/hunter-godot/project/assets/sounds/geese.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(32000)
w.writeframes((np.clip(loop, -1, 1) * 32767).astype("<i2").tobytes()); w.close(); print("from", best, "s, length", len(loop) / 32000.0)
