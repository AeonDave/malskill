# Go coverage and CI

Run from the module root. The test package set and the instrumentation set are different: `./...` selects tests, while `-coverpkg` selects which matching packages contribute instrumented code. Without it, each test normally measures its own package.

```bash
go test -count=1 -coverpkg=./... -coverprofile=coverage.out ./... &&
    go tool cover -func=coverage.out
# Interactive inspection after a successful run
go tool cover -html=coverage.out
```

- A helper exercised only through another package can be absent from that package's default coverage. Compare profiles only with the same package patterns, build tags, platform and generated-file exclusions. Report statement coverage, not branch coverage.
- Use `-covermode=atomic` for concurrent execution counts. The default `set` records only whether a statement ran. Race-enabled coverage defaults to atomic; coverage itself does not detect races.
- Run `go test -race ./...` on a supported build. Preserve the test exit status before publishing a profile. A stale or partial profile is not evidence that the suite passed.
- Separate a missed assertion from a missed execution path: add a negative case that fails when the behavior changes, not just another call through the same statements.

[Go test flags](https://pkg.go.dev/cmd/go#hdr-Testing_flags) · [Coverage profiles](https://go.dev/blog/cover)
