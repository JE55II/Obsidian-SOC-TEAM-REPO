---
type: customer
client: "Acme Corp (fake)"
criticality: high
team_lead: "Lead One"
support_hours: "24/7"
reviewed: 2026-12-24
---

# Customer sheet

## Contacts

| Name | Role | Phone | Email | Available |
| --- | --- | --- | --- | --- |
| Alice Martin | Security manager | +33 1 99 00 10 01 | alice.martin@acme.example | Working days, 08:00 to 18:00 |
| Bruno Petit | Server team lead | +33 1 99 00 10 02 | bruno.petit@acme.example | 24/7 on call |
| Chloe Durand | Workstation support | +33 1 99 00 10 03 | chloe.durand@acme.example | Working days, 07:00 to 19:00 |
| David Leroy | Identity administrator | +33 1 99 00 10 04 | david.leroy@acme.example | Working days, 09:00 to 17:00 |

## Endpoint groups

Who to call when an alert concerns one of these machines.

| Endpoint group | What it contains | First contact | Backup contact | We may isolate without asking |
| --- | --- | --- | --- | --- |
| ACME-Workstations | Office laptops and desktops | Chloe Durand | Alice Martin | Yes |
| ACME-Servers | Windows and Linux servers | Bruno Petit | Alice Martin | No, call first |
| ACME-Executives | Laptops of the management board | Alice Martin | Chloe Durand | No, call first |
| ACME-Production | Factory control machines | Bruno Petit | Alice Martin | **Never** |

## Security groups

Who to call when an alert concerns an account or a group membership.

| Security group | What it gives access to | First contact | Backup contact | Who approves a change |
| --- | --- | --- | --- | --- |
| ACME-Domain-Admins | Full control of the domain | David Leroy | Alice Martin | Alice Martin |
| ACME-VPN-Users | Remote access | David Leroy | Chloe Durand | David Leroy |
| ACME-Finance | Finance file share and payment tool | Alice Martin | David Leroy | Alice Martin |

## Escalation

1. First contact of the endpoint group or security group.
2. Backup contact, after 15 minutes without an answer.
3. Alice Martin, for every incident of high severity.

## Known normal behaviour

- The VPN exit address `203.0.113.10` triggers "Impossible travel" alerts. See [[INC-9001]].

## Tickets of this customer

![[SOC Tickets shared.base#This customer]]
