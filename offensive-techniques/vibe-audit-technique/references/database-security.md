# Database Access Control

## Supabase Row-Level Security (RLS)

### Separate object privileges from row policies

For [Data API access](https://supabase.com/docs/guides/api/securing-your-api), distinguish exposed schemas, schema access, table or column grants, and row policies. A table in `public` is not necessarily public data. Supabase's Table Editor enables RLS by default; SQL migrations should enable it explicitly where required. Do not blanket-enable it across unrelated tables: roles subject to RLS get default denial without applicable policies.

Inventory exposed relations and their RLS flag before changing anything:

```sql
SELECT c.relname, c.relkind, c.relrowsecurity AS rls_enabled, c.relforcerowsecurity AS forced
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p', 'v', 'm')
ORDER BY 1;
```

`rls_enabled = false` on a table with API grants means the API role reads and writes every row. Enabling RLS there without a policy denies that role everything, so ship the policies in the same migration.

Bundle grants and policies for the intended roles in the same migration. Test with the application role, not the table owner. For an owner-only table, include the owner's allowed operation and a second user's denied operation. For tenant sharing, use membership rather than individual ownership as the boundary.

### Existing rows vs proposed rows

[`USING` and `WITH CHECK`](https://www.postgresql.org/docs/current/sql-createpolicy.html) govern different states. `USING` selects existing rows; `WITH CHECK` validates proposed rows. An `UPDATE` or `ALL` policy with only `USING` reuses it for the new row. An `INSERT` policy takes `WITH CHECK`, not `USING`.

```sql
-- Owner-only tasks; assumes user_id is a UUID and the role has the required grants.
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
CREATE POLICY read_own ON public.tasks FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = user_id);
CREATE POLICY insert_own ON public.tasks FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.uid()) = user_id);
CREATE POLICY edit_own ON public.tasks FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);
```

For this policy set, updating another user's row should affect zero rows; transferring one's own row to a different owner should fail the new-row check. Verify the resulting state, not just a successful request status. Applicable [permissive policies combine with OR and restrictive policies with AND](https://www.postgresql.org/docs/current/ddl-rowsecurity.html). Adding a narrow permissive policy does not narrow an existing broad one. Two convenience policies expose every row to any authenticated user:

```sql
-- BAD: any logged-in user can read all rows
CREATE POLICY "Users can view data" ON public.documents
  FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can view data" ON public.documents
  FOR SELECT TO authenticated USING (auth.uid() IS NOT NULL);

-- GOOD: users can only read their own rows
CREATE POLICY "Users can view own data" ON public.documents
  FOR SELECT TO authenticated USING ((SELECT auth.uid()) = user_id);
```

`USING (true)` can be intentional for a public read-only catalog. Ownership policies constrain rows, not columns: keep roles, balances and subscription state server-managed and check column-level privileges.

### Sensitive Fields on User-Accessible Tables

An ownership policy constrains rows, not which columns can change. Keep roles, balances and subscription state server-managed. Check inherited and `PUBLIC` privileges as well as direct grants.

- **Option A:** Move sensitive fields to a private table accessible only to the backend.
- **Option B:** Use column-level privileges:
  ```sql
  REVOKE UPDATE ON profiles FROM authenticated;
  GRANT UPDATE (display_name, avatar_url) ON profiles TO authenticated;
  ```

### Forgotten Related Tables

Define access separately for junction tables, audit logs and metadata. A parent table's policies do not propagate along foreign keys.

### SECURITY DEFINER Functions

[`SECURITY DEFINER`](https://www.postgresql.org/docs/current/sql-createfunction.html) runs with the function owner's privileges, so a function owned by the table owner bypasses that owner's RLS. If it is created in an exposed schema, the Data API can call it. Always:

- keep it in a schema that is not exposed through the API;
- set `SET search_path = pg_catalog, pg_temp` (or an empty path with fully qualified names) so untrusted objects cannot shadow lookups;
- validate all inputs inside the function;
- revoke default `PUBLIC` execution and grant only the intended roles in the creation transaction.

Prefer `SECURITY INVOKER` (the default) unless elevation is required; superusers and roles with `BYPASSRLS` bypass RLS regardless.

### Storage Buckets

[Supabase Storage](https://supabase.com/docs/guides/storage/security/access-control) denies ordinary uploads without an applicable policy. Public bucket downloads are distinct from listing, writing or deleting objects. This example permits an authenticated upload under the user's own folder; it does not grant those other operations.

```sql
CREATE POLICY "Users upload to own folder"
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
  );
```


## Firebase Security Rules

### Default Rules Are Dangerous

Never ship these:
```
// BAD: world-readable and writable
allow read, write: if true;

// BAD: any logged-in user can access everything
allow read, write: if request.auth != null;
```

Always validate ownership:
```
allow read, write: if request.auth.uid == userId;
```

### Field-Level Protection

Without restricting which fields users can modify, they can set `isAdmin: true` or `credits: 99999`:

```
// GOOD: restrict modifiable fields on UPDATE
allow update: if request.auth.uid == userId
  && request.resource.data.diff(resource.data)
     .affectedKeys()
     .hasOnly(['displayName', 'avatarUrl']);
```

### Subcollection Trap

Subcollections are **NOT** secured by parent rules. Each subcollection needs its own explicit rules. AI assistants frequently miss this.

### Data Validation

Validate data types and sizes on writes:
```
allow create: if request.resource.data.displayName is string
  && request.resource.data.displayName.size() <= 50;
```

Enforce server timestamps:
```
allow create: if request.resource.data.createdAt == request.time;
```

### Role Checks

Use custom claims (`request.auth.token.role`) instead of querying a users document. Custom claims can't be tampered with by the user and don't require extra reads.

### Cloud Storage Rules

Must validate `contentType`, `size`, and path ownership. Without this, users can upload executables or store files in other users' paths.


## Convex

- Every public `query` and `mutation` must call `ctx.auth.getUserIdentity()` and handle the unauthenticated case.
- Mutations must verify ownership — checking auth is not enough. Verify the user owns the specific resource they're modifying.
- Functions only called internally must use `internalQuery` / `internalMutation` / `internalAction`, not `query` / `mutation`. Public functions are callable by anyone.
