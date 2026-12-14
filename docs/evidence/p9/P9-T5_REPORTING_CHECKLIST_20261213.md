# P9-T5 — Reporting checklist (presentation only, 13/12)

Issue DRF-109. Requested by the owner through the coordinator, 13/12. This list checks **how results are
presented**. It does not change any registered rule of EXPERIMENT_PLAN §10 (decision rules, nearest-rank p95,
success denominators). Any extra analysis it suggests is marked "secondary, exploratory" and needs the owner's
approval before it goes in.

State of what is checked: the draft `P9-T5_ANALYSIS_20261213.md`, the figures in `figures/`, and the frozen
`trial.py analyze` outputs of the diagnostic run. The primary analysis has not run yet.

## Sources (read 13/12)

| Source | Read from | Verified |
|---|---|---|
| T. Hoefler, R. Belli, "Scientific Benchmarking of Parallel Computing Systems: Twelve ways to tell the masses when reporting performance results", SC '15, Austin, TX, 15–20 Nov 2015, DOI 10.1145/2807591.2807644 | author copy, `htor.inf.ethz.ch/publications/img/hoefler-scientific-benchmarking.pdf` (title, venue, DOI and the 12 rules read from the PDF text) | yes; the ACM DL page returned 403 and was not read |
| ACM, "Artifact Review and Badging", Version 1.1, 24 Aug 2020 | `acm.org/publications/policies/artifact-review-and-badging-current` | yes |

Rule wordings below are paraphrases, not quotations.

## 1. Hoefler & Belli, 12 rules

| # | Rule (paraphrase) | State | Reason (one line) |
|---|---|---|---|
| 1 | For speedups, say what the base case is and give its absolute performance; more generally, never give a ratio without the absolute values | Met | No speedup is claimed. The one ratio (H5) is shown with the absolute USD of both arms for every pair |
| 2 | Give the reason when only a subset of benchmarks or resources is reported; report all results, not only the best | Met | Every attempted trial is in the ledger and the figures, excluded and warm-up runs marked with their code; M1 is reported as a limitation |
| 3 | Use the arithmetic mean only to summarize costs; use the harmonic mean for rates | Not applicable | Latencies are summarized by median and nearest-rank p95; no mean of rates or times is reported as a result |
| 4 | Do not summarize ratios; summarize the underlying costs instead (geometric mean only if they are missing) | Met | H5 uses the ratio of summed pair costs (§10 rule 6), not a mean of pair ratios |
| 5 | Say whether measurements are deterministic; for nondeterministic data, give confidence intervals | Not met | The data are nondeterministic and no interval is reported. A bootstrap interval would be secondary, exploratory: owner question |
| 6 | Do not assume a normal distribution without checking | Met | Only rank statistics (median, nearest-rank p95) are used; the H4 data are visibly two-mode, and no normal-based interval is computed |
| 7 | Compare nondeterministic data with a sound method (e.g., non-overlapping confidence intervals, ANOVA) | Not met, if a comparison is shown | Decisions compare against fixed targets (sound as registered). Any IDP-versus-manual time comparison in the text has no test or interval yet; either state it as descriptive or add a secondary analysis (owner question) |
| 8 | Check whether mean or median is meaningful; worst-case questions may need other percentiles | Met | p95 is the registered statistic; the H4 median is shown to be shaped by the trial cadence (analysis §5); owner question 2.3.2 decides whether it is printed |
| 9 | Document every varying factor and its levels and the full setup (software, hardware, methods) | Partly met | Manifests and the freeze record hold versions, digests, region, instance and capacity types, session and position; the paper still needs one setup table |
| 10 | For parallel timing, state how times were measured, synchronized and summarized | Met in the artifact, carry into the paper | Start and end events, the 5 s poll, the clock check and nearest-rank are defined in EXPERIMENT_PLAN §6, §10, §15.1; the paper must restate them |
| 11 | Where possible, show upper performance bounds | Met for H4; not applicable elsewhere | H4 is bounded by one provider poll interval (60 s) plus about 1 s of apply, and the figure shows it; H1, H2, H6 have no stated bound |
| 12 | Plot enough to interpret the results; connect points by lines only when interpolation is valid | Met for H4 and H6; frozen charts not yet inspected | The new figures show every trial as a dot or bar, excluded ones marked, no lines; the frozen `trial.py` charts (H1, H2) were not opened yet |

## 2. ACM Artifact Review and Badging v1.1

Badges are awarded by a venue's reviewers; this is a readiness check, not a claim.

| Badge | Requirement (paraphrase) | State | Reason (one line) |
|---|---|---|---|
| Artifacts Available | author-created artifacts placed on a publicly accessible archival repository with a DOI or link and a unique identifier; personal web pages do not qualify | Not met | The repository is not yet archived with a DOI (e.g. an institutional or open archival repository); a Git hosting link alone is not an archive with a declared permanence plan |
| Artifacts Evaluated – Functional | artifacts are documented, consistent, complete and exercisable, with evidence of verification | Not met yet | The analysis is exercisable offline from the bundles, but the frozen `analyze` refuses the folder until decision 2.2; re-running the trials needs an AWS account, which must be documented |
| Artifacts Evaluated – Reusable | Functional, plus very careful documentation and structure that ease reuse | Not targeted | Not planned for the thesis deadline |
| Results Reproduced | main results obtained by another person or team, partly with the authors' artifacts | Not applicable | Needs a different team; the P9-T6 review is by the same owner's tooling and does not count |
| Results Replicated | main results obtained by another team without the authors' artifacts | Not applicable | As above |

**Wording point from the same page.** ACM defines repeatability (same team, same setup), reproducibility (different
team, same setup) and replicability (different team, different setup). Running `trial.py analyze` twice ourselves
is **repeatability** of the computation. The paper should use "reproducible" only for what another team could do with
the published artifact, and say that it was not done by another team.

## 3. Items that need the owner

1. Rule 5: add a bootstrap interval as a secondary, exploratory analysis, or state "no interval; every point shown"
   as a limitation.
2. Rule 7: how manual-baseline versus IDP figures are compared in the text (descriptive only, or a secondary test).
3. Artifacts Available: whether to archive the repository and dataset with a DOI after `dataset-v1`.
