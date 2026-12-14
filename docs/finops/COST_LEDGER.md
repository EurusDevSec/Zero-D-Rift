---
document: COST_LEDGER
status: LIVE (append only; SPEC-P7 D10)
issue: DRF-87 (P7-T3)
basis: gross before credits, account-wide, us-east-1, read by the owner on the Billing console
cap: 100 USD gross for the project (COST_PLAN §4); phase caps in each SPEC
last_reading: 2026-12-14 (December gross 34.17 USD; November read to 27/11, 2.39 USD)
---

# Cost ledger

Rules:
- **gross before credits.** The invoice is 0 because credits cover it, and that is not the cost (COST_PLAN §4 rule 1).
- **One row per reading.** A new reading appends rows; it never edits an old one.
- **A phase's share is a difference** between two account-wide readings, taken before and after its window (cause C7 in [COST_MEASUREMENT](COST_MEASUREMENT.md) §6).
- **A missing reading is `PENDING`**, never 0.
- **Estimates are labelled.** They come from the evidence and never replace a reading.

## 1. Readings (account-wide, cumulative for the month)

| Read on | Period | Gross USD | Source | Evidence |
|---|---|---:|---|---|
| 2026-10-31 | October | 0.00 | Bills, October (status Pending) | `docs/evidence/p2/DRF6_STATE_BACKEND_20261031.md` |
| 2026-11-05 | November to date | ≈ 0.07 (region total; no service table) | Billing home | `docs/evidence/p2/DRF12_CLEANUP_20261105.md` |
| 2026-11-24 | November to date | **0.73** | Bills, Savings → Credits | `docs/evidence/p4/P4_ACCEPTANCE_AUDIT_20261121.md` §6.1 |
| 2026-11-26 | November to date | **1.62** | Bills, Savings → Credits | `docs/evidence/p5/P5_ACCEPTANCE_AUDIT_20261125.md` §6 |
| 2026-11-27 | November to date | **2.39** | Bills, Savings → Credits | `docs/evidence/p6/P6_ACCEPTANCE_AUDIT_20261127.md` §6 |

## 2. By phase and category (gross USD)

There are no Bills by phase. AWS Billing shows services, which map to the ver3 §8.4 categories as follows:
- EKS → `cluster_fixed`;
- EC2 → mixed (system nodes are `cluster_fixed`; batch instances are `variable_compute`; volumes);
- VPC (public IPv4) and Data Transfer → `network`;
- RDS, S3 and Secrets Manager → `data_storage`.

| Phase | Window(s) | EKS | EC2 (mixed) | RDS | VPC | Data Transfer | Secrets, S3 | **Total** | Status | Cap |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|---:|
| P1 | none | — | — | — | — | — | — | 0.00 | `READ` (no resource) | — |
| P2 + P3 + P4 | 04/11, 05/11, 21/11, 22/11 | 0.31 | 0.28 | 0.12 | 0.02 | 0.00 | 0.00 | **0.73** | `READ` 24/11 (combined; the split below is an estimate) | 5 + 3 + 5 |
| P5 | 25/11 | 0.28 | 0.52 | 0.04 | 0.03 | 0.01 | 0.01 | **0.89** | `READ` by difference 1.62 − 0.73 | 4 |
| P6 | 26/11 | 0.23 | 0.46 | 0.05 | 0.02 | 0.01 | 0.00 | **0.77** | `READ` by difference 2.39 − 1.62 | 4 |
| P7 + P8 | 29/11 (joint) | | | | | | | `PENDING` | read 30/11 | P7 2 (D12); window total in the P8 request |
| **Project to date** | | **0.82** | **1.26** | **0.21** | **0.07** | **0.02** | **0.01** | **2.39** | `READ` 27/11 | **100** |

The P5 service split is the difference of the 26/11 and 24/11 service tables. The P6 split is the difference of the 27/11 and 26/11 tables. The "Project to date" row is the 27/11 table, so the rows add up to it.

Estimates inside the combined row, from the evidence, **not readings**:
- P2: about 0.07–0.12 (DRF-12);
- P3: about 0.22 (window 1.05 h × 0.21 USD/h, DRF-37);
- P4: the rest, at most 0.73.

