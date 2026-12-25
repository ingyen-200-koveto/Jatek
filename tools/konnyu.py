"""Step 2 of 3 of tools/konnyu.sh ("lighter"): simpler versions of every model, for a distance and for shadows.

Godot's own importer keeps each roof tile whole however far one stands; this goes by what can be seen.
Reads DIR/x.json + x.bin (written by tools/konnyu_ki.gd), writes DIR/x.lod.json + x.lod.bin:
 - for every surface a row of index lists, each good from the distance at which its error is a pixel;
 - for every part a "shade": all its surfaces welded into one plain shape that only throws the shadow.
Needs numpy and the meshoptimizer library (pip install meshoptimizer, MIT): only its compiled part is used.

python3 tools/konnyu.py DIR [name …]
"""
import ctypes as C
import glob
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ABSOLUTE, PRUNE = 4, 8
ERRORS = (0.0022, 0.0035, 0.0055, 0.008, 0.012, 0.018, 0.027, 0.040, 0.060, 0.090, 0.140, 0.220, 0.350)      # metres
# What the nearest version may differ by: nobody sees a millimetre on a house. (Things held in the hand stay as they are.)
BASE = {"falu": 0.0020, "videk": 0.0018, "butor": 0.0010, "templom": 0.0024, "hid": 0.0024, "hegy": 0.0016, "mezo": 0.0016, "szinpad": 0.0016, "barlang": 0.0030,
        "caravan": 0.0009, "caravan_in": 0.0008, "shed": 0.0008, "felvasarlo": 0.0009, "garden": 0.0009, "yard": 0.0008, "tanks": 0.0006, "busz": 0.0008, "pince": 0.0010}
SHADE = (0.007, 0.012, 0.020, 0.032, 0.050, 0.080, 0.130, 0.220)
BIG = ("falu", "videk", "templom", "hid", "hegy", "mezo", "szinpad", "barlang")      # buildings: their shadows start coarser
U, F, Z = C.POINTER(C.c_uint), C.POINTER(C.c_float), C.c_size_t


def library():
    for d in sys.path + [os.environ.get("MESHOPT", "")]:
        for so in glob.glob(os.path.join(d, "meshoptimizer", "*.so")) + glob.glob(os.path.join(d, "*.so")):
            if "meshopt" in so:
                L = C.CDLL(so)
                L.meshopt_simplifyWithAttributes.argtypes = [U, U, Z, F, Z, Z, F, Z, F, Z, C.c_void_p, Z, C.c_float, C.c_uint, F]
                L.meshopt_simplifyWithAttributes.restype = Z
                L.meshopt_simplify.argtypes = [U, U, Z, F, Z, Z, Z, C.c_float, C.c_uint, F]
                L.meshopt_simplify.restype = Z
                L.meshopt_optimizeVertexCache.argtypes = [U, U, Z, Z]
                L.meshopt_optimizeVertexCache.restype = None
                return L
    raise SystemExit("pip install meshoptimizer")


def fp(a):
    return a.ctypes.data_as(F)


def up(a):
    return a.ctypes.data_as(U)


def tidy(L, ix, n):
    out = np.zeros(len(ix), np.uint32)
    if len(ix):
        L.meshopt_optimizeVertexCache(up(out), up(ix), len(ix), n)
    return out


def welded(L, v, n, c, ix, grid=0.0004, paint=0.2):
    """The same surface as if its seams were closed (or, with a coarser grid, as if neighbours like the tiles of
    a roof were one sheet). Hard edges split a mesh into scraps nothing can be taken from; here places count,
    and a corner then gets that one of its old points which faces its triangle's way and has the colour of the place.
    A function: error -> (indices, the place each of these corners is at)."""
    q, inv = np.unique(np.floor(v / grid + 0.5).astype(np.int64), axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    num = np.maximum(np.bincount(inv, minlength=len(q)), 1)
    p = np.ascontiguousarray(np.stack([np.bincount(inv, v[:, k], len(q)) / num for k in range(3)], 1), np.float32)
    at = np.zeros((len(q), 4), np.float32)
    if c is not None:
        for k in range(4):
            at[:, k] = np.bincount(inv, c[:, k], len(q)) / num
    at = np.ascontiguousarray(at)
    w = np.array([0.09] * 3 + [paint], np.float32)
    t = inv[ix].reshape(-1, 3)
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    t = np.ascontiguousarray(t.reshape(-1), np.uint32)
    order = np.argsort(inv, kind="stable")
    first = np.concatenate([[0], np.cumsum(np.bincount(inv, minlength=len(q)))])

    def at_error(e, prune=True):
        d = np.zeros(len(t), np.uint32)
        k = L.meshopt_simplifyWithAttributes(up(d), up(t), len(t), fp(p), len(p), 12, fp(at), 16, fp(w), 4, None, 0, e, ABSOLUTE | (PRUNE if prune else 0), None) if len(t) else 0
        d = d[:k].astype(np.int64)
        if k == 0:
            return d.astype(np.uint32), d
        a, b, cc = p[d[0::3]], p[d[1::3]], p[d[2::3]]
        face = np.cross(b - a, cc - a)
        face /= np.maximum(np.linalg.norm(face, axis=1, keepdims=True), 1e-12)
        face = np.repeat(face, 3, axis=0)
        best = np.full(k, -9.0)
        out = np.zeros(k, np.int64)
        many = first[d + 1] - first[d]
        for j in range(int(many.max())):
            on = many > j
            cand = order[first[d[on]] + j]
            s = (n[cand] * face[on]).sum(1)
            # (this engine's front faces turn clockwise: the sign is not to be trusted, only the better match)
            idx = np.nonzero(on)[0]
            s = s * sign
            if c is not None:
                s = s - 0.7 * np.abs(c[cand] - at[d[on]]).sum(1)
            win = s > best[idx]
            best[idx[win]] = s[win]
            out[idx[win]] = cand[win]
        return out.astype(np.uint32), d
    tri = ix.reshape(-1, 3)
    f = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]])
    sign = 1.0 if (f * n[tri[:, 0]]).sum() > 0 else -1.0
    return at_error


