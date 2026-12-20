# Mocking and fakes

## Prefer fakes for most tests

Run the same behavioral contract against the fake and real implementation for the cases the test relies on. Specify missing IDs, duplicate saves, canceled requests and whether a returned value is a snapshot.

This fake models overwrite-by-ID and cancellation already visible after locking. It assumes `User` has value-only fields and `ID` is a string. Copy mutable slices and maps on both ingress and egress if callers expect snapshots; the mutex alone protects only repository operations.

```go
type UserRepo interface {
    Get(ctx context.Context, id string) (User, error)
    Save(ctx context.Context, u User) error
}

type FakeUserRepo struct {
    mu    sync.Mutex
    users map[string]User
}

func NewFakeUserRepo() *FakeUserRepo {
    return &FakeUserRepo{users: map[string]User{}}
}

func (r *FakeUserRepo) Get(ctx context.Context, id string) (User, error) {
    r.mu.Lock(); defer r.mu.Unlock()
    if err := ctx.Err(); err != nil { return User{}, err }
    u, ok := r.users[id]
    if !ok { return User{}, ErrNotFound }
    return u, nil
}

func (r *FakeUserRepo) Save(ctx context.Context, u User) error {
    r.mu.Lock(); defer r.mu.Unlock()
    if err := ctx.Err(); err != nil { return err }
    r.users[u.ID] = u
    return nil
}
```

## When mocks are appropriate

Use a mock when you need to assert:
- a call happened
- arguments were specific
- ordering matters

Even then, keep the mock tiny; prefer hand-written stubs over complex frameworks.

Prefer defining dependency interfaces in the consumer package to avoid test doubles that mirror provider internals.

## Avoid hidden external dependencies

If an example requires a DB driver or cgo, call it out explicitly in the test docs (and keep unit tests independent from it).
