#!/usr/bin/env python3
"""Report figures for P9-T5 (DRF-109): every H4 and H6 trial as its own mark.

Reads the campaign bundles only (no number is typed here), writes static SVG plus a CSV table view of each chart.
Presentation only: it computes nothing that the frozen analysis (`experiments/lib/trial.py`) decides. The p95 line
uses the same nearest-rank rule (EXPERIMENT_PLAN §10 rule 3).

    python docs/evidence/p9/figures/make_figures.py experiments/runs/campaign-v1 docs/evidence/p9/figures

Deterministic: same bundles -> same bytes. Colors: categorical slots 1-2 of the dataviz reference palette
(validated: CVD dE 26.6, normal-vision dE 35.2; orange < 3:1 on white, so every mark has a label or a table row).
"""
import csv
import glob
import json
import math
import os
import sys

STYLE = """<style>
.viz{--surface:#ffffff;--ink:#191919;--ink2:#666666;--grid:#e5e5e5;--s1:#257de0;--s2:#f47230}
@media (prefers-color-scheme:dark){.viz{--surface:#191919;--ink:#efefef;--ink2:#9c9c9c;--grid:#383838;--s1:#338ced;--s2:#e76624}}
.bg{fill:var(--surface)} .t{fill:var(--ink);font:13px sans-serif} .t2{fill:var(--ink2);font:11px sans-serif}
.h{fill:var(--ink);font:600 15px sans-serif} .grid{stroke:var(--grid);stroke-width:1}
.ref{stroke:var(--ink2);stroke-width:1.5;stroke-dasharray:6 4}
.inc{fill:var(--s1);stroke:var(--surface);stroke-width:2} .exc{fill:var(--surface);stroke:var(--s2);stroke-width:2.5}
.b1{fill:var(--s1)} .b2{fill:var(--s2)}
</style>"""


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def p95(xs):
    xs = sorted(xs)
    return xs[math.ceil(0.95 * len(xs)) - 1]


def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def svg(w, h, label, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" class="viz" viewBox="0 0 {w} {h}" width="{w}" height="{h}" '
            f'role="img" aria-label="{esc(label)}">{STYLE}<rect class="bg" width="{w}" height="{h}"/>'
            + "".join(body) + "</svg>\n")


def write_csv(path, header, rows):
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


def h4_rows(root):
    rows = []
    for d in sorted(glob.glob(os.path.join(root, "zdr-h4-*"))):
        rid = os.path.basename(d)
        n = int(rid.rsplit("-", 1)[1])
        mp = os.path.join(d, "manifest.json")
        if os.path.exists(mp):
            m = load(mp)
            dur = m["result"]["duration_seconds"] if m["result_status"] == "PASS" else None
            st = m["inclusion_status"]
            code = m.get("exclusion_reason_code") or ""
        else:  # runner hung while writing the bundle (P9-T4 evidence, deviation 4); its own result file says why
            r = load(os.path.join(d, "drift", "result-M3.json"))
            dur, st, code = None, "EXCLUDED", "EVIDENCE_PIPELINE_FAILURE (no manifest; observer " + r["outcome"] + ")"
        rows.append((n, rid, dur, st, code))
    return sorted(rows)


