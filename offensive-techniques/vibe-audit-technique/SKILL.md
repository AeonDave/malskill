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

- **Check**: Which tables and views are exposed through the Data API, and does each have RLS enabled? (Supabase's Table Editor enables it by default; SQL migrations do not.)
- **Check**: Grants — which roles can select, insert, update or delete on exposed tables and columns?
- **Check**: Convenience policies such as `USING (true)` or `USING (auth.uid() IS NOT NULL)` on SELECT/UPDATE/DELETE: every authenticated user reaches every row unless the data is meant to be public.
- **Check**: Cross-tenant IDOR — policies scope to the row owner or organization membership, or only to "any authenticated user"?
- **Check**: `SECURITY DEFINER` functions in exposed schemas that `PUBLIC` can execute; storage buckets without scoped policies.

### 2. Client configuration

Use [secrets and environment variables](references/secrets-and-env.md) to distinguish public identifiers from server credentials. For model-provider integrations, also load [AI integration](references/ai-integration.md). Record the build and environment in the report; redact values.

- **Check**: Grep for `NEXT_PUBLIC_`, `VITE_` and `EXPO_PUBLIC_`, then inspect the built bundle for provider secrets (`sk_`, `service_role`, `sb_secret_`, API tokens).
- **Check**: `.env*` or key-bearing files tracked by git; key-shaped strings in source; connection strings with embedded credentials; `Authorization: Bearer` literals.

### 3. Server Action / API Auth Bypass
In Next.js, Server Actions are hidden API endpoints. They must be authenticated individually.
- **Check**: Does the endpoint or Server Action assume the user is trusted simply because middleware exists? Middleware can be bypassed (for Next.js, the `x-middleware-subrequest` path fixed in [CVE-2025-29927](https://nvd.nist.gov/vuln/detail/CVE-2025-29927)) or its matcher may not cover the route.
- **Check**: Each handler re-derives the caller's identity and tenant; role checks are not inferred from hidden UI or request shape.
- **Action**: Load `references/authentication.md`.

### 4. Billing and Rate Limits
- **Check**: Are AI query routes (e.g., text generation, image generation) protected by per-user rate limits and spend quotas reserved before dispatch?
- **Check**: Are payment webhooks properly verifying signatures?
- **Action**: Load `references/rate-limiting.md` and `references/payments.md`.

### 5. Mobile Bundle & Deployment Surface
- **Check**: Any `EXPO_PUBLIC_*` referencing a secret key; use of `AsyncStorage` for tokens; deep links used for auth.
- **Check**: Preview deployments sharing production credentials; source maps or `.git/` exposed in prod; permissive CORS.
- **Action**: Load `references/mobile.md` for the bundle surface, `references/deployment.md` for the hosting surface.

## Quality Gates

Prioritize the gaps that generated code produces at scale: directly exposed database tables, unauthorized Server Actions or API routes, and leaked secrets. A leaked `NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY` or Supabase publishable key is not a finding; a leaked `STRIPE_SECRET_KEY` or Supabase secret key is critical until rotated. Do not report generic "missing headers" as vibe-code findings unless they cause one of the above.

State the expected control, the observed behavior and the affected data or operation. A public key, a variable name or a generated template alone does not establish impact. Separate confirmed exposure from unresolved deployment assumptions. Include the correction and a regression case for both intended access and denial.
