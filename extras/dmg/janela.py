"""Escreve o .DS_Store do DMG: tamanho da janela, fundo e lugar de cada ícone.
Uso: janela.py saida alias bookmark largura altura tamanho-do-icone nome=x,y ...
O formato é uma árvore de uma folha só dentro de um "buddy allocator" (Bud1)."""
import plistlib, struct, sys
out, alias, book, W, H, side = sys.argv[1], open(sys.argv[2], "rb").read(), open(sys.argv[3], "rb").read(), int(sys.argv[4]), int(sys.argv[5]), float(sys.argv[6])
blob = lambda b: b"blob" + struct.pack(">I", len(b)) + b
pl = lambda d: blob(plistlib.dumps(d, fmt=plistlib.FMT_BINARY))
rec = [(".", b"bwsp", pl({"ShowStatusBar": False, "ShowPathbar": False, "ShowTabView": False, "ShowToolbar": False, "ShowSidebar": False, "ContainerShowSidebar": False, "PreviewPaneVisibility": False, "SidebarWidth": 0, "WindowBounds": "{{240, 180}, {%d, %d}}" % (W, H + 28)})),
       (".", b"icvp", pl({"viewOptionsVersion": 1, "backgroundType": 2, "backgroundImageAlias": alias, "backgroundColorRed": 1.0, "backgroundColorGreen": 1.0, "backgroundColorBlue": 1.0, "gridOffsetX": 0.0, "gridOffsetY": 0.0, "gridSpacing": 100.0, "arrangeBy": "none", "showIconPreview": False, "showItemInfo": False, "labelOnBottom": True, "textSize": 12.0, "iconSize": side, "scrollPositionX": 0.0, "scrollPositionY": 0.0})),
       (".", b"pBBk", blob(book)), (".", b"vSrn", b"long" + struct.pack(">I", 1))]
for a in sys.argv[7:]:
    n, p = a.rsplit("=", 1); x, y = map(int, p.split(","))
    rec.append((n, b"Iloc", blob(struct.pack(">II", x, y) + b"\xff\xff\xff\xff\xff\xff\x00\x00")))
rec.sort(key=lambda r: (r[0].lower(), r[1]))
leaf = struct.pack(">II", 0, len(rec)) + b"".join(struct.pack(">I", len(n)) + n.encode("utf-16-be") + k + v for n, k, v in rec)
lg = max(12, (len(leaf) - 1).bit_length())
# Blocos: 0 = índice (2048 em 2048), 1 = raiz DSDB (32 em 32), 2 = folha, alinhada ao próprio tamanho.
info_at, root_at, leaf_at = 2048, 32, 1 << lg
free = [[] for _ in range(32)]
for k in range(6, 11): free[k].append(1 << k)
for k in range(12, lg): free[k].append(1 << k)
for k in range(lg + 1, 31): free[k].append(1 << k)
info = struct.pack(">II", 3, 0) + struct.pack(">256I", *([info_at | 11, root_at | 5, leaf_at | lg] + [0] * 253)) + struct.pack(">I", 1) + b"\x04DSDB" + struct.pack(">I", 1)
info += b"".join(struct.pack(">I", len(f)) + b"".join(struct.pack(">I", o) for o in f) for f in free)
b = bytearray(4 + leaf_at + (1 << lg))
def put(at, d): b[at:at + len(d)] = d
put(0, struct.pack(">I", 1) + b"Bud1" + struct.pack(">III", info_at, 2048, info_at) + bytes.fromhex("0000100c0000008700002000000000 00".replace(" ", "")).ljust(16, b"\0")[:16])
assert len(info) <= 2048
put(4 + root_at, struct.pack(">IIIII", 2, 0, len(rec), 1, 0x1000)); put(4 + leaf_at, leaf); put(4 + info_at, info)
open(out, "wb").write(b)