## 3. What the readings show (for the report)

- **Fixed cost dominates.** In every window, EKS plus the two system nodes (in EC2) make up most of the gross, while the batch node lives for minutes. This is the ver3 §8.4 point: Pods at zero is not cost at zero.
- **A window costs about 0.3 USD per hour of stack life.** For P6, about 0.77 USD over about 2.5 h. This rate is what bounds the P9 campaign, together with the cap.
- **Variable compute is not yet separated** from EC2 in any reading. From P7 on, it is computed per run ([COST_MEASUREMENT](COST_MEASUREMENT.md) §3) and reconciled per window (§5).

## 4. Next rows

| When | Row | Who |
|---|---|---|
| 30/11 | P7 + P8 window (29/11): gross by service, the share by difference, and computed variable compute versus billed EC2 batch | owner reads; Claude records |
| 03/12 onward | P9 campaign windows, one row each, plus the delayed-billing append (ROADMAP gate 7) | same |

## 5. December 2026 (appended 10/12)

The 29/11 "P7 + P8 (joint)" row in §2 and the 30/11 and "03/12 onward" rows in §4 did not take place as planned: P7 ran
on 02/12, and P8 ran windows on 05/12 (left running until 07/12, the cost incident), 07/12 and 09/12 (two). November
after 27/11 was not read again; no window ran between 27/11 and 02/12.

### 5.1 Readings (account-wide, December to date)

| Read on | Period | Gross USD | Source | Evidence |
|---|---|---:|---|---|
| 2026-12-07 | December to date | 11.25 (not final; EC2 6.61, EKS 3.57, RDS 0.64, VPC 0.35, Data Transfer 0.06, Secrets 0.02) | billing page, credits | `docs/evidence/p8/P8_L3_WINDOW_20261207.md`, incident section |
| 2026-12-08 | December to date | **19.02** | Bills, credits applied | `docs/evidence/p8/P8_L3_WINDOW_20261207.md`, "Bills read 08/12" |
| 2026-12-10 | December to date | **21.19** | Bills, credits applied | `docs/experiments/FREEZE_RECORD_campaign-v1_ADDENDUM.md` A4 |

Service tables (credits applied, gross before credits; net charges 0.00):

| Read on | EKS | EC2 (mixed) | RDS | CloudWatch | VPC | Data Transfer | Secrets, S3 | **Total** |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 2026-12-08 | 5.61 | 10.91 | 1.11 | 0.65 | 0.56 | 0.13 | 0.05 | **19.02** |
| 2026-12-10 | 6.08 | 11.86 | 1.26 | 1.16 | 0.61 | 0.16 | 0.06 | **21.19** |
| Change | 0.47 | 0.95 | 0.15 | 0.51 | 0.05 | 0.03 | 0.01 | **2.17** |

CloudWatch appears for the first time in December. The §2 category map has no line for it; it is logging, which ver3 §8.4 lists with RDS, storage and network.

### 5.2 By window (gross USD)

Only the 09/12 row is read by difference. The other December rows share one month total and are split with
estimates, so they are labelled.

| Window | USD | Status | Cap |
|---|---:|---|---:|
| P7 `P7-L3-20261202-01` (02/12) | about 1.4 | estimate: computed 1.435, logging and other not included | P7 2 (D12) |
| P8 `P8-L3-20261205-01` (05/12), intended part | about 1–2 | owner decision 07/12 | P8 8 |
| P8 `P8-L3-20261207-01` (07/12) | about 1.4–2.4 | estimate: 4.2 h at 0.34 USD/h (P7 measured, SPEC-P8 §11) up to the 07/12 evidence figure 2.0–2.4 (0.45 USD/h runbook rate plus labs) | P8 8 |
| P8 `P8-L3-20261209-01` and `-02` (09/12) | **2.17** | `READ` by difference 21.19 − 19.02 | P8 8 |
| Idle overrun 05–07/12 (cost incident) | about 13–15 | remainder estimate: 21.19 − the rows above; not a bound | outside the P8 cap |
| **December to date** | **21.19** | `READ` 10/12 | |

