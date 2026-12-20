# Helpers, fixtures, temp dirs, and golden files

## Helpers

```go
func requireNoError(t *testing.T, err error) {
    t.Helper()
    if err != nil {
        t.Fatalf("unexpected error: %v", err)
    }
}
```

## TempDir and Cleanup

A parent test can return before its parallel children resume. Use [`t.Cleanup`](https://pkg.go.dev/testing#T.Cleanup) for shared fixtures rather than a parent `defer`; cleanup runs after the test and its subtests, last registered first. Register teardown immediately after acquisition. Never call `t.Fatal` from a worker goroutine; send its error to the test goroutine.

```go
tmp := t.TempDir()
path := filepath.Join(tmp, "in.txt")
requireNoError(t, os.WriteFile(path, []byte("hi"), 0o644))
```

Give parallel cases separate directories or filenames. `t.Setenv` changes the whole process and cannot be used in a parallel test or with a parallel ancestor. Inject configuration instead.

## testdata

Put fixtures under `testdata/` (Go tooling ignores it for packages).

## Golden files

Golden tests are useful for renderers/formatters. Keep an update flag.

```go
var update = flag.Bool("update", false, "update golden files")
```

Cautions:
- normalize line endings where needed
- keep golden outputs small and meaningful
- prefer structured assertions for JSON where possible

When using `-update`, gate it intentionally in CI/review workflows so accidental golden rewrites are visible.
