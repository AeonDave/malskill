# AI / LLM Integration Security

## Provider credentials and spending limits

Keep long-lived provider secrets on the backend. A client integration using a provider-issued short-lived token is a different contract: document its lifetime, allowed operations and who can mint it. For build-time inclusion, use [client configuration](secrets-and-env.md#client-side-environment-variable-prefixes).

Distinguish notifications from enforcement. [Google Cloud alerts-only budgets](https://docs.cloud.google.com/billing/docs/how-to/budgets) do not stop billing. For [OpenAI projects](https://help.openai.com/en/articles/9186755-managing-projects-in-the-api-platform), check whether hard-limit enforcement was enabled for that project and period. Reporting lag and in-flight work can still produce overshoot.

Provider controls to verify per project, answering the enforcement question for each:

- OpenAI: project usage limits — check whether a hard limit was enforced for the period; notifications alone do not stop requests.
- Anthropic: spend limits configured per workspace in the Console — check the current value and whether a breach warns or blocks.
- Google Cloud: budgets with alert thresholds; only services that support spend caps stop billing.

Enforce per-account quotas before dispatch. Reserve budget atomically for concurrent requests, reconcile against metered usage and account for retries. Track token usage per user and apply daily or monthly caps per user or tier, returning a clear error when a limit is exceeded. Do not rely on provider caps alone: usage reporting lags. Test two simultaneous requests that each fit the remaining quota but exceed it together; the denied request must not reach the provider.

## Prompt Injection

User input must be sanitized before inclusion in prompts. Never concatenate raw user input into system prompts:

```typescript
// BAD: user can override system instructions
const prompt = `You are a helpful assistant. User says: ${userInput}`;

// BETTER: separate system and user messages
const messages = [
  { role: 'system', content: 'You are a helpful assistant.' },
  { role: 'user', content: userInput },
];
```

Even with separate messages, be aware that sophisticated prompt injection can still occur. For high-stakes applications, consider:
- Input validation and filtering
- Output validation before acting on LLM responses
- Limiting the LLM's capabilities (no tool access for user-facing chat)

## LLM Output Is Untrusted

LLM responses should be treated as untrusted user input:

- **Sanitize before rendering as HTML** — LLM output can contain script tags or event handlers
- **Never execute LLM output as code** without sandboxing
- **Validate tool/function call parameters** — if using function calling, validate all returned parameters against an allowlist and schema before executing

## Tool / Function Calling

If your application gives an LLM access to tools (database queries, API calls, file operations):
- Restrict operations to a safe allowlist
- Validate all parameters from the LLM against a schema
- Use least-privilege access (read-only where possible)
- Log all tool invocations for audit
- Never let the LLM construct raw SQL or shell commands from user input
