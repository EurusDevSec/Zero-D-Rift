# P9-T6 review brief (paste this whole file into Codex)

You are reviewing a finished experiment dataset for a graduation thesis. The repository is the current folder. Work
**only** on the six checks below, report in the format at the end, and stop.

## Role and rules

- **Read-only reviewer.** Do not edit, create or delete any file in the repository. No `git add`, commit, push, branch,
  tag or stash.
- Commands that write output may write **only** to a temporary folder outside the repository, called `$OUT` below
  (for example `OUT=$(mktemp -d)`).
- No AWS or other cloud calls, no package installs, no network downloads. Use the Python 3 and the bash tools already
  installed. If a check cannot run, say so in one line and move on; that is not a finding.
- Never open or ask for `~/zdr-p8-raw/`, any `*.tfvars` file, or anything holding AWS account data. Never print an
  account ID, ARN, IP address, endpoint or resource ID in your report; write `<redacted>` and give the file and line.
- Use bash. Run every command from the repository root.

## Context in five lines

- Campaign `campaign-v1`: 93 attempted trials in `experiments/runs/campaign-v1/` (one folder, or "bundle", per trial).
- The dataset is frozen at tag `dataset-v1`. Its analysis outputs are in `experiments/analysis/campaign-v1/coded/`
  (main) and `experiments/analysis/campaign-v1/manifest-only/` (appendix).
- One trial folder, `zdr-h4-20261212T192502Z-002`, has no `manifest.json` and no `hashes.sha256` **by design**. Its
  row is in `coded/no_manifest_trials.csv`. Do not report this as a finding.
- Exclusion rules: `docs/experiments/EXPERIMENT_PLAN.md` §11.2 (four codes). Recorded decisions:
  `docs/experiments/FREEZE_RECORD_campaign-v1_ADDENDUM.md` A7, A9 and A10.
- The document under review is `docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md` ("the audit").

## In scope: six checks

**(a) The analysis reproduces.**

```bash
OUT=$(mktemp -d)
python -I experiments/analysis/classify_analyze.py experiments/runs/campaign-v1 \
  experiments/analysis/classification_campaign-v1_20261214.json "$OUT/coded"
python -I experiments/analysis/classify_analyze.py experiments/runs/campaign-v1 \
  experiments/analysis/classification_campaign-v1_20261214.json "$OUT/mo" --manifest-only
for f in experiments/analysis/campaign-v1/coded/*;         do cmp -s "$f" "$OUT/coded/$(basename "$f")" || echo "DIFF coded/$(basename "$f")"; done
for f in experiments/analysis/campaign-v1/manifest-only/*; do cmp -s "$f" "$OUT/mo/$(basename "$f")"    || echo "DIFF manifest-only/$(basename "$f")"; done
```

Expected: both runs exit 0 and print all hypotheses `PASS`. Only `classification_applied.json` and
`dataset_freeze.json` may differ: the first records the commit it ran from, the second the time and the hash of the
first. Any other `DIFF`, or a difference inside those two files other than commit, time and that hash, is a finding.

**(b) The offline test passes.**

```bash
bash experiments/analysis/tests/classify_analyze_offline.sh
```

Expected: 19 lines starting with `PASS`, exit 0.

**(c) Five sampled bundles are intact and match the ledger.** Bundles:

```text
zdr-h1-20261210T083228Z-007
zdr-h2-20261212T103528Z-014
zdr-h4-20261213T061024Z-017
zdr-h6-20261213T000642Z-005
zdr-bl-20261212T144635Z-006
```

For each one:

```bash
R=<bundle>; D=experiments/runs/campaign-v1/$R
(cd "$D" && sha256sum -c --quiet hashes.sha256) && echo "hashes OK $R"
sha256sum "$D/manifest.json"
grep "^[^,]*,[^,]*,$R," experiments/analysis/campaign-v1/coded/trial_ledger.csv
```

Check that: every hash matches; the ledger's last column (`evidence_manifest_sha256`) equals the sha256 of
`manifest.json`; and `experiment_id`, `trial_number`, `inclusion_status`, `exclusion_reason_code` and `result_status`
in the manifest equal the ledger row. Exception: the three trials listed under `reclassified` in
`coded/classification_applied.json` are meant to differ from their manifest. None of the five above is one of them.

