#!/usr/bin/env python3
"""
plot_wave.py - Ve gian do song tu file VCD (khong can GTKWave)
Cach dung: python3 plot_wave.py wave.vcd N out.pdf
Ve cua so quanh lan nhan ma tran dau tien (test "directed").
"""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def parse_vcd(path):
    """Tra ve dict: ten_day_du -> list[(time, value_str)], va width."""
    id2names, widths = {}, {}
    scope = []
    changes = {}
    t = 0
    with open(path) as f:
        in_defs = True
        for line in f:
            tok = line.split()
            if not tok:
                continue
            if in_defs:
                if tok[0] == "$scope":
                    scope.append(tok[2])
                elif tok[0] == "$upscope":
                    scope.pop()
                elif tok[0] == "$var":
                    w, ident, name = int(tok[2]), tok[3], tok[4]
                    full = ".".join(scope + [name])
                    id2names.setdefault(ident, []).append(full)
                    widths[full] = w
                elif tok[0] == "$enddefinitions":
                    in_defs = False
                continue
            c = tok[0][0]
            if c == "#":
                t = int(tok[0][1:])
            elif c in "01xzXZ" and len(tok) == 1:
                ident = tok[0][1:]
                for n in id2names.get(ident, []):
                    changes.setdefault(n, []).append((t, tok[0][0]))
            elif c in "bB":
                val, ident = tok[0][1:], tok[1]
                for n in id2names.get(ident, []):
                    changes.setdefault(n, []).append((t, val))
    return changes, widths


def to_int(v, width, signed=False):
    if any(ch in "xXzZ" for ch in v):
        return None
    x = int(v, 2)
    if signed and x >= (1 << (width - 1)):
        x -= 1 << width
    return x


def value_at(ch, t):
    v = None
    for (tt, vv) in ch:
        if tt <= t:
            v = vv
        else:
            break
    return v


