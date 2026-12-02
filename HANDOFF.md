# Handoff: pmphealthcare (brain and Katrina)

Update this at the end of every session. Keep it under one screen. Newest first. No patient
detail, no keys, no account ids (this repo is public).

## Where things stand

- 2026-12-01, branch `claude/jolly-archimedes-3mu9i4` (draft PR, not merged until Paul says so):
  Katrina PA gets a learning log on the NP desk (kept on the device, identifier check on save);
  `uninstall.sh` now stops the Jane desk service; `build-installer.sh` packs the Jane files and
  refuses to replace a git checkout. Checked: `bash -n` on both scripts. Not checked: the Swift
  beyond the CI build, and nothing on a Mac. `pmp-brain-installer.command` was not rebuilt.
- Katrina PA: TestFlight build 101 is the latest. Nothing since build 78 has run on a phone.
- Waiting on Paul: whether the NP desk may accept the word "OHIP" and cancer staging (loosens a
  guard, so left alone); missions can run code with no sandbox; iCloud agent sync and the pairing
  code are unsigned.

- Last merged: PR #27. The Macs now update only from the reviewed branch, and the Jane desk
  browser is fenced to Jane's own site.
- Before that: fixes from an independent review of `brain.py`, `crew.py` and the scripts (PR #26);
  Katrina PA reads the Mac status files off the main thread and logs orders sent; the nightly run no
  longer crashes when macOS blocks `~/Downloads` or the Work inbox.
- `katrina/registry.md` was last checked 2026-11-18 and updated 2026-11-20. Live state is always
  the connector, not that page.
- `CLAUDE.md` and this file were added on branch `claude/dreamy-planck-9m88vg`. Not merged until
  Paul says so.

## Open items

From `katrina/registry.md`. The Launch board in Notion "PMP Operator" is the source of truth.

- Bluewater social weekly check (Mon 14:23, first run Nov 23): output not yet seen.
- Weekly career and income scout (Fri 16:20) and Desktop sync progress (hourly) are switched off.
- `bluewater-clinic-site` (private) is the old September preview, superseded. Archive it, don't
  edit it. The iMac's `Virtual Clinic/clinic-site` folder is the same old preview.
- The README's install command clones branch `claude/project-database-daily-agent-6ihxzr`. Check
  that is still the branch the Macs should follow.
- Scheduled-task order to protect: health check (09:00) before team app relay (09:40);
  visibility check (12:15) and position monitor (13:37) before SEO sprint (15:11); nightly review
  (23:30) before the operator brief (06:20).

## Decisions to remember

- Katrina plans and checks. Helpers do the legwork: scout (lookups), builder (scoped change on a
  branch), checker (review before push).
- Clinical-looking conversations are stored as "Clinical session (content not stored)" with a date
  only. The PHI wall wipes anything that looks like a health card number or date of birth.
- Two things leave a Mac, both into Paul's own iCloud Drive: the nightly report and the snapshot
  for the other Mac. Neither holds conversation text.
- No `main` push for `pmphealthcare.ca` or `pmp-portal`, and no changes to scheduled tasks,
  without Paul asking for that exact thing.

## Handoff note for the next session

Format to follow when you finish:

```
Date:
What I changed (file, one line each):
Projects this touches (from xref):
What I checked (compile, status, a lookup that returns the right thing):
What I did not check (for example: not run on a Mac):
Brain note written (topic):
Left half done / next step:
```