def area(v, ix):
    t = ix.reshape(-1, 3)
    return float(np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1).sum()) * 0.5


def faces(v, ix):
    """The triangles' normals times twice their areas."""
    t = ix.reshape(-1, 3)
    return np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])


SOFT = np.cos(np.radians(50.0))


def relight(v, n, ix, at):
    """Normals for a thinned mesh, one for each corner. The old ones would not do: where a rounded edge has gone, a
    wall's corners still lean over it, and the whole wall shades as if it were bent. A corner takes the mean of the
    triangles that meet there (at: its place) and do not turn away by more than 50 degrees, big ones counting more."""
    f = faces(v, ix).astype(np.float64)
    if (f * n[ix[0::3]]).sum() < 0:
        f = -f
    size = np.linalg.norm(f, axis=1)
    u = f / np.maximum(size, 1e-14)[:, None]
    m = len(ix)
    tri = np.arange(m) // 3
    g = np.unique(at, return_inverse=True)[1].reshape(-1)
    order = np.argsort(g, kind="stable")
    many = np.bincount(g)
    start = np.concatenate([[0], np.cumsum(many)])[:-1]
    k = many[g]
    out = np.zeros((m, 3))
    for lo in range(0, m, 60000):                  # (in helpings, or the pairs would fill the memory)
        me = np.arange(lo, min(m, lo + 60000))
        kk = k[me]
        a = np.repeat(me, kk)
        step = np.arange(len(a)) - np.repeat(np.concatenate([[0], np.cumsum(kk)])[:-1], kk)
        b = order[np.repeat(start[g[me]], kk) + step]
        near = (u[tri[a]] * u[tri[b]]).sum(1) > SOFT
        a, b = a[near], b[near]
        for q in range(3):
            out[lo:lo + 60000, q] = np.bincount(a - lo, f[tri[b], q], len(me))
    l = np.linalg.norm(out, axis=1)
    bad = l < 1e-14
    out /= np.maximum(l, 1e-14)[:, None]
    out[bad] = n[ix[bad]]
    return out.astype(np.float32)


