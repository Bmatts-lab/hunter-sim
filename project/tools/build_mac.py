"""Builds the Mac version on Windows: exports the "macOS" preset, checks the ad-hoc signature the way a Mac
does (every page of both processor versions, the sealed files), and writes HunterSim-v<version>-macos.zip with
the readme, changelog, credits and licences next to the app.

Needs tools/godot/templates/macos.zip (from Godot's 4.7.2 export templates).
Run from the hunter-godot folder:  python project/tools/build_mac.py
"""
import hashlib, os, plistlib, re, shutil, struct, subprocess, sys, zipfile

APP = "Hunter Sim.app/Contents/"
FW = APP + "Frameworks/libterrain.macos.release.framework/"
RAW = "build/HunterSim-macos.zip"
CPU = {0x01000007: "x86_64", 0x0100000C: "arm64"}
sha = lambda b: hashlib.sha256(b).digest()


def sha_of(z, name):
    """In pieces: the game's data is over half a gigabyte, more than a busy PC may have to spare at once."""
    h = hashlib.sha256()
    with z.open(name) as f:
        for part in iter(lambda: f.read(1 << 20), b""): h.update(part)
    return h.digest()


def check_binary(z, name, info, res):
    b = z.read(name)
    for i in range(struct.unpack(">I", b[4:8])[0]):
        cpu, _, off, size, _ = struct.unpack(">IIIII", b[8 + 20 * i:28 + 20 * i])
        s = b[off:off + size]; p = 32; sig = None
        for _ in range(struct.unpack("<I", s[16:20])[0]):
            cmd, ln = struct.unpack("<II", s[p:p + 8])
            if cmd == 0x1D: sig = struct.unpack("<II", s[p + 8:p + 16])
            p += ln
        assert sig, "%s %s is not signed" % (name, CPU[cpu])
        sb = s[sig[0]:sig[0] + sig[1]]; assert sb[:4] == bytes.fromhex("fade0cc0")
        dirs = 0
        for k in range(struct.unpack(">I", sb[8:12])[0]):
            o = struct.unpack(">I", sb[16 + 8 * k:20 + 8 * k])[0]
            cd = sb[o:o + struct.unpack(">I", sb[o + 4:o + 8])[0]]
            if cd[:4] != bytes.fromhex("fade0c02"): continue
            _, _, ho, _, ns, nc, lim = struct.unpack(">IIIIIII", cd[8:36]); hs, ht, _, ps = cd[36:40]; pg = 1 << ps
            H = sha if ht == 2 else (lambda x: hashlib.sha1(x).digest())       # Godot writes a SHA-256 record and an older SHA-1 one
            bad = sum(H(s[k * pg:min((k + 1) * pg, lim)]) != cd[ho + k * hs:ho + (k + 1) * hs] for k in range(nc))
            slot = lambda n: cd[ho - n * hs:ho - n * hs + hs]
            assert lim == sig[0] and bad == 0 and slot(1) == H(z.read(info)) and slot(3) == H(z.read(res)), "%s %s: signature does not match" % (name, CPU[cpu])
            if ht == 2: dirs += 1
        assert dirs, "%s %s has no SHA-256 signature (Apple Silicon needs one)" % (name, CPU[cpu])
        print("  signature ok: %s (%s)" % (os.path.basename(name), CPU[cpu]))


def check(path, version):
    z = zipfile.ZipFile(path); assert z.testzip() is None
    check_binary(z, APP + "MacOS/Hunter Sim", APP + "Info.plist", APP + "_CodeSignature/CodeResources")
    check_binary(z, FW + "libterrain.macos.release", FW + "Resources/Info.plist", FW + "_CodeSignature/CodeResources")
    for base in (APP, FW):
        for k, v in plistlib.loads(z.read(base + "_CodeSignature/CodeResources"))["files2"].items():
            if "hash2" in v: assert v["hash2"] == sha_of(z, base + k), k + " does not match its seal"
    for n in (APP + "MacOS/Hunter Sim", FW + "libterrain.macos.release"):
        assert z.getinfo(n).create_system == 3 and (z.getinfo(n).external_attr >> 16) & 0o111, n + " is not executable"
    assert plistlib.loads(z.read(APP + "Info.plist"))["CFBundleShortVersionString"] == version, "version in the macOS preset is not " + version


def main():
    version = re.search(r'config/version="([^"]+)"', open("project/project.godot", encoding="utf-8").read()).group(1)
    if os.path.exists(RAW): os.remove(RAW)
    subprocess.run([os.path.abspath("tools/godot/Godot_v4.7.2-stable_win64_console.exe"), "--headless", "--path", "project",
                    "--export-release", "macOS", "../" + RAW], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    check(RAW, version)
    out = "HunterSim-v%s-macos.zip" % version
    shutil.copyfile(RAW, out)
    with zipfile.ZipFile(out, "a", zipfile.ZIP_DEFLATED) as z:
        for f in ["share_extras_mac/README - Mac.txt", "README - How to play.txt", "CHANGELOG.md", "THIRD_PARTY_LICENSES.txt", "project/CREDITS.md"]:
            zi = zipfile.ZipInfo.from_file(f, os.path.basename(f)); zi.create_system = 3; zi.external_attr = 0o100644 << 16; zi.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(zi, open(f, "rb").read())
    check(out, version); os.remove(RAW)
    print("Done: %s (%d bytes, SHA-256 %s)" % (out, os.path.getsize(out), hashlib.sha256(open(out, "rb").read()).hexdigest()))


if __name__ == "__main__": main()
