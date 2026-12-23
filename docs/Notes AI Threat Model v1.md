# Notes AI: Threat Model v1

Aziz · Draft, 22 December 2026 · STRIDE-lite · All controls are planned, none verified yet

## Scope

This model covers one new data flow: a signed-in user asks the app to summarize, or answer a question about, one of their notes.

Out of scope for v1: the CI/CD trust chain, account-level compromise, and the rest of the notes CRUD features. CI/CD should be the next addition.

## Data flow and trust boundaries

```text
Browser
  | TB1  internet, HTTPS
CloudFront
  | TB2  VPC origin, HTTP
Internal ALB
  | TB3  security group
App (private subnet) ---- TB4 ----> RDS (note + owner)
  | TB5  PrivateLink
Bedrock (EU inference profile)

App ---- TB6 ----> CloudWatch Logs
SSM (token signing keys) ----> App
```

A trust boundary is a point where data passes between components that trust each other differently. Threats concentrate there.

## Assets

- Note content, which is private to its owner
- User tokens
- The app’s IAM role and the token signing keys
- AWS credits, since every model call costs money
- The record of who asked for what

## Method

1. Fix the scope to one flow, so the model can be finished and tested.
2. List the assets by asking what would hurt if it leaked, changed or ran out.
3. Draw the flow and mark every trust boundary.
4. At each boundary and component, ask the six STRIDE questions:
   - **Spoofing:** can someone pretend to be another user or component?
   - **Tampering:** can data or config be changed on the way or at rest?
   - **Repudiation:** can someone deny an action because there’s no record?
   - **Information disclosure:** can someone read what they shouldn’t?
   - **Denial of service:** can someone break it or run up the bill?
   - **Elevation of privilege:** can someone gain more access than intended?
5. Rate each threat High, Medium or Low from how likely it is and how much damage it does.
6. For each one, choose to mitigate, accept or remove the feature.
7. Give every control a test. A control without a test is only an intention.
8. Revisit when the flow changes, and at the end of the project.

**Worked example.** The app receives a note ID from the browser. The asset is another user’s note. The question is information disclosure: what if I change the ID? A valid login doesn’t prove ownership, so the control is a database query filtered by both note ID and the token’s user ID. The test is user B requesting user A’s note and getting a 404.

## Threats

### Identity and edge (TB1 to TB3)

| ID | STRIDE | Threat | Risk | Control | Test |
| --- | --- | --- | --- | --- | --- |
| T1 | Spoofing | Forged, expired or wrong-type token | High | App checks signature, issuer, expiry, client ID and token use | Send bad tokens, expect 401 |
| T2 | Spoofing | Caller bypasses CloudFront and hits the ALB | Medium | Internal ALB, ingress only from the CloudFront VPC origin | No public route to ALB |
| T3 | Tampering, disclosure | Traffic read or changed on the HTTP hop to the ALB or app | Low | Accepted risk, see below | Recorded in an ADR |
| T4 | Disclosure | A cached API response is served to another user | High | Caching disabled on /api/\* | Two users, no cache hits |
| T5 | Tampering | Signing keys in SSM are replaced with an attacker’s | High | Only the CI apply role can write; app role reads one parameter | IAM policy check |

### App, data and model (TB4 and TB5)

| ID | STRIDE | Threat | Risk | Control | Test |
| --- | --- | --- | --- | --- | --- |
| T6 | Disclosure | User requests another user’s note by ID | High | Query filtered by note ID and user ID | Cross-user request gets 404 |
| T7 | Tampering | Text inside a note overrides the model’s instructions | Medium | No tools for the model, only one authorized note in the prompt | Injection test notes |
| T8 | Elevation | Model output runs as script in the browser | High | Render as plain text, set a Content Security Policy | Script payload shows as text |
| T9 | Denial of service | Repeated or huge requests drain credits | High | No self sign-up, input size limit, token cap, per-user rate limit | Oversize and burst requests rejected |
| T10 | Elevation | A compromised instance abuses its role | Medium | IMDSv2, only the chosen inference profile and its models, endpoint policy | Other model call is denied |
| T11 | Disclosure | Data is processed outside eu-west-1 | Low | EU profile only, documented in an ADR | IAM lists EU destinations only |

### Logging (TB6)

| ID | STRIDE | Threat | Risk | Control | Test |
| --- | --- | --- | --- | --- | --- |
| T12 | Disclosure | Note text, prompts or tokens end up in logs | High | Log IDs and token counts only; Bedrock invocation logging off | Search logs for a marker string |
| T13 | Repudiation | No proof of who asked about which note | Medium | Log user ID, note ID, request ID, model and time | Trace one request |

## Accepted risks

- **HTTP inside the VPC.** There is no custom domain for a trusted certificate. Revisit if a domain is added.
- **No WAF.** It is left out for cost. App rate limits cover less than a WAF would.
- **Prompt injection is not fully preventable.** A note can still produce a misleading answer for its owner.
- **Signing key rotation.** Logins could fail until the next apply publishes new keys.

## Open questions

- Which model and inference profile will the app use?
- Can a note ever be shared? If yes, T6 and T7 need to be redone.
- How long are logs kept?
