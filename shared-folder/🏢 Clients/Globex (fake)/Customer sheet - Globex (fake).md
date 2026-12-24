---
type: customer
client: "Globex (fake)"
criticality: medium
team_lead: "Lead Two"
support_hours: "Working days, 08:00 to 18:00"
reviewed: 2026-12-24
---

# Customer sheet

## Contacts

| Name | Role | Phone | Email | Available |
| --- | --- | --- | --- | --- |
| Emma Moreau | IT manager | +33 1 99 00 20 01 | emma.moreau@globex.example | Working days, 08:00 to 18:00 |
| Farid Benali | Network and servers | +33 1 99 00 20 02 | farid.benali@globex.example | Working days, 08:00 to 18:00 |
| Grace Simon | Accounts and email | +33 1 99 00 20 03 | grace.simon@globex.example | Working days, 09:00 to 17:00 |

## Endpoint groups

Who to call when an alert concerns one of these machines.

| Endpoint group | What it contains | First contact | Backup contact | We may isolate without asking |
| --- | --- | --- | --- | --- |
| GLX-Workstations | All user computers | Emma Moreau | Farid Benali | Yes |
| GLX-Servers | All servers | Farid Benali | Emma Moreau | No, call first |

## Security groups

Who to call when an alert concerns an account or a group membership.

| Security group | What it gives access to | First contact | Backup contact | Who approves a change |
| --- | --- | --- | --- | --- |
| GLX-Domain-Admins | Full control of the domain | Farid Benali | Emma Moreau | Emma Moreau |
| GLX-Mail-Admins | Email administration | Grace Simon | Emma Moreau | Emma Moreau |

## Escalation

1. First contact of the endpoint group or security group.
2. Emma Moreau, after 30 minutes without an answer.

## Known normal behaviour

- None recorded yet.

## Tickets of this customer

![[SOC Tickets shared.base#This customer]]
