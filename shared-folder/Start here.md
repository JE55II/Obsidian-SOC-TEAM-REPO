# Shared SOC vault: first version

Customers, contacts and tickets here are **fake**. Nothing in this folder runs code, and no community plugin is needed.

## Try it

1. Open [[INC-9003]]. The box at the top should show INC-9001 as a false positive, because the title is known.
2. Open [[INC-9004]]. It should show INC-9002 as a true positive, because the indicator is known, although it is written differently. It should also show Known INC-9010, from a customer that is not in this vault, because the title is on the common list.
3. Open [[INC-9006]]. Both boxes should be empty.
4. Change the verdict of INC-9001, then look at INC-9003 again. The box should follow.
5. Open [[SOC Tickets shared.base]] and use its search box to look for a ticket.
6. Open [[Customer sheet - Acme Corp (fake)]] for the contacts per endpoint group and security group.

## Try the new parts

1. **Due time.** Open [[SOC Tickets shared.base]], view *Overdue*. It should list INC-9003, INC-9004, INC-9006 and the December copy of INC-9008. INC-9007 is low severity, opened on 24 December at 09:00, so it shows "🟢 In time" in *All tickets* until 25 December at 09:00 and joins the list after that. Later, create a ticket yourself: it should show "🟢 In time" in *All tickets*.
2. **Same number twice.** Open [[🏢 Clients/Acme Corp (fake)/🎫 Tickets/2026/12/INC-9008|INC-9008 of December]]. The third box, *Same ticket number*, should show the November note with the same number.
3. **Playbook.** Open [[INC-9007]]. Its `playbook` property links to [[Playbook - Phishing email]], and the box at the top shows INC-9002 as a true positive. The playbook lists INC-9002 and INC-9007 at its end.
4. **Stale playbooks.** Open [[Playbooks.base]], view *Stale playbooks*. It should show only [[Playbook - Impossible travel]].
5. **Handover.** Open [[Handover 2026-12-24 night to day]]. The first list should show the open tickets of Analyst Three only: INC-9007 and INC-9008.
6. **Tickets per analyst.** In [[SOC Tickets shared.base]], view *By analyst* groups the open tickets by owner. Obsidian does not know who you are, so there is no automatic "mine" filter. For your own list, create any note with the property `analyst` set to your name and this line: `![[SOC Tickets shared.base#My tickets]]`.
7. **On-call.** Open [[On-call rota 2026-12]]. The list at the end should show the December copy of INC-9008, which carries the tag `on_call`.
8. **Links.** Open [[SOC links]].

## New ticket

1. In **Settings, Templates**, set the template folder to `Obsidian-Templates/templates` once.
2. **Search the ticket number first** (search box, or Quick switcher). If a note exists, open it and do not create a second one.
3. Create a note named after the ticket, such as `INC-9009`, in the customer's `🎫 Tickets` folder, under the year and the month: `🎫 Tickets/2026/12`.
4. Run **Templates: Insert template** and choose `- Shared SOC ticket`.
5. Fill in client, alert name, severity, your name in `analyst`, and indicators. One indicator per entry.
6. If a playbook exists for this alert, put its link in `playbook`, such as `[[Playbook - Phishing email]]`.
7. Look at the *Same ticket number* box. It must be empty.

**One owner per ticket.** Only the person named in `analyst` changes `status`, `severity` and `verdict`. Everyone else writes in the sections below the properties. Two people changing the same property at the same moment garble it.

## Response due time

The due time is the ticket `date` plus a number of hours for its `severity`. These are **example values, change them**: critical 1 hour, high 4 hours, medium 8 hours, low 24 hours. They sit in one line, `due:`, at the top of `Bases/SOC Tickets shared.base` (open it in a text editor). A ticket stops counting when its `status` is `closed`.

## Shift handover

1. Create a note such as `Handover 2026-12-24 night to day` in `Common/Handover`.
2. Insert the template `- Shift handover` and put your name in `analyst`.
3. Write what to pass on. The lists of open, undecided and overdue tickets fill themselves.

## Playbooks

1. Create a note such as `Playbook - Malware blocked` in `Common/Playbooks` and insert the template `- Playbook`.
2. No customer data in a playbook.
3. After each review, set `reviewed` to the day's date. The *Stale playbooks* view lists playbooks not reviewed for 180 days.

## On-call

The team lead keeps one rota note per month in `Common/On-call`, from the template `- On-call rota`. An on-call ticket is a normal ticket with the extra tag `on_call`.

## Verdict

Every ticket starts as `TBD`. Set it to `True positive` or `False positive` in one of two ways:

- Type in the `verdict` property. Obsidian suggests the values already in use.
- Drag the card in the *Set the verdict* view. This view needs Obsidian 1.14 or newer.

The *Wrong verdict spelling* view should always be empty.

## Common list of known positives

This list is for sites where analysts can open only some customers. It shows everyone the verdict, the indicators and the customer. If every analyst can open every customer, skip it: the tickets already show each other.

1. After you decide a ticket, create a note such as `Known INC-9007` in `Common/Known positives`.
2. Insert the template `- Known positive`, and copy the client, alert name, verdict and indicators from the ticket.
3. Tick `in_common_list` on the ticket. The *To add to the common list* view shows the tickets still missing.

If a verdict changes later, change it in both notes. Search the list in [[Common list.base]].

## New customer

Copy `Obsidian-Templates/ClientFolderTemplate` into `🏢 Clients`, rename it, and fill in the customer sheet.

## Settings in this folder

The `.obsidian` folder here holds four small files and no community plugin: Bases, Templates and Properties on, the template folder set, and "Automatically update internal links" off, so that renaming a note does not rewrite colleagues' notes. If you copy the starter into a vault that already has settings, skip `.obsidian` and set these by hand.

## Self-check

`starter-vault-check/check_vault.py`, next to this folder, checks the notes without Obsidian: `python check_vault.py <path of this folder>`. It expects the fake tickets as delivered. On a vault with real tickets, add `--structure-only`.

It expects these pairs to know each other, and no others:

| Note | Known note | Because |
| --- | --- | --- |
| INC-9003 | INC-9001 | Title |
| INC-9004 | INC-9002 | Indicator |
| INC-9004 | Known INC-9010 | Title |
| INC-9007 | INC-9002 | Title |
| INC-9008 of December | INC-9008 of November | Title |

It expects these tickets to be overdue on 24 December 2026 at 12:00: INC-9003, INC-9004, INC-9006 and INC-9008 of December. It expects INC-9008 to be the only number used twice.
