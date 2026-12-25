#!/usr/bin/env python3
"""tests/launcher_folders.py LAUNCHER BUNDLE: the launcher's set-up only ever deletes its own files (Linux and Windows).
Runs the real launcher and the real tools/install.py on throwaway folders with a made-up game of a few small files, and
checks what is left after each set-up. BUNDLE is a folder with python/ and tools/install.py; the rest (the made-up game's
file list, a translator that stops at once) is written there. Folder links are junctions on Windows (no special
rights needed). tests/launcher_folders.sh does the same on Linux with real game files."""
import ctypes, hashlib, os, shutil, stat, subprocess, sys, tempfile
WIN = os.name == 'nt'
launcher, bundle = (os.path.abspath(x) for x in sys.argv[1:3])
top = tempfile.mkdtemp(prefix='ht2 folders ')              # (a space, as in "Program Files")
FILES = {'king.exe': b'made-up program', 'LOAD.RES': b'made-up pictures', 'MESS.TXT': b'made-up words',
         'COMMON/A.RES': b'made-up map', 'COMMON/B.RES': b'made-up truck', 'ZLAST.RES': b'the last file'}
for d in ('builds', 'tools'):
    os.makedirs(os.path.join(bundle, d), exist_ok=True)
def write(p, b):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'wb') as f: f.write(b)
sha = lambda b: hashlib.sha256(b).hexdigest()
write(bundle + '/builds/ht2_gog13.py', ("NAME = 'made-up'\nSHA256 = '%s'\n" % sha(FILES['king.exe'])).encode())
write(bundle + '/builds/ht2_gog13.manifest.sha256', ''.join('%s  %s\n' % (sha(b), p) for p, b in FILES.items()).encode())
write(bundle + '/tools/recomp.py', b'import sys\nsys.exit("translator stand-in")\n')
write(bundle + '/VERSION', b'test 1|test\n')

def link(target, at):
    if WIN:
        import _winapi; _winapi.CreateJunction(target, at)
    else: os.symlink(target, at)
def is_link(p):
    try: s = os.lstat(p)
    except OSError: return False
    return bool(getattr(s, 'st_file_attributes', 0) & 0x400) if WIN else stat.S_ISLNK(s.st_mode)
def game(d, but=(), readonly=False):
    for p, b in FILES.items():
        if p not in but: write(os.path.join(d, p), b)
        if p not in but and readonly: os.chmod(os.path.join(d, p), 0o444)
    return d
def snap(d):
    return {os.path.relpath(os.path.join(r, f), d).replace('\\', '/'): open(os.path.join(r, f), 'rb').read()
            for r, _, fs in os.walk(d) for f in fs}
def hold(p):
    """p can't be read until release(): a copy stops there"""
    if not WIN: os.chmod(p, 0); return p
    k = ctypes.windll.kernel32; k.CreateFileW.restype = ctypes.c_void_p
    return k.CreateFileW(p, 0x80000000, 0, None, 3, 0, None)            # (shared with nobody)
def release(h):
    if WIN: ctypes.windll.kernel32.CloseHandle(ctypes.c_void_p(h))
    else: os.chmod(h, 0o644)
def setup(user, src):
    env = dict(os.environ, HT2_USER=user, HT2_BUNDLE=bundle, SDL_VIDEO_DRIVER='dummy')
    subprocess.run([launcher, '--setup-from', src, '--no-launch'], env=env, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL, timeout=120)
    try: return open(user + '/setup.log', errors='replace').read()[-600:]
    except OSError: return '(no setup.log)'
bad = n = 0
def ok(what, good, log=''):
    global bad, n; n += 1
    print(('ok    ' if good else 'FAIL  ') + what, flush=True)
    if not good: bad += 1; print('      ' + log.replace('\n', '\n      '))
def case(name):
    d = os.path.join(top, name); u = d + '/user'; os.makedirs(u)
    return d, u, u + '/game', game(d + '/mine')
whole = dict(FILES)

d, u, g, mine = case('1'); link(mine, g); log = setup(u, game(d + '/other'))
ok('game/ a link, set-up from another copy: the linked folder is untouched', snap(mine) == whole, log)
ok('  and a real folder took its place', not is_link(g) and snap(g) == whole, log)
d, u, g, mine = case('2'); link(mine, g); log = setup(u, mine)
ok('game/ a link, set-up from the folder it leads to: untouched, installed', snap(mine) == whole and not is_link(g) and snap(g) == whole, log)
d, u, g, mine = case('3'); link(mine, g); log = setup(u, g)
ok('game/ a link, set-up from game/ itself: untouched, installed', snap(mine) == whole and snap(g) == whole, log)
d, u, g, mine = case('4'); game(g); log = setup(u, g)
ok('set-up from a real game/ itself: still whole', snap(g) == whole, log)
d, u, g, mine = case('5'); game(g); log = setup(u, game(d + '/other', but=('COMMON/B.RES',)))
ok('a source with a file missing: the old game/ is kept', snap(g) == whole, log)
ok('  and nothing half copied is left', not os.path.lexists(u + '/game.new'), log)
d, u, g, mine = case('6'); game(g); o = game(d + '/other'); h = hold(o + '/COMMON/B.RES'); log = setup(u, o); release(h)
ok('a copy that stops halfway: the old game/ is kept', snap(g) == whole, log)
ok('  and nothing half copied is left', not os.path.lexists(u + '/game.new'), log)
d, u, g, mine = case('7'); link(mine, g); log = setup(u, game(d + '/other', but=('ZLAST.RES',)))
ok('a source that fails, game/ a link: both kept', is_link(g) and snap(mine) == whole, log)
d, u, g, mine = case('8'); game(g); write(u + '/game.new/king.exe', b'half'); log = setup(u, game(d + '/other'))
ok('after a set-up that was cut off: installs', snap(g) == whole and not os.path.lexists(u + '/game.new'), log)
d, u, g, mine = case('9'); game(g); link(mine, g + '/COMMON/link'); log = setup(u, game(d + '/other'))
ok('a link inside the old game/: what it leads to is untouched', snap(mine) == whole and snap(g) == whole, log)
d, u, g, mine = case('10'); link(mine, u + '/game.new'); log = setup(u, game(d + '/other'))
ok('game.new a link: what it leads to is untouched, installed', snap(mine) == whole and snap(g) == whole and not is_link(g), log)
d, u, g, mine = case('11'); o = game(d + '/other', readonly=True); log = setup(u, o); log = setup(u, o)
ok('a read-only source, set up twice: installed, the source untouched', snap(g) == whole and snap(o) == whole, log)
print('launcher folders: %s (%d checks, %d failed)' % ('PASS' if not bad else 'FAIL', n, bad))
if not bad: shutil.rmtree(top, onexc=lambda f, p, e: (os.chmod(p, 0o666), f(p)))
else: print('left for a look:', top)
sys.exit(bad != 0)
