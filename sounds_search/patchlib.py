"""Tiny helper for patching GDScript files: block replace that tolerates a different leading-tab depth."""

class Patch:
    def __init__(self, path):
        self.path = path
        self.s = open(path, encoding='utf-8').read()

    @staticmethod
    def _ind(l):
        return len(l) - len(l.lstrip('\t'))

    def rep(self, a, b):
        al = a.split('\n'); sl = self.s.split('\n')
        key = [x.strip() for x in al]
        for i in range(len(sl) - len(al) + 1):
            if all(sl[i + k].strip() == key[k] for k in range(len(al))):
                delta = self._ind(sl[i]) - self._ind(al[0])
                bl = []
                for x in b.split('\n'):
                    if x.strip() == '': bl.append(x)
                    elif delta >= 0: bl.append('\t' * delta + x)
                    else: bl.append(x[min(-delta, self._ind(x)):])
                sl[i:i + len(al)] = bl
                self.s = '\n'.join(sl)
                return self
        raise AssertionError("missing in %s: %s" % (self.path, a[:80]))

    def sub(self, a, b):
        assert a in self.s, 'missing in %s: %s' % (self.path, a[:80])
        self.s = self.s.replace(a, b, 1)
        return self

    def cut(self, start_marker, end_marker, new):
        i = self.s.index(start_marker); j = self.s.index(end_marker, i)
        self.s = self.s[:i] + new + self.s[j:]
        return self

    def save(self):
        open(self.path, 'w', encoding='utf-8').write(self.s)
        print("patched", self.path)