def chain(L, v, n, c, ix, paint=0.2):
    """[(error, indices, normals)]: each at most two thirds of the one before. A thing woven of many small pieces
    (a basket, a tomato plant) must not lose them one by one: so much of its surface has to stay.
    paint: how much a colour's alpha counts. It says how whole the paint is there: if a few worn corners were all
    that is left of a board, the whole board would look bare."""
    weld = welded(L, v, n, c, ix, 0.0004, paint)
    place = np.unique(np.floor(v / 0.0004 + 0.5).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
    whole = area(v, ix)
    # (the shading is worked out anew below; what the rain has drawn on a wall is in the colours, and has to stay)
    at = [n * 1.0]
    w = [0.012] * 3
    if c is not None:
        at.append(c)
        w += [0.11] * 3 + [paint]
    at = np.ascontiguousarray(np.concatenate(at, 1), np.float32)
    w = np.array(w, np.float32)
    out, last = [], len(ix)
    for e in ERRORS:
        d = np.zeros(len(ix), np.uint32)
        k = L.meshopt_simplifyWithAttributes(up(d), up(ix), len(ix), fp(v), len(v), 12, fp(at), at.shape[1] * 4, fp(w), len(w), None, 0, e, ABSOLUTE | PRUNE, None)
        left = area(v, d[:k])
        if left < whole * 0.62:
            d = np.zeros(len(ix), np.uint32)
            k = L.meshopt_simplifyWithAttributes(up(d), up(ix), len(ix), fp(v), len(v), 12, fp(at), at.shape[1] * 4, fp(w), len(w), None, 0, e, ABSOLUTE, None)
            left = area(v, d[:k])
        where = place[d[:k]]
        if e > 0.010:
            tries = [(weld, 0.9)]
            if e > 0.015:
                tries.append((welded(L, v, n, c, ix, e * 0.45, paint), 0.7))
            for how, share in tries:
                for prune in (True, False):
                    d2, g2 = how(e * share, prune)
                    if len(d2) and area(v, d2) > whole * 0.55:
                        if len(d2) < k * 0.8 or left < whole * 0.55:
                            d, k, left, where = d2, len(d2), area(v, d2), g2
                        break
        if k == 0 or left < whole * 0.5:
            break
        if k < last * 0.66:
            d = d[:k].copy()
            out.append((e, d, relight(v, n, d, where[:k])))
            last = k
    return out


def nearest(L, v, n, c, ix, e):
    """What is seen from close by: the model itself without the triangles nobody could tell are there."""
    if e <= 0.0 or len(ix) < 300:
        return tidy(L, np.ascontiguousarray(ix, np.uint32), len(v))
    at = [n * 1.0]
    w = [0.05] * 3
    if c is not None:
        at.append(c)
        w += [0.05] * 4
    at = np.ascontiguousarray(np.concatenate(at, 1), np.float32)
    w = np.array(w, np.float32)
    d = np.zeros(len(ix), np.uint32)
    k = L.meshopt_simplifyWithAttributes(up(d), up(ix), len(ix), fp(v), len(v), 12, fp(at), at.shape[1] * 4, fp(w), len(w), None, 0, e, ABSOLUTE, None)
    return tidy(L, d[:k].copy() if k else np.ascontiguousarray(ix, np.uint32), len(v))


def big(v, ix, n):
    t = ix.reshape(-1, 3)
    a = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
    return np.ascontiguousarray(t[np.argsort(-a)[:n]].reshape(-1), np.uint32)


def shade(L, surfaces, coarse=False):
    """All surfaces of a part in one: welded by place, thinned out. (points, [(error, indices)])"""
    v = np.concatenate([s[0] for s in surfaces])
    o, ix = 0, []
    for s in surfaces:
        ix.append(s[3].astype(np.int64) + o)
        o += len(s[0])
    ix = np.concatenate(ix)
    q, inv = np.unique(np.round(v / 0.0004).astype(np.int64), axis=0, return_inverse=True)
    p = np.ascontiguousarray(q * 0.0004, np.float32)
    t = inv.reshape(-1)[ix].reshape(-1, 3)
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    t = np.ascontiguousarray(t.reshape(-1), np.uint32)
    if len(t) == 0:
        return p[:0], []
    # things as big as a hand must stay crisp: their first step is a finer one
    size = float(np.linalg.norm(p.max(0) - p.min(0)))
    first = min(0.016 if coarse else SHADE[0], max(0.0012, size * 0.006))
    out, last = [], None
    whole = area(p, t)
    for e in (first,) + tuple(x for x in SHADE if x > first * 1.4 and x < max(size * 0.12, 0.013)):
        for flags in (ABSOLUTE | PRUNE, ABSOLUTE):
            d = np.zeros(len(t), np.uint32)
            k = L.meshopt_simplify(up(d), up(t), len(t), fp(p), len(p), 12, 0, e, flags, None)
            if area(p, d[:k]) > whole * 0.5:
                break
        if k == 0 or area(p, d[:k]) < whole * 0.4:
            break
        if last is None or k < last * 0.75:
            out.append((e, d[:k].copy()))
            last = k
    if not out:
        out = [(first, big(p, t, 40))]
    used, back = np.unique(np.concatenate([x[1] for x in out]), return_inverse=True)
    m, res = 0, []
    for e, d in out:
        res.append((e, tidy(L, back[m:m + len(d)].astype(np.uint32), len(used))))
        m += len(d)
    return p[used], res


def work(args):
    d, name = args
    L = library()
    js = json.load(open(os.path.join(d, name + ".json")))
    raw = open(os.path.join(d, name + ".bin"), "rb").read()
    o = 0

    def take(n, dt, w):
        nonlocal o
        a = np.frombuffer(raw, dt, n * w, o).copy()
        o += n * w * 4
        return np.ascontiguousarray(a.reshape(-1, w) if w > 1 else a)
    parts, blob, at = [], [], 0

    def put(a):
        nonlocal at
        b = np.ascontiguousarray(a).tobytes()
        blob.append(b)
        at += len(b)
        return [at - len(b), len(b)]
    say = []
    for part in js:
        su = []
        base = BASE.get(name, 0.0)
        for s in part["s"]:
            n, k = int(s["v"]), int(s["i"])
            v = take(n, np.float32, 3)
            nn = take(n, np.float32, 3)
            c = take(n, np.float32, 4) if s["col"] else None
            ix = take(k, np.uint32, 1)
            su.append((v, nn, c, ix, 0.03 if s.get("mat") == "level" else 0.2))      # (a leaf's alpha is how it sways)
        lods, keep, first, lit = [], [], [], []
        for v, nn, c, ix, paint in su:
            ch = chain(L, v, nn, c, ix, paint)
            near = nearest(L, v, nn, c, ix, base)
            ch = [q for q in ch if len(q[1]) < len(near) * 0.75]
            # Every point of the simpler versions is one of the model's own, with a normal of its own where the old
            # one is off by more than 8 degrees. Points: [which of the model's, which normal (0: as it was)]
            src, nor = [near.astype(np.int64)], [np.zeros(len(near), np.int64)]
            fresh = [np.zeros((1, 3), np.int64)]
            m = 1
            for e, ii, r in ch:
                off = (r * nn[ii]).sum(1) < 0.990
                q, inv = np.unique(np.round(r[off] * 90).astype(np.int64), axis=0, return_inverse=True)
                k = np.zeros(len(ii), np.int64)
                k[off] = inv.reshape(-1) + m
                m += len(q)
                fresh.append(q)
                src.append(ii.astype(np.int64))
                nor.append(k)
            fresh = np.concatenate(fresh).astype(np.float32)
            fresh /= np.maximum(np.linalg.norm(fresh, axis=1, keepdims=True), 1e-6)
            a, b = np.concatenate(src), np.concatenate(nor)
            # the same direction found in two versions is one
            key, same = np.unique(np.round(fresh * 90).astype(np.int64), axis=0, return_inverse=True)
            b = same.reshape(-1)[b]
            fresh = key.astype(np.float32)
            fresh /= np.maximum(np.linalg.norm(fresh, axis=1, keepdims=True), 1e-6)
            code = a * len(fresh) + b
            used, at_first, inv = np.unique(code, return_index=True, return_inverse=True)
            rank = np.argsort(np.argsort(at_first))
            order = np.argsort(at_first)
            new = rank[inv.reshape(-1)].astype(np.uint32)
            a, b = used[order] // len(fresh), used[order] % len(fresh)
            keep.append(put(a.astype(np.int32)))
            own = np.nonzero(np.linalg.norm(fresh[b], axis=1) > 0.5)[0]
            lit.append([put(own.astype(np.int32)), put(fresh[b[own]].astype(np.float32))])
            p = len(near)
            first.append(put(tidy(L, new[:p].copy(), len(a))))
            l = []
            for e, ii, r in ch:
                l.append((e, tidy(L, new[p:p + len(ii)].copy(), len(a))))
                p += len(ii)
            lods.append(l)
        sv, sl = shade(L, su, name in BIG)
        # (a shadow may be a little rougher than the thing itself: it changes at half the distance)
        parts.append({"n": part["n"], "v": [len(s[0]) for s in su], "keep": keep, "lit": lit, "near": first,
                      "lods": [[[float(e)] + put(ix) for e, ix in l] for l in lods],
                      "shade": {"v": put(sv.astype(np.float32)), "l": [[float(e) * 0.5] + put(ix) for e, ix in sl]}})
        full = sum(len(s[3]) for s in su) // 3
        if full > 9000:
            def left(e):
                return sum((([len(ix) for q, ix in l if q <= e] or [len(s[3])])[-1]) for l, s in zip(lods, su)) // 3
            say.append("  %-18s %7d  near %6d  8mm %6d  27mm %6d  90mm %6d   shade %6d .. %5d" % (part["n"], full, sum(q[1] for q in first) // 12, left(0.008), left(0.027), left(0.09), len(sl[0][1]) // 3 if sl else 0, len(sl[-1][1]) // 3 if sl else 0))
    open(os.path.join(d, name + ".lod.bin"), "wb").write(b"".join(blob))
    json.dump(parts, open(os.path.join(d, name + ".lod.json"), "w"))
    return name, at, say


if __name__ == "__main__":
    d = sys.argv[1]
    names = sys.argv[2:] or [os.path.basename(p)[:-5] for p in sorted(glob.glob(os.path.join(d, "*.json"))) if not p.endswith(".lod.json")]
    with ProcessPoolExecutor(3) as ex:
        for name, size, say in ex.map(work, [(d, n) for n in names]):
            print("[konnyu] %s %.1f MB" % (name, size / 1e6))
            print("\n".join(say))
