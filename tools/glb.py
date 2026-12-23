"""Escritor GLB mínimo: nós com primitivas (pos, normal, uv, indices, nome do material)."""
import json, struct, numpy as np

def crease_normals(pos, faces, crease):
    p = pos[faces]
    fn = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    fu = fn / np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    key = np.round(pos * 1e4).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    corner = inv[faces].ravel()
    order = np.argsort(corner, kind='stable')
    bounds = np.flatnonzero(np.diff(corner[order])) + 1
    face_of = np.repeat(np.arange(len(faces)), 3)
    out = np.zeros((len(faces) * 3, 3))
    c = np.cos(crease)
    for g in np.split(order, bounds):
        f = face_of[g]
        ok = (fu[f] @ fu[f].T) >= c
        out[g] = ok @ fn[f]
    n = np.linalg.norm(out, axis=1, keepdims=True)
    bad = n[:, 0] < 1e-12
    out[bad] = fu[face_of[bad]]
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)

def weld(pos, nrm, uv, col=None):
    a = [np.round(pos, 5), np.round(nrm, 3), np.round(uv, 5)]
    if col is not None: a.append(np.round(col, 3))
    k = np.hstack(a)
    _, first, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
    r = [pos[first], nrm[first], uv[first], inv.ravel().reshape(-1, 3)]
    if col is not None: r.append(col[first])
    return r

class GLB:
    def __init__(s):
        s.bin = bytearray(); s.views = []; s.acc = []; s.meshes = []; s.nodes = []; s.mats = []; s.mi = {}
    def _acc(s, a, typ, target, minmax=False):
        a = np.ascontiguousarray(a)
        while len(s.bin) % 4: s.bin.append(0)
        s.views.append(dict(buffer=0, byteOffset=len(s.bin), byteLength=a.nbytes, target=target))
        s.bin += a.tobytes()
        d = dict(bufferView=len(s.views) - 1, componentType={'float32': 5126, 'uint32': 5125}[a.dtype.name],
                 count=len(a) if typ != 'SCALAR' else a.size, type=typ)
        if minmax: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        s.acc.append(d); return len(s.acc) - 1
    def mat(s, name, color=(0.8, 0.8, 0.8, 1)):
        if name not in s.mi:
            s.mi[name] = len(s.mats)
            s.mats.append(dict(name=name, pbrMetallicRoughness=dict(baseColorFactor=list(color), metallicFactor=0, roughnessFactor=.6)))
        return s.mi[name]
    def node(s, name, prims, translation=None):
        """prims: lista de (material, pos, nrm, uv, faces[, cor])"""
        ps = []
        for pr in prims:
            m, p, n, u, f = pr[:5]
            if len(f) == 0: continue
            at = dict(POSITION=s._acc(p.astype(np.float32), 'VEC3', 34962, True),
                      NORMAL=s._acc(n.astype(np.float32), 'VEC3', 34962),
                      TEXCOORD_0=s._acc(u.astype(np.float32), 'VEC2', 34962))
            if len(pr) > 5: at['COLOR_0'] = s._acc(pr[5].astype(np.float32), 'VEC4', 34962)
            ps.append(dict(attributes=at, indices=s._acc(f.astype(np.uint32).ravel(), 'SCALAR', 34963), material=s.mat(m)))
        s.meshes.append(dict(name=name, primitives=ps))
        d = dict(name=name, mesh=len(s.meshes) - 1)
        if translation is not None: d['translation'] = [float(x) for x in translation]
        s.nodes.append(d)
    def save(s, path):
        while len(s.bin) % 4: s.bin.append(0)
        j = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(s.nodes))))], nodes=s.nodes,
                 meshes=s.meshes, materials=s.mats, accessors=s.acc, bufferViews=s.views, buffers=[dict(byteLength=len(s.bin))])
        js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(s.bin)))
            f.write(struct.pack('<II', len(js), 0x4E4F534A) + js)
            f.write(struct.pack('<II', len(s.bin), 0x004E4942) + s.bin)
