r"""맵의 클리어 경로를 찾는다 (맵을 고친 뒤 실행). Icarus Verilog(iverilog, vvp)가 필요하다.

게임 로직을 따로 만들지 않고 RTL(game_core)을 시뮬레이션해서 찾는다: 발판마다 차지·각도 격자의 점프를
모두 해 보고(sim/route_probe.v), 발판에서 발판으로 가는 그래프에서 가장 짧은 경로를 고른다.

출력: sim/route.vh (tb_play 가 그대로 따라 한다), 경로 요약, 기믹(벽 튕김, 좌우 넘어가기) 없이도 깰 수 있는지.
사용:  python tools/find_route.py
"""
import heapq
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / "sim" / "work"
COLS, ROWS, TILE = 40, 30, 16
LINE = re.compile(r"ch=(\d+) ang=(\d+) -> s=(\d+) x=(-?\d+) y=(-?\d+) st=(\d+) n=(\d+) b=(\d+) w=(\d+)")


def build():
    WORK.mkdir(exist_ok=True)
    for f in list((ROOT / "rtl").glob("*.mem")):
        (WORK / f.name).write_bytes(f.read_bytes())
    rtl = [str(ROOT / "rtl" / n) for n in ("game_core.v", "map_rom.v", "trig_rom.v")]
    subprocess.run(["iverilog", "-g2005", "-I", str(ROOT / "rtl"), "-I", str(ROOT / "sim"), "-s", "route_probe",
                    "-o", str(WORK / "route_probe.vvp"), str(ROOT / "sim" / "route_probe.v"), *rtl], check=True)


_cache = {}


def probe(s, x, y, ch=None, ang=None):
    if (s, x, y, ch, ang) in _cache:
        return _cache[(s, x, y, ch, ang)]
    args = ["vvp", "route_probe.vvp", f"+s={s}", f"+x={x}", f"+y={y}"]
    if ch is not None:
        args += [f"+ch={ch}", f"+ang={ang}"]
    out = subprocess.run(args, cwd=WORK, capture_output=True, text=True).stdout
    keys = ("ch", "ang", "s", "x", "y", "st", "n", "b", "w")
    _cache[(s, x, y, ch, ang)] = [dict(zip(keys, map(int, m))) for m in LINE.findall(out)]
    return _cache[(s, x, y, ch, ang)]


