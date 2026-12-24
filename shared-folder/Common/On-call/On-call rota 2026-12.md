---
type: on-call rota
month: 2026-12
reviewed: 2026-12-24
tags:
  - on_call
---

One person keeps this note: the team lead. Fill one row per week.

| Week | From | To | On call | Backup | Phone |
| --- | --- | --- | --- | --- | --- |
| 49 | 2026-11-30 | 2026-12-06 | Analyst Three | Analyst One | +33 1 99 00 30 03 |
| 50 | 2026-12-07 | 2026-12-13 | Analyst One | Analyst Two | +33 1 99 00 30 01 |
| 51 | 2026-12-14 | 2026-12-20 | Analyst Two | Analyst Three | +33 1 99 00 30 02 |
| 52 | 2026-12-21 | 2026-12-27 | Analyst Three | Analyst One | +33 1 99 00 30 03 |

## During on-call

1. Search the ticket number before you create a note.
2. Create the ticket in the customer's `🎫 Tickets` folder with the usual template `- Shared SOC ticket`. Add the tag `on_call` under `soc_operation`.
3. Look in the customer sheet for who to call, and whether we may isolate without asking.
4. At the end of the night, write a handover note in `Common/Handover`.

## Reply sentences

- We received an alert due to …
- We are closing the alert as a legitimate true positive.
- We are closing it as a false positive.
- Is this activity legitimate? Should we place an exception on this user?

## On-call tickets

![[SOC Tickets shared.base#On-call tickets]]
