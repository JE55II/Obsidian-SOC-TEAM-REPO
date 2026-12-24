---
type: playbook
Alert name: "Phishing email reported"
owner: "Lead One"
reviewed: 2026-12-01
tags:
  - playbook
---

No customer data in a playbook: no names, no machines, no addresses of a customer.

## When to use

- A user reports a suspicious email, or the mail filter raises a phishing alert.

## Check first

1. Sender address and sending server. Does the domain match the displayed name?
2. Links and attachments. Do not open them on your own machine. Write every link defanged, such as `hxxps://login-portal[.]example/`.
3. Who else received the same email, and who clicked.

## True positive: what to do

1. Ask the customer to remove the email from all mailboxes.
2. For every user who entered a password: reset it and end the open sessions.
3. Put the sender, links and file hashes in the `indicators` property of the ticket, one per entry.
4. Set the verdict to `True positive`.

## False positive: usual causes

- A newsletter or a supplier invoice from a new sender.
- A phishing exercise ordered by the customer.

## Who to tell

The first contact of the endpoint group or security group, from the customer sheet.

## Tickets that use this playbook

![[SOC Tickets shared.base#Linked to this note]]
