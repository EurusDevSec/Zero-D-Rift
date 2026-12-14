#!/usr/bin/env python3
"""Secondary, exploratory statistics on the primary analysis output (P9-T5, DRF-109; owner decisions 4 and 5, 14/12).

Not a hypothesis decision: EXPERIMENT_PLAN §10 decides from the primary output alone. This script reads
`trial_ledger.csv` of a primary output folder and computes, with the standard library only:
  - Clopper–Pearson 95 % interval of each success rate (included official trials, PASS over included);
  - the distribution-free 95 % interval of the H4 median (order statistics, binomial with p = 0.5);
  - what n trials say about a p95: the chance 1 - 0.95^n that n trials include at least one value above the true
    p95, and the smallest n for which that chance reaches 95 %.
No bootstrap (owner decision 5). Every number in the report on these points comes from this output.

Usage: python -I experiments/analysis/secondary.py PRIMARY_OUT > secondary_exploratory.json
"""
import csv
import json
import math
import os
import sys

ALPHA = 0.05


def binom_cdf(k, n, p):
    if k < 0:
        return 0.0
    return sum(math.comb(n, i) * p ** i * (1 - p) ** (n - i) for i in range(0, min(k, n) + 1))


def solve(f, lo=0.0, hi=1.0):
    """Root of a monotone function on [lo, hi] by bisection (60 steps: far below the printed precision)."""
    flo = f(lo)
    for _ in range(60):
        mid = (lo + hi) / 2
        if (f(mid) > 0) == (flo > 0):
            lo, flo = mid, f(mid)
        else:
            hi = mid
    return (lo + hi) / 2


def clopper_pearson(x, n):
    lower = 0.0 if x == 0 else solve(lambda p: (1 - binom_cdf(x - 1, n, p)) - ALPHA / 2)
    upper = 1.0 if x == n else solve(lambda p: binom_cdf(x, n, p) - ALPHA / 2)
    return lower, upper


def median_ci(xs):
    """Ranks (1-based) k and n-k+1 with the largest k such that P(Bin(n, 0.5) <= k-1) <= alpha/2."""
    n, k = len(xs), 0
    while binom_cdf(k, n, 0.5) <= ALPHA / 2:
        k += 1
    if k == 0:
        return None
    s = sorted(xs)
    return {"n": n, "lower_rank": k, "upper_rank": n - k + 1, "lower": s[k - 1], "upper": s[n - k],
            "coverage": round(1 - 2 * binom_cdf(k - 1, n, 0.5), 4)}


def main(out):
    rows = list(csv.DictReader(open(os.path.join(out, "trial_ledger.csv"), encoding="utf-8")))
    inc = [r for r in rows if r["inclusion_status"] == "INCLUDED" and r["official"] == "True"
           and r["data_class"] != "SYNTHETIC"]
    rates = {}
    for exp in sorted({r["experiment_id"] for r in inc}):
        e = [r for r in inc if r["experiment_id"] == exp]
        x = sum(r["result_status"] == "PASS" for r in e)
        lo, hi = clopper_pearson(x, len(e))
        rates[exp] = {"pass": x, "included": len(e), "rate": round(x / len(e), 4),
                      "clopper_pearson_95": [round(lo, 4), round(hi, 4)]}
    h4 = [float(r["duration_seconds"]) for r in inc
          if r["experiment_id"] == "H4_DRIFT_REMEDIATION" and r["result_status"] == "PASS"]
    n = len(h4)
    doc = {"label": "secondary, exploratory; not a hypothesis decision (EXPERIMENT_PLAN §10 uses the primary output)",
           "source": os.path.join(out, "trial_ledger.csv").replace(os.sep, "/"),
           "alpha": ALPHA,
           "success_rates": rates,
           "h4_median_ci": median_ci(h4),
           "h4_p95_coverage": {"n": n, "chance_n_trials_include_one_above_true_p95": round(1 - 0.95 ** n, 4),
                               "n_for_95_percent": math.ceil(math.log(ALPHA) / math.log(0.95))}}
    json.dump(doc, sys.stdout, indent=2, sort_keys=True)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    sys.stdout.reconfigure(newline="\n")
    sys.exit(main(sys.argv[1]))