**(d) Every exclusion is allowed and recorded.**

```bash
awk -F, 'NR>1 && $10=="EXCLUDED"{print $3, $5, $7, $11}' experiments/analysis/campaign-v1/coded/trial_ledger.csv
cat experiments/analysis/campaign-v1/coded/no_manifest_trials.csv
```

Check that each code is one of the four in EXPERIMENT_PLAN §11.2, and that each excluded trial is either a declared
warm-up (number 901–906, code `WARMUP_NOT_OFFICIAL`) or named in addendum A7, A9 or A10, or in its window file
`docs/evidence/p9/P9-T*_WINDOW_*.md`, with the same code.

**(e) No secrets or identifiers leaked in tracked files.**

```bash
git ls-files -z | xargs -0 grep -I -n -o -E 'arn:aws:[a-z0-9-]+:[a-z0-9-]*:[0-9]{12}'
git ls-files -z | xargs -0 grep -I -n -o -E '\b(sg|subnet|vpc|i|eni|vol|lt|snap|rtb|igw|nat)-[0-9a-f]{8,17}\b'
git ls-files -z | xargs -0 grep -I -n -o -E '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b' | grep -v -E ':(10|127|0|169\.254|192\.168|172\.(1[6-9]|2[0-9]|3[01]))\.'
git ls-files -z | xargs -0 grep -I -n -o -E '[A-Za-z0-9.-]+\.(eks|rds)\.amazonaws\.com|sqs\.[a-z0-9-]+\.amazonaws\.com/[0-9]{12}'
git ls-files -z | xargs -0 grep -I -n -E 'AKIA[0-9A-Z]{16}|aws_secret_access_key'
```

Known non-findings: the placeholders `000000000000` and `123456789012`; made-up IDs in `infra/terraform/tests/` and
mocks (`0123456789abcdef0`, repeated letters, `0c0ffee`); version numbers and SVG path numbers that look like IPs;
`169.254.169.254`; the public CA host `truststore.pki.rds.amazonaws.com`; made-up hosts in tests and mocks
(`.test.`, `abc`, `h.rds…`); the secret-scanner patterns themselves (`experiments/lib/trial.py`,
`infra/terraform/scripts/check.sh`, `tests/experiments/test_trial.py`). Report only a value that looks real, with file and line and the value replaced by `<redacted>`.

**(f) The audit says what its cited files say.** For the audit's §2.2 (counts), §3 (hypothesis table), §5 (window
table: CLEAN times and caps) and §6 (limits), check each number against the file the row or item cites, for example
`coded/summary_by_experiment.csv`, `coded/hypothesis_decisions.json`, `coded/pairs.csv`, the window files and
`docs/evidence/p9/P9-T5_BILLS_20261214.md`. Rounding to 0.1 is intended. A number that does not match, or a claim with
no file behind it, is a finding.

## Out of scope (do not report these)

- Style, wording preferences, formatting, or how the documents are organised.
- Refactoring or code quality of any script.
- The frozen method, thresholds, sample sizes, targets or exclusion codes. They were fixed before the data.
- New statistics, other tests, or other ways to analyse the data.
- "Best practice" suggestions, tooling, CI, or security hardening beyond check (e).
- Re-designing the experiment, the platform or the thesis.

If you notice something outside scope that seems important, put it in the separate "Not in scope, for later" list
(at most five one-liners, no severity). Do not investigate it further.

## Report format (reply with exactly this)

```text
REVIEWER: <tool and model name as shown to you>
CHECKS RUN: a <ran|could not run>, b <…>, c <…>, d <…>, e <…>, f <…>

FINDINGS (at most 10; write "none" if there are none)
<id>. [BLOCKER|MAJOR|MINOR] <file>:<line>
   Evidence: <the command you ran> -> <the relevant output, short>
   Fix: <one line>

NOT IN SCOPE, FOR LATER (at most 5; or "none")
- <one line>

VERDICT: <one line>
```

Severity: **BLOCKER** = a wrong number or claim, or a leaked identifier or secret. **MAJOR** = a claim with no
evidence in the files. **MINOR** = wording that could mislead a reader. Nothing else is a finding.
