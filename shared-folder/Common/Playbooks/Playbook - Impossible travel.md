---
type: playbook
Alert name: "Impossible travel detected"
owner: "Lead Two"
reviewed: 2026-03-02
tags:
  - playbook
---

No customer data in a playbook: no names, no machines, no addresses of a customer.

Test: this playbook was reviewed more than 180 days ago, so it must appear in the *Stale playbooks* view.

## When to use

- One account signs in from two places too far apart for the time between them.

## Check first

1. Is one of the addresses a VPN exit or a cloud proxy of the customer? See "Known normal behaviour" in the customer sheet.
2. Was the second sign-in successful, and did it pass multi-factor authentication?
3. Ask the user, through the customer contact, where they are.

## True positive: what to do

1. Ask the customer to end the sessions and reset the password.
2. Set the verdict to `True positive`.

## False positive: usual causes

- VPN, mobile network or travel announced by the user.

## Who to tell

The first contact of the security group, from the customer sheet.

## Tickets that use this playbook

![[SOC Tickets shared.base#Linked to this note]]