def fig_h4(root, out):
    rows = h4_rows(root)
    official = [r for r in rows if r[0] < 900]
    warm = [r for r in rows if r[0] >= 900]
    inc = [r[2] for r in official if r[3] == "INCLUDED"]
    q = p95(inc)
    W, H, x0, x1, yt, yb = 820, 470, 70, 790, 80, 360
    slots = [r[0] for r in official] + [None] + [r[0] for r in warm]
    step = (x1 - x0) / len(slots)
    xpos = {n: x0 + step * (i + 0.5) for i, n in enumerate(slots) if n is not None}
    ymax = 130.0
    y = lambda v: yb - (yb - yt) * v / ymax  # noqa: E731
    b = [f'<text class="h" x="{x0}" y="28">H4 drift remediation: every trial (M3, provider poll 60 s, observer poll 5 s)</text>',
         f'<text class="t2" x="{x0}" y="46">Seconds from the injected change (t0) to the first observer poll that reads the desired state. '
         f'Diagnostic data, before the primary analysis.</text>']
    # legend
    b.append(f'<circle class="inc" cx="{x0 + 6}" cy="62" r="5"/><text class="t2" x="{x0 + 16}" y="66">counted (included, n={len(inc)})</text>')
    b.append(f'<circle class="exc" cx="{x0 + 186}" cy="62" r="5"/><text class="t2" x="{x0 + 196}" y="66">not counted (excluded or warm-up)</text>')
    for v in range(0, 121, 30):
        b.append(f'<line class="grid" x1="{x0}" x2="{x1}" y1="{y(v):.1f}" y2="{y(v):.1f}"/>'
                 f'<text class="t2" x="{x0 - 8}" y="{y(v) + 4:.1f}" text-anchor="end">{v}</text>')
    b.append(f'<text class="t2" x="20" y="{(yt + yb) / 2:.0f}" transform="rotate(-90 20 {(yt + yb) / 2:.0f})" text-anchor="middle">seconds</text>')
    for v, name in ((120.0, "target: p95 ≤ 120 s"), (q, f"p95 (nearest rank) {q:.1f} s")):
        b.append(f'<line class="ref" x1="{x0}" x2="{x1}" y1="{y(v):.1f}" y2="{y(v):.1f}"><title>{esc(name)}</title></line>'
                 f'<text class="t2" x="{x1}" y="{y(v) - 6:.1f}" text-anchor="end">{esc(name)}</text>')
    band = yb + 34
    b.append(f'<text class="t2" x="{x0 - 8}" y="{band + 4}" text-anchor="end">no end</text>'
             f'<line class="grid" x1="{x0}" x2="{x1}" y1="{band}" y2="{band}"/>')
    for n, rid, dur, st, code in rows:
        x = xpos[n]
        counted = st == "INCLUDED" and n < 900
        cy = y(dur) if dur is not None else band
        tip = f"H4 {n}: " + (f"{dur:.1f} s" if dur is not None else "no valid end time") + \
              (", counted" if counted else f", not counted ({code})")
        b.append(f'<circle class="{"inc" if counted else "exc"}" cx="{x:.1f}" cy="{cy:.1f}" r="5"><title>{esc(tip)}</title></circle>')
        b.append(f'<text class="t2" x="{x:.1f}" y="{band + 30}" text-anchor="middle">{n}</text>')
    b.append(f'<text class="t2" x="{x0}" y="{band + 48}">trial number (warm-ups 904, 906 at right). '
             f'H4 2 and 13: drift reverted before the first poll, no valid end time, excluded (addendum A10).</text>')
    b.append(f'<text class="t2" x="{x0}" y="{band + 64}">Observer polls every 5 s: values come in steps of about 5 s; '
             f'5.3–5.7 s means "at most about 5.5 s".</text>')
    with open(os.path.join(out, "fig_h4_trials.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(svg(W, H + 10, "H4 remediation time per trial", b))
    write_csv(os.path.join(out, "fig_h4_trials.csv"), ["trial_number", "run_id", "duration_s", "inclusion_status", "reason"],
              [(n, rid, "" if dur is None else f"{dur:.3f}", st, code) for n, rid, dur, st, code in rows])


def fig_h6(root, out):
    rows = []
    for d in sorted(glob.glob(os.path.join(root, "zdr-h6-*"))):
        rid = os.path.basename(d)
        m = load(os.path.join(d, "manifest.json"))
        a = load(os.path.join(d, "acceptance.json")).get("metrics", {})
        rows.append((m["trial_number"], rid, m["inclusion_status"], m.get("exclusion_reason_code") or "",
                     a.get("rto_s"), a.get("approval_wait_in_rto_s"), a.get("rpo_s")))
    rows.sort()
    W, H = 820, 140 + 40 * len(rows)
    lx, l0, l1, r0, r1, top = 150, 170, 520, 600, 790, 92
    rmax, pmax = 900.0, 450.0
    xr = lambda v: l0 + (l1 - l0) * v / rmax  # noqa: E731
    xp = lambda v: r0 + (r1 - r0) * v / pmax  # noqa: E731
    b = ['<text class="h" x="20" y="28">H6 recovery: every trial (RTO and RPO)</text>',
         '<text class="t2" x="20" y="46">RTO includes the operator\'s typed approvals; the orange part is the recorded approval wait. '
         'Diagnostic data, before the primary analysis.</text>',
         f'<rect class="b1" x="{l0}" y="57" width="12" height="10" rx="2"/><text class="t2" x="{l0 + 18}" y="66">RTO without approval wait</text>',
         f'<rect class="b2" x="{l0 + 180}" y="57" width="12" height="10" rx="2"/><text class="t2" x="{l0 + 198}" y="66">approval wait</text>',
         f'<text class="t" x="{l0}" y="86">RTO (s)</text><text class="t" x="{r0}" y="86">RPO (s)</text>']
    bottom = top + 40 * len(rows)
    for v in range(0, 901, 300):
        b.append(f'<line class="grid" x1="{xr(v):.1f}" x2="{xr(v):.1f}" y1="{top}" y2="{bottom}"/>'
                 f'<text class="t2" x="{xr(v):.1f}" y="{bottom + 16}" text-anchor="middle">{v}</text>')
    for v in range(0, 451, 150):
        b.append(f'<line class="grid" x1="{xp(v):.1f}" x2="{xp(v):.1f}" y1="{top}" y2="{bottom}"/>'
                 f'<text class="t2" x="{xp(v):.1f}" y="{bottom + 16}" text-anchor="middle">{v}</text>')
    for i, (n, rid, st, code, rto, wait, rpo) in enumerate(rows):
        cy = top + 40 * i + 20
        name = f"H6 {n}" + (" (make-up of H6 3)" if n == 6 else "")
        b.append(f'<text class="t" x="{lx}" y="{cy + 4}" text-anchor="end">{esc(name)}</text>')
        if st != "INCLUDED" or rto is None:
            b.append(f'<text class="t2" x="{l0}" y="{cy + 4}">excluded: stopped before t0, no RTO or RPO ({esc(code)})</text>')
            continue
        plat = rto - (wait or 0.0)
        b.append(f'<rect class="b1" x="{l0}" y="{cy - 9}" width="{xr(plat) - l0:.1f}" height="18" rx="2">'
                 f'<title>{esc(name)}: RTO {rto:.1f} s, of which approval wait {wait:.1f} s</title></rect>')
        b.append(f'<rect class="b2" x="{xr(plat) + 2:.1f}" y="{cy - 9}" width="{max(xr(rto) - xr(plat) - 2, 1):.1f}" height="18" rx="2">'
                 f'<title>{esc(name)}: approval wait {wait:.1f} s</title></rect>')
        b.append(f'<text class="t2" x="{xr(rto) + 6:.1f}" y="{cy + 4}">{rto:.0f}</text>')
        b.append(f'<circle class="inc" cx="{xp(rpo):.1f}" cy="{cy}" r="5"><title>{esc(name)}: RPO {rpo:.1f} s</title></circle>')
    b.append(f'<text class="t2" x="20" y="{bottom + 40}">Success 4/5 or better is the registered H6 rule; no RTO target is set. '
             f'Five samples: values are shown one by one, not as a distribution.</text>')
    with open(os.path.join(out, "fig_h6_trials.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(svg(W, H + 10, "H6 RTO and RPO per trial", b))
    write_csv(os.path.join(out, "fig_h6_trials.csv"),
              ["trial_number", "run_id", "inclusion_status", "reason", "rto_s", "approval_wait_in_rto_s", "rpo_s"],
              [(n, rid, st, code, "" if rto is None else rto, "" if w is None else w, "" if p is None else p)
               for n, rid, st, code, rto, w, p in rows])


def main(argv):
    if len(argv) != 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    os.makedirs(argv[2], exist_ok=True)
    fig_h4(argv[1], argv[2])
    fig_h6(argv[1], argv[2])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