class Map:
    def __init__(self):
        self.screens = json.loads((ROOT / "pc" / "map.json").read_text(encoding="utf-8"))["screens"]

    def solid(self, s, ty, tx):
        tx %= COLS
        if ty > ROWS - 1:
            s, ty = s - 1, ty - ROWS
        if s < 0 or s >= len(self.screens):
            return "#"
        c = self.screens[s][ty][tx]
        return c if c in "#~" else ""

    def platform(self, r):
        """착지 결과 → 발판 이름 (화면, 행, 연속 구간의 시작 칸)."""
        if r["st"] == 3:
            return "GOAL"
        s, ty = r["s"], r["y"] // TILE + 1
        tx = (r["x"] + 8) // TILE % COLS
        if not self.solid(s, ty, tx):
            tx = (r["x"] // TILE) % COLS if self.solid(s, ty, r["x"] // TILE) else ((r["x"] + 15) // TILE) % COLS
        start = tx
        for _ in range(COLS):
            if not self.solid(s, ty, start - 1):
                break
            start -= 1
        else:
            start = 0                                   # 한 줄이 전부 발판 (바닥)
        ss, row = (s - 1, ty - ROWS) if ty > ROWS - 1 else (s, ty)
        return (ss, row, start % COLS)


def robustness(results, mp, r, target):
    """차지 ±4, 각도 ±5 를 틀려도 같은 발판에 닿는 이웃 수 (0~8)."""
    return sum(1 for o in results if o is not r and abs(o["ch"] - r["ch"]) <= 4 and abs(o["ang"] - r["ang"]) <= 5
               and mp.platform(o) == target)


def explore(mp, start):
    """발판 그래프. edges[from][to] = [(견고함, 점프, 출발 위치)]"""
    reps = {mp.platform(start): [(start["s"], start["x"], start["y"])]}
    edges, todo, seen = {}, [mp.platform(start)], set()
    while todo:
        p = todo.pop(0)
        if p in seen or p == "GOAL":
            continue
        seen.add(p)
        for pos in reps[p]:
            res = probe(*pos)
            by = {}
            for r in res:
                q = mp.platform(r)
                if q != p:
                    by.setdefault(q, []).append(r)
            for q, rs in by.items():
                for r in rs:
                    edges.setdefault(p, {}).setdefault(q, []).append((robustness(res, mp, r, q), r, pos))
                if q != "GOAL" and q not in reps:
                    xs = sorted(rs, key=lambda r: r["x"])
                    reps[q] = list({(r["s"], r["x"], r["y"]) for r in (xs[0], xs[len(xs) // 2], xs[-1])})
                    todo.append(q)
        print(f"  발판 {p}: {len(edges.get(p, {}))}곳으로 갈 수 있음", flush=True)
    return edges


def shortest(edges, src, allow=lambda r: True):
    """점프 수가 가장 적은 경로 (같으면 견고한 점프 우선)."""
    best, heap, prev = {src: 0}, [(0, 0, src)], {}
    tie = 0
    while heap:
        cost, _, p = heapq.heappop(heap)
        if p == "GOAL":
            path = []
            while p != src:
                path.append(p)
                p = prev[p]
            return [src] + path[::-1]
        if cost > best.get(p, 1e9):
            continue
        for q, js in edges.get(p, {}).items():
            ok = [j for j in js if allow(j[1])]
            if not ok:
                continue
            c = cost + 1 + (8 - max(j[0] for j in ok)) / 100
            if c < best.get(q, 1e9):
                best[q], prev[q] = c, p
                tie += 1
                heapq.heappush(heap, (c, tie, q))
    return None


def replay(mp, path, start):
    """경로를 실제 착지 위치에서 이어 가며 점프를 확정한다. 막히면 앞 점프를 다른 것으로 바꿔 본다."""
    def go(pos, k):
        if k == len(path):
            return []
        res = probe(*pos)
        nxt = path[k]
        cand = [r for r in res if mp.platform(r) == nxt]
        cand.sort(key=lambda r: (-robustness(res, mp, r, nxt), abs(r["ang"] - 90)))
        tried = set()
        for r in cand:
            land = (r["s"], r["x"], r["y"])
            if land in tried or len(tried) >= 6:
                continue
            tried.add(land)
            rest = go(land, k + 1)
            if rest is not None:
                r = dict(r, rob=robustness(res, mp, r, nxt), frm=pos, to=nxt)
                return [r] + rest
        return None

    jumps = go((start["s"], start["x"], start["y"]), 1)
    if jumps is None:
        sys.exit("오류: 실제 착지 위치에서 경로를 이어 가지 못했습니다")
    return jumps


def main():
    build()
    mp = Map()
    m = json.loads((ROOT / "pc" / "map.json").read_text(encoding="utf-8"))["start"]
    start = {"s": m["screen"], "x": m["x"], "y": m["y"], "st": 0}
    edges = explore(mp, start)
    src = mp.platform(start)
    path = shortest(edges, src)
    if not path:
        sys.exit("오류: 클리어 경로가 없습니다")
    jumps = replay(mp, path, start)

    print(f"\n경로: 점프 {len(jumps)}번")
    for i, r in enumerate(jumps, 1):
        tags = ("  벽 튕김" if r["b"] else "") + ("  좌우 넘어감" if r["w"] else "")
        print(f"  {i:2d}. 화면 {r['frm'][0]} ({r['frm'][1]:3d},{r['frm'][2]:3d}) 차지 {r['ch']:2d} 각도 {r['ang']:3d} → {r['to']}"
              f"  여유 {r['rob']}/8{tags}")
    for name, allow in (("벽 튕김", lambda r: not r["b"]), ("좌우 넘어가기", lambda r: not r["w"])):
        alt = shortest(edges, src, allow)
        print(f"{name} 없이: " + (f"깰 수 있음 (점프 {len(alt) - 1}번)" if alt else "깰 수 없음 (필수 기믹)"))

    lines = ["// route.vh — tools/find_route.py 가 만든 클리어 경로 (손으로 고치지 않는다)",
             f"localparam integer NJ = {len(jumps)};", "reg [7:0] r_ch [0:NJ-1];", "reg [7:0] r_an [0:NJ-1];",
             "task load_route;", "    begin"]
    lines += [f"        r_ch[{i}] = {r['ch']}; r_an[{i}] = {r['ang']};" for i, r in enumerate(jumps)]
    lines += ["    end", "endtask", ""]
    (ROOT / "sim" / "route.vh").write_text("\n".join(lines), encoding="utf-8")
    print("sim/route.vh 저장")


if __name__ == "__main__":
    main()