P8 total against its cap: about 4.6–6.6 USD (1–2 + 1.4–2.4 + 2.17). Project to date: 2.39 (to 27/11) + 21.19 = about
23.6 USD of the 100 USD cap; about 76 USD left.

### 5.3 Next rows

| When | Row | Who |
|---|---|---|
| day after each P9 window | Bills reading, the window's share by difference, computed variable compute versus EC2 | owner reads; Claude records |

## 6. December 2026, P9 campaign (appended 14/12)

### 6.1 Readings (account-wide, December to date)

| Read on | Period | Gross USD | Source | Evidence |
|---|---|---:|---|---|
| 2026-12-12 | December to date | **25.13** | Bills, credits applied | `docs/evidence/p9/P9-T3_WINDOW_20261210.md`, "Delayed inventory 11/12 and Bills read 12/12" |
| 2026-12-13 | December to date | 26.44 (total only; did not yet show P9-3, P9-R, P9-4) | Bills, credits applied | `docs/evidence/p9/P9-T4_WINDOW_20261213-02.md`, cost section |
| 2026-12-14 | December to date | **34.17** | Bills, credits applied | `docs/evidence/p9/P9-T5_BILLS_20261214.md` §3 |

| Read on | EKS | EC2 (mixed) | RDS | CloudWatch | VPC | Data Transfer | Secrets, S3 | **Total** |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2026-12-12 | 7.01 | 13.90 | 1.44 | 1.77 | 0.71 | 0.19 | 0.10 | **25.13** |
| 2026-12-14 | 9.06 | 18.18 | 2.04 | 3.43 | 0.94 | 0.33 | 0.19 | **34.17** |

### 6.2 By window (gross USD)

| Window | USD | Status | Cap |
|---|---:|---|---:|
| P9-1 `P9-L3-20261210-01` and P9-2 `P9-L3-20261210-02` (10/12) | **3.94** | `READ` by difference 25.13 − 21.19 | P9 17 |
| P9-3 `P9-L3-20261212-01`, P9-R `P9-L3-20261212-02` (12/12), P9-4 `P9-L3-20261213-01` and `P9-L3-20261213-02` (12–13/12) | **9.04** | `READ` by difference 34.17 − 25.13; all four posted (EKS 2.05 against about 21.6 cluster-window hours) | P9 17 |
| **P9 total** | **12.98** | `READ` | **17** |

Window estimates were 5.0 (P9-1, P9-2) and 12.3 (the other four): Bills came to about three quarters of the estimates.
Project to date: 2.39 (to 27/11) + 34.17 = 36.56 USD of the 100 USD cap; about 63.4 USD left.

### 6.3 Computed variable compute against billed (COST_MEASUREMENT §5)

Owner decision 14/12: the unit is one UTC day, read from the Cost Explorer console (no API call), filtered to
c6i.large and m5.large, by purchase option, gross. Details, script and output: `docs/evidence/p9/P9-T5_BILLS_20261214.md` §4.

| Day | Windows | Option | Computed | Billed | Status |
|---|---|---|---:|---:|---|
| 10/12 | P9-1 + P9-2 | On-Demand | 0.194747 | 0.194507 | `WITHIN_TOLERANCE` |
| 10/12 | P9-1 + P9-2 | Spot | 0.016853 (cost-pair arms only) | 0.063995 | `NEEDS_REGISTERED_CAUSE`, no C1–C8 cause: unexplained (§5); observed reason: H2 trials outside the H5 pairs and warm-ups not costed |
| 12/12 | P9-3 + P9-R | On-Demand | 0.189307 bundles; 0.253120 with the baseline 5 re-collection | 0.252773 | bundles `NEEDS_REGISTERED_CAUSE` (baseline 5 cost null); with it `WITHIN_TOLERANCE` |
| 12/12 | P9-3 + P9-R | Spot | 0.018694 (cost-pair arms only) | 0.069941 | `NEEDS_REGISTERED_CAUSE`, no C1–C8 cause: unexplained (§5); observed reason: H2 trials outside the H5 pairs and warm-ups not costed |

Compute part only; Cost Explorer by instance type leaves out the EBS volume.
