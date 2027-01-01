"""PROJECT FREERUN · afina el cuello del atleta: piel, cuello de la camiseta y pelo de la nuca con el mismo campo, para que todo siga encajando.
Uso: python3 tools/atleta/cuello_fino.py entrada.glb salida.glb [0.12]. No se aplica dos veces: queda anotado en el propio archivo."""
import json, struct, sys, numpy as np
ent, sal = sys.argv[1:3]; A = float(sys.argv[3]) if len(sys.argv) > 3 else .12
b = open(ent, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); D = bytearray(b[28 + n:])
if J['asset'].get('extras', {}).get('cuello_fino'): sys.exit('el cuello ya está afinado')
def ss(a, b_, v): t = np.clip((v - a) / (b_ - a), 0, 1); return t * t * (3 - 2 * t)
def campo(P):
    x, y, z = P.T.astype('f8'); cz = .022 + (y - 1.64) * .32; r = np.hypot(x, z - cz)
    top = 1.800 - .075 * ss(.04, .11, z)      # por delante se apaga antes de la mandíbula
    w = ss(1.60, 1.668, y) * (1 - ss(top - .06, top, y)) * ss(.150, .085, r)
    k = A * w * np.minimum(r, .072) / np.maximum(r, 1e-6); Q = P.astype('f8').copy(); Q[:, 0] -= x * k; Q[:, 2] -= (z - cz) * k * .75; return Q
if __name__ == '__main__':
    for m in J['meshes']:
        if m['name'] not in ('piel', 'camiseta', 'pelo'): continue
        for q in m['primitives']:
            a = J['accessors'][q['attributes']['POSITION']]; v = J['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); assert v.get('byteStride', 12) == 12
            P = np.frombuffer(bytes(D[o:o + a['count'] * 12]), '<f4').reshape(-1, 3); Q = campo(P).astype('<f4'); D[o:o + a['count'] * 12] = Q.tobytes(); a['min'] = Q.min(0).tolist(); a['max'] = Q.max(0).tolist()
            print(m['name'], 'mueve hasta %.1f mm' % (np.linalg.norm(Q - P, axis=1).max() * 1000))
            if m['name'] == 'piel' and len(P) > 5000:
                for y in (1.66, 1.68, 1.70, 1.72, 1.74):
                    k = (abs(P[:, 1] - y) < .006) & (abs(P[:, 0]) < .13); print('  altura %.2f ancho %.1f -> %.1f cm' % (y, abs(P[k, 0]).max() * 200, abs(Q[k, 0]).max() * 200))
    J['asset'].setdefault('extras', {})['cuello_fino'] = A; t = json.dumps(J, separators=(',', ':'), ensure_ascii=False).encode(); t += b' ' * (-len(t) % 4)
    while len(D) % 4: D.append(0)
    open(sal, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(t) + len(D)) + struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(D), 0x004E4942) + D)
