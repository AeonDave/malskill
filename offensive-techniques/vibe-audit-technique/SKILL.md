---
name: vibe-audit-technique
description: "White-box auditing methodology for AI-generated ('vibe-coded') applications from Lovable, Bolt.new, v0, Cursor, Replit Agent, and Claude Code. Focuses on modern stack misconfigurations (Supabase, Firebase, Next.js, Vercel, Expo)."
---

# vibe-audit-technique

Use the deployed stack and its intended access model to select references. Generator metadata can explain how a project was scaffolded; it does not establish a defect or its cause. Distinguish source defaults from the configuration used to build and deploy each environment.

## Pair with sibling techniques

- For LLM-assisted taint tracing from source to sink across large repos, drive the pass with `offensive-techniques/source-review-technique/SKILL.md`. This skill supplies the vibe-code sink catalogue; that skill supplies the AI-assisted data-flow discipline.
- Do not re-derive general SAST here.

## The Audit Workflow

### 1. Database access controls

For Supabase or Firebase, load [database security](references/database-security.md) to review grants, row policies and storage rules against the intended access model. Distinguish public data, owner-only data and tenant-shared records. For an ORM or application-managed SQL, also load [data access](references/data-access.md).

### 2. Client configuration

Use [secrets and environment variables](references/secrets-and-env.md) to distinguish public identifiers from server credentials. For model-provider integrations, also load [AI integration](references/ai-integration.md). Record the build and environment in the report; redact values.

### 3. Server Action / API Auth Bypass
In Next.js, Server Actions are hidden API endpoints. They must be authenticated individually.
- **Check**: Does the endpoint or Server Action assume the user is trusted simply because middleware exists? Middleware is often bypassed or overly permissive.
- **Action**: Load `references/authentication.md`.

### 4. Billing and Rate Limits
- **Check**: Are AI query routes (e.g., text generation, image generation) protected by rate limits?
- **Check**: Are payment webhooks properly verifying signatures?
- **Action**: Load `references/rate-limiting.md` and `references/payments.md`.

### 5. Mobile Bundle & Deployment Surface
- **Check**: Any `EXPO_PUBLIC_*` referencing a secret key; use of `AsyncStorage` for tokens; deep links used for auth.
- **Check**: Preview deployments sharing production credentials; source maps or `.git/` exposed in prod; permissive CORS.
- **Action**: Load `references/mobile.md` for the bundle surface, `references/deployment.md` for the hosting surface.

## Quality Gates

State the expected control, the observed behavior and the affected data or operation. A public key, a variable name, a missing header or a generated template alone does not establish impact. Separate confirmed exposure from unresolved deployment assumptions. Include the correction and a regression case for both intended access and denial.
