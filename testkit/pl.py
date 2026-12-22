"""Tiny patch helper: exact, once-only replacements in the game's scripts."""
import os
D = r'E:\Claude\hunter-godot\project\scripts'

class F:
    def __init__(self, name, base=D):
        self.p = os.path.join(base, name); self.s = open(self.p, encoding='utf-8').read()
    def rep(self, a, b, n=1):
        c = self.s.count(a)
        assert c == n, '%s: found %d times (wanted %d): %r' % (os.path.basename(self.p), c, n, a[:110])
        self.s = self.s.replace(a, b); return self
    def add(self, t): self.s = self.s.rstrip('\n') + '\n' + t; return self
    def save(self): open(self.p, 'w', encoding='utf-8', newline='\n').write(self.s)
