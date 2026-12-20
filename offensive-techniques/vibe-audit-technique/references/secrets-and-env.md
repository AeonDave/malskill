# Secrets & Environment Variables

## Hardcoded Credentials

Keep server credentials and private keys out of source and bundles. A public certificate or a key-shaped test fixture is not itself a secret. For a committed credential, rotate or revoke it at the issuer and review its use; deleting the current file does not invalidate historical copies.

## Client-Side Environment Variable Prefixes

A prefix signals potential build-time exposure, not proof of inclusion. [Next.js](https://nextjs.org/docs/app/guides/environment-variables) does not inline dynamic lookups; [Expo](https://docs.expo.dev/guides/environment-variables/) requires static dot notation. Check the shipped build for the relevant environment. Changing a server variable does not rewrite an existing bundle.

| Framework | Client Prefix | Default behavior for referenced values |
|-----------|--------------|--------|
| Next.js | `NEXT_PUBLIC_` | Inlined into browser JS at build time |
| Vite | `VITE_` | Inlined into browser JS at build time |
| Expo CLI | `EXPO_PUBLIC_` | Baked into the app bundle |
| Create React App | `REACT_APP_` | Inlined into browser JS at build time |

**What belongs client-side:**
- [Stripe publishable keys](https://docs.stripe.com/keys) (`pk_live_*`, `pk_test_*`)
- [Supabase publishable keys](https://supabase.com/docs/guides/getting-started/api-keys) (`sb_publishable_…`, legacy `anon`); access still depends on grants and policies
- Firebase client config (apiKey, authDomain, projectId)
- Public analytics IDs

**What must NEVER be client-side:**
- Supabase secret keys (`sb_secret_…`, legacy `service_role`)
- Stripe secret or restricted keys, including test credentials
- Database connection strings containing credentials
- Any third-party API secret key
- JWT signing secrets
- OAuth client secrets

## .gitignore

Ensure `.env`, `.env.local`, `.env.*.local`, and any file containing secrets is in `.gitignore` **before the first commit**. Check that `.env.example` or `.env.sample` files contain only placeholder values, not real keys.

## Detection Tips

When auditing, search for:
- Files named `.env` that are tracked by git (`git ls-files | grep .env`)
- Strings matching common key patterns: `sk_live_`, `sk_test_`, `AKIA`, `ghp_`, `glpat-`, `xoxb-`, `Bearer `
- `process.env.NEXT_PUBLIC_` or `import.meta.env.VITE_` referencing anything with "secret", "private", "service", or "key" in the name
- Hardcoded URLs containing credentials (e.g., `postgresql://user:password@host`)
