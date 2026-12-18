"""Checks the DAILY CHALLENGE pieces (levels/daily/chunks.txt) and works out
each piece's par time (seconds of the S-rank route through it).

python3 tools/daily_check.py [piece names...] [--write] [--days N]

Every piece is put between the start and the exit and run through
tools/check_level.py (the exit and every gem must be reached) and
tools/s_times.py (the route time). --write puts the par times into the
pieces' "===" lines, which scripts/daily.gd adds up for the day's S time.
--days N also checks N whole generated levels, if they were dumped to
/tmp/daily_days/ by the game (see the comment in scripts/daily.gd).
"""
import contextlib
import glob
import io
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CHUNKS = os.path.join(HERE, "..", "levels", "daily", "chunks.txt")
sys.path.insert(0, HERE)
import check_level as cl  # noqa: E402
import s_times as st  # noqa: E402


def read_chunks():
    chunks = []
    cur = None
    for raw in open(CHUNKS, encoding="utf-8").read().replace("\r", "").split("\n"):
        line = raw.rstrip()
        if line.startswith("==="):
            parts = line[3:].split()
            cur = {"name": parts[0], "diff": int(parts[1]), "rest": parts[2:], "rows": []}
            chunks.append(cur)
        elif cur is not None and line and not line.startswith(";"):
            cur["rows"].append(line)
    return chunks


def level_text(blocks):
    out = ["name: daily test", "theme: graveyard", "abilities: jump double dash wall slam", "---"]
    for rows in blocks:
        out += [r.replace("1", ".").replace("2", ".").replace("3", "o") for r in rows] + [""]
    return "\n".join(out)


def run_check(path):
    """check_level.py's report line, with cannons on (the daily pieces use them)."""
    old_init = cl.Level.__init__

    def init(self, *a, **k):
        old_init(self, *a, **k)
        self.cannons = True

    cl.Level.__init__ = init
    old_argv = sys.argv
    sys.argv = ["check_level.py", path]
    buf = io.StringIO()
    try:
        with contextlib.redirect_stdout(buf):
            cl.main()
    finally:
        sys.argv = old_argv
        cl.Level.__init__ = old_init
    return buf.getvalue()


def s_route(path):
    """The route time in seconds (s_times.py without its slack or rounding)."""
    st.HUMAN_SLACK = (100.0, 0.0)  # its half-second rounding becomes 0.005 s
    with contextlib.redirect_stdout(io.StringIO()):
        t = st.s_time(path)
    return None if t is None else t / 100.0


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("-") and not a.isdigit()]
    chunks = read_chunks()
    start, rest, exit_ = chunks[0], chunks[1], chunks[2]
    tmp = tempfile.mkdtemp()
    base_path = os.path.join(tmp, "base.txt")
    open(base_path, "w").write(level_text([start["rows"], rest["rows"], exit_["rows"]]))
    base = s_route(base_path) or 0.0
    print("start + rest + exit: %.1f s" % base)
    pars = {}
    bad = 0
    for c in chunks[3:]:
        if names and c["name"] not in names:
            continue
        widths = {len(r) for r in c["rows"]}
        path = os.path.join(tmp, c["name"] + ".txt")
        open(path, "w").write(level_text([start["rows"], rest["rows"], c["rows"], exit_["rows"]]))
        check = run_check(path).strip().split("\n")[-1]
        ok = "exit OK" in check and "missing" not in check
        t = s_route(path)
        par = max(0.5, round((t or 0.0) - base, 1))
        pars[c["name"]] = par
        if not ok or t is None or len(widths) > 1:
            bad += 1
        print("%-10s d%d  %s  par %.1f s%s" % (c["name"], c["diff"], check.split(": ", 1)[-1],
              par, "" if len(widths) == 1 else "  ROWS NOT THE SAME WIDTH %s" % sorted(widths)))
    if "--days" in sys.argv:
        for path in sorted(glob.glob("/tmp/daily_days/*.txt")):
            print(run_check(path).strip().split("\n")[-1])
    if "--write" in sys.argv:
        text = open(CHUNKS, encoding="utf-8").read()

        def fix(m):
            parts = m.group(1).split()
            if parts[0] not in pars:
                return m.group(0)
            extra = [p for p in parts[2:] if not re.match(r"^[\d.]+$", p)]
            return "=== " + " ".join([parts[0], parts[1], "%.1f" % pars[parts[0]]] + extra)

        text = re.sub(r"(?m)^=== (.*)$", fix, text)
        open(CHUNKS, "w", encoding="utf-8").write(text)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
