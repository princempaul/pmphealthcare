# Handoff: pmphealthcare (brain and Katrina)

Update this at the end of every session. Keep it under one screen. Newest first. No patient
detail, no keys, no account ids (this repo is public).

## Where things stand

- 2026-12-05: PR #33 merged, build 122 uploaded for iPhone and Mac. Katrina PA: the "Needs Paul" lines of the current nightly review show on the Tower as items
  (lines that look like patient detail are dropped); a search screen over everything on the
  device; Siri phrases "Read my brief" and "What's due"; briefs refresh in the background; on the
  Mac the menu bar item keeps refreshing with the window closed. Checked: CI build and both
  uploads. Not checked: anything on a device.
- 2026-12-04: PR #31 merged, build 118 uploaded for iPhone and, for the first time, for Mac.
  Katrina PA now has: Today (device calendar on the Tower with overlap flags; event names never
  leave the device), Deadlines (renewals and filings with reminders), every dated agent report
  from the Notion Briefs page beside the briefs (`agent_report` in Dispatch), and on the Mac a
  sidebar, a menu bar item and Go shortcuts. The workflow has a `testflight-mac` job that runs
  after the iPhone upload and cannot block it. Checked: CI build and both uploads. Not checked:
  anything on a device.
- 2026-12-04: nightly tasks replaced at Paul's request. One task, "Nightly review and agent memory
  (23:30)", now runs in a small dedicated session ("Nightly review runner", Sonnet) and does both
  jobs. The two old tasks are switched off, not deleted. The old session was stuck on a repo setup
  error and held about 800k tokens. The runner has Notion, Gmail, Calendar and Cloudflare but no
  GitHub access (that needs push access, which was not given), so its GitHub step reports
  "not available". First run: the night of Dec 4.
- 2026-12-03: PR #30 merged. Katrina PA has a Briefs screen. It reads the newest "Operator brief"
  and "Nightly review" pages from Notion with a read-only integration token Paul saves in Settings
  (Keychain), keeps the last copy on the device, shows them on the Tower, and raises a Tower item
  when today's brief or last night's review is missing. Dispatch can read them too
  (`operator_brief`). Not checked: against live Notion, because the token exists only on Paul's
  phone.
- 2026-12-03: `main` now exists in this repo, at the default branch's head. The 23:30 review and
  the daily memory task had failed for two nights because their session clones `main` and there was
  none. Nobody works on `main` and it is behind the default branch, which is still the one the Macs
  follow. Keep `main` or the nightly tasks stop again. First run with it: the night of Dec 3.
- Katrina PA: TestFlight build 122 is the latest (iPhone and Mac). GitHub often cancels the Mac build job for lack
  of a runner; that is their capacity, not the code, and one re-run has passed each time. Nothing since build 78 has run on a phone.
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

## Claude use: keeping tokens low (5 Dec 2026)

- One topic, one session. Start a new session for a new job; a long session re-reads its whole history on every message.
- The long "Personal Assistant Katrina setup" session should be retired once this PR is merged. Start the next app batch in a fresh session that reads this file first.
- Scheduled tasks: lookups and relays on the small model, checks on the middle model, the strongest model only where it writes to a live site. Give a task only the connectors its prompt names.
- Proposed to Paul, not done (he has to ask for each by name): Jane emails off the strongest model; trim the connector lists on six tasks; fold "Search Console weekly" into the Monday visibility check; delete seven dead tasks; archive the stuck "Personal project database and daily agent" session.
- After the code review of the PR #33 batch: brief text read aloud or sent to chat is now filtered for patient detail; "Needs Paul" parsing no longer swallows bullets that start with needs/watch/changed/checked; the Mac menu bar keeps refreshing when the window is open but the app is behind another one. Not built on a device.

## State at 5 Dec 2026, 00:10 Toronto

- Build 127 is on TestFlight for iPhone and Mac (PR #35 merged). Not yet run on a device.
- Scheduled tasks: seven dead ones deleted and the stuck "Personal project database and daily agent" session archived, both at Paul's request. The two old nightly tasks stay off.
- New nightly review (23:30): first run wrote "Nightly review — 2026-12-04" in Notion, then stopped at a Notion update permission prompt before the index and memory rewrite. Paul has to approve it with "always allow" in the "Nightly review runner" session. At 00:10 the session still showed the prompt.
- Still Paul's: set the two Jane emails and the Search Console check to Sonnet in the Claude app on the Mac (cannot be changed from a cloud session); find out why the Friday social run of 4 Dec ended in 3 seconds.
- Next app work starts in a new session that reads this file first.

## State at 29 Dec 2026

- Supabase pmp-portal paused on 27 Dec (the iMac ping had stopped) and was restored on 28 Dec. A daily GitHub Actions run, "Supabase keepalive" (04:17 Toronto), now keeps it awake from the cloud (PR #38). First run passed.
- New Notion database "Work log" under PMP Operator: one row per thing done, decided or learned. Every repo's CLAUDE.md now says read it first and add rows before finishing (PRs #37, pmphealthcare.ca #3, pmp-portal #2).
- The new nightly prompt (Work log step and Supabase check) is in `cloud/nightly-review-prompt.md`. Paul has to paste it into the live task on claude.ai; a session can't change it.
- Still Paul's: Jane and Search Console tasks to Sonnet on the Mac; decide between operator brief, Morning brief and Heartbeat; iMac jobs unverified.