def main():
    vcd, N, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    ch, wd = parse_vcd(vcd)
    top = "tb_matmul_accel"
    dut = top + ".dut"

    # thoi diem start dau tien = 1
    t_start = next(t for (t, v) in ch[top + ".start"] if v == "1")
    t_done = next(t for (t, v) in ch[dut + ".done"] if v == "1" and t > t_start)
    T = 10_000  # chu ky 10 ns = 10000 ps (timescale 1ps trong VCD Icarus)
    # tim don vi thoi gian: lay khoang cach 2 canh len clk
    clk_up = [t for (t, v) in ch[top + ".clk"] if v == "1"]
    T = clk_up[1] - clk_up[0]
    t0 = t_start - T
    t1 = t_done + 2 * T
    edges = [t for t in clk_up if t0 <= t <= t1]

    STATE = {0: "IDLE", 1: "CLEAR", 2: "FEED", 3: "DRAIN", 4: "DONE"}

    rows = []  # (label, kind, getter)
    rows.append(("clk", "clk", None))
    rows.append(("start", "bit", top + ".start"))
    rows.append(("state", "bus", (dut + ".state", lambda v: STATE.get(to_int(v, 3), "?"))))
    for l in range(N):
        def mk(l, name, vname):
            def f(t):
                v = value_at(ch[name], t)
                vv = value_at(ch[vname], t)
                if v is None or vv is None:
                    return ""
                v = v.rjust(N * 8, "0")
                vv = vv.rjust(N, "0")
                if vv[N - 1 - l] != "1":
                    return ""
                seg = v[(N - 1 - l) * 8:(N - l) * 8]
                return str(to_int(seg, 8, True))
            return f
        rows.append((f"a_skew[{l}]", "busf", mk(l, dut + ".a_skew", dut + ".a_skew_v")))
    for l in range(N):
        def mk(l, name, vname):
            def f(t):
                v = value_at(ch[name], t)
                vv = value_at(ch[vname], t)
                if v is None or vv is None:
                    return ""
                v = v.rjust(N * 8, "0")
                vv = vv.rjust(N, "0")
                if vv[N - 1 - l] != "1":
                    return ""
                seg = v[(N - 1 - l) * 8:(N - l) * 8]
                return str(to_int(seg, 8, True))
            return f
        rows.append((f"b_skew[{l}]", "busf", mk(l, dut + ".b_skew", dut + ".b_skew_v")))
    for (i, j) in [(0, 0), (N - 1, 0), (0, N - 1), (N - 1, N - 1)]:
        name = f"{dut}.u_array.g_row[{i}].g_col[{j}].u_pe.acc"
        rows.append((f"acc PE({i},{j})", "bus",
                     (name, lambda v, w=wd[name]: str(to_int(v.rjust(w, '0'), w, True)))))
    rows.append(("done", "bit", dut + ".done"))

    H = 0.8
    fig, ax = plt.subplots(figsize=(8.6, 0.33 * len(rows) + 0.9))
    ncyc = len(edges)
    for r, (label, kind, g) in enumerate(rows):
        y = len(rows) - 1 - r
        ax.text(-0.3, y + H / 2, label, ha="right", va="center", fontsize=9, family="monospace")
        if kind == "clk":
            xs, ys = [], []
            for c in range(ncyc):
                xs += [c, c, c + 0.5, c + 0.5]
                ys += [y, y + H, y + H, y]
            ax.plot(xs + [ncyc], ys + [y], color="#1f4e79", lw=1)
            continue
        vals = []
        for c in range(ncyc):
            t = edges[c] + T // 4      # lay mau ngay sau canh len
            if kind == "bit":
                v = value_at(ch[g], t)
                vals.append(v)
            elif kind == "bus":
                v = value_at(ch[g[0]], t)
                vals.append(g[1](v) if v is not None else "")
            else:
                vals.append(g(t))
        if kind == "bit":
            xs, ys = [0], []
            for c, v in enumerate(vals):
                lv = y + H if v == "1" else y
                ys += [lv, lv]
                xs += [c + 1] if c < ncyc - 1 else []
            xs = []
            ys = []
            for c, v in enumerate(vals):
                lv = y + H if v == "1" else y
                xs += [c, c + 1]
                ys += [lv, lv]
            ax.plot(xs, ys, color="#7a0019" if label == "done" else "#1f4e79", lw=1.4)
        else:
            c = 0
            while c < ncyc:
                e = c
                while e + 1 < ncyc and vals[e + 1] == vals[c]:
                    e += 1
                x0, x1 = c + 0.06, e + 1 - 0.06
                filled = vals[c] not in ("", "IDLE")
                d = 0.12
                poly_x = [x0, x0 + d, x1 - d, x1, x1 - d, x0 + d, x0]
                poly_y = [y + H / 2, y + H, y + H, y + H / 2, y, y, y + H / 2]
                ax.fill(poly_x, poly_y,
                        color="#dbe8f5" if filled else "#f2f2f2",
                        ec="#1f4e79" if filled else "#bbbbbb", lw=0.8)
                if vals[c] != "":
                    ax.text((x0 + x1) / 2, y + H / 2, vals[c], ha="center", va="center", fontsize=8)
                c = e + 1
    for c in range(ncyc + 1):
        ax.axvline(c, color="#e5e5e5", lw=0.5, zorder=0)
    ax.set_xlim(-3.2, ncyc + 0.2)
    ax.set_ylim(-0.3, len(rows))
    ax.set_xticks([c + 0.5 for c in range(ncyc)])
    ax.set_xticklabels([str(c - 1) for c in range(ncyc)], fontsize=8)
    ax.set_xlabel("Chu kỳ đồng hồ (tính từ lúc start được lấy mẫu)", fontsize=9)
    ax.set_yticks([])
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    plt.tight_layout()
    plt.savefig(out)
    print("saved", out, "cycles shown:", ncyc)


if __name__ == "__main__":
    main()
