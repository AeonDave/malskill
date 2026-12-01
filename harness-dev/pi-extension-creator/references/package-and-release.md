# Pi Package And Release Guide

## Table of Contents

- [Install Modes](#install-modes)
- [Package Layout](#package-layout)
- [Manifest](#manifest)
- [Dependencies](#dependencies)
- [Settings And Filtering](#settings-and-filtering)
- [Validation](#validation)
- [Release Checklist](#release-checklist)

## Install Modes

Use local quick test:

```bash
pi -e ./src/index.ts
pi -e ./package-dir
```

Use auto-discovery during development:

```text
~/.pi/agent/extensions/*.ts
~/.pi/agent/extensions/*/index.ts
.pi/extensions/*.ts
.pi/extensions/*/index.ts
```

Use installable packages:

```bash
pi install ./package-dir
pi install git:github.com/user/repo@v1.0.0
pi install npm:@scope/package@1.0.0
```

Project installs use `pi install -l` and write `.pi/settings.json`. Project-local resources load after the project is trusted.

Use `pi update <source>` for one configured package, `pi update --extensions` for all packages, or `pi update` for Pi itself. A source pinned to an exact npm version, Git tag or commit stays on that ref.

## Package Layout

Simple package:

```text
my-pi-extension/
├── package.json
├── tsconfig.json
├── src/
│   ├── index.ts
│   ├── config.ts
│   └── policy.ts
└── test/
    └── policy.test.ts
```

Conventional multi-resource package:

```text
my-pi-package/
├── package.json
├── extensions/
│   └── index.ts
├── skills/
│   └── my-skill/SKILL.md
├── prompts/
│   └── review.md
└── themes/
    └── theme.json
```

Pi auto-discovers the conventional directories when the package declares no resource fields. A `pi` object containing only preview or changelog metadata also uses this layout.

## Manifest

Explicit manifest:

```json
{
  "name": "my-pi-extension",
  "version": "0.1.0",
  "type": "module",
  "main": "src/index.ts",
  "files": ["src", "skills", "prompts", "themes", "README.md", "LICENSE"],
  "keywords": ["pi-package", "pi"],
  "pi": {
    "extensions": ["./src/index.ts"],
    "skills": ["./skills"],
    "prompts": ["./prompts"],
    "themes": ["./themes"]
  }
}
```

Paths are relative to package root. Arrays may use globs and exclusions. List dot-prefixed or symlinked resource roots explicitly if a glob would skip them.

For public packages, fill in `description`, `author`, `license`, `repository` (type and clone URL), `homepage` and `bugs.url` with the project's real values. Keep these at the top level. Use `keywords` for search terms and `pi.extensions` for the entry points.

The [Pi package guide](https://docs.pi.dev/latest/packages#create-a-package) documents gallery discovery for **published npm packages** carrying the `pi-package` keyword. A Git-only package is installable by repository URL. Check npm name ownership before giving an npm install command. Optional `pi.image` and `pi.video` point to public preview media.

For packages that load at least one extension, ship a root `CHANGELOG.md` or set `pi.changelogPath` to an included file to show updates on the next fresh launch. Use version headings such as `## [1.2.0]` and increment the manifest version even for Git distribution. Pi records the first observed version silently; packages containing only skills, prompts or themes do not show changelogs.

## Dependencies

Pi-provided packages belong in `peerDependencies`:

```json
{
  "peerDependencies": {
    "@earendil-works/pi-ai": "*",
    "@earendil-works/pi-agent-core": "*",
    "@earendil-works/pi-coding-agent": "*",
    "@earendil-works/pi-tui": "*",
    "typebox": "*"
  }
}
```

Runtime packages your extension imports belong in `dependencies`. Do not bundle or physically duplicate host-provided packages there: compiled ESM can bypass Pi's module mapping and create duplicate classes or registries. Managed npm/git installs suppress peer installation; local packages remain the author's responsibility.

Development-only test/typecheck packages belong in `devDependencies`.

Pin the Pi development packages you use to the same exact release as the host under test. Resolve the matching `typebox` version from that host's manifest. Verify the supported peer range separately from the development pin.

To ship a third-party package that itself contributes Pi resources, add it to `dependencies` and `bundledDependencies`, then reference its resources through `node_modules/<pkg>/...` paths in the `pi` manifest:

```json
{
  "dependencies": { "helper-package": "^1.0.0" },
  "bundledDependencies": ["helper-package"],
  "pi": {
    "extensions": ["extensions", "node_modules/helper-package/extensions"],
    "skills": ["skills", "node_modules/helper-package/skills"]
  }
}
```

Pi installs dependencies for managed git/npm sources; local packages are loaded in place without installing or modifying them. Use `npm install --ignore-scripts` for development hydration unless a required lifecycle script has been reviewed and enabled.

If the extension shells out to an external binary:

- Resolve it from config, PATH, or bundled dependency.
- Add a diagnostic command that reports the resolved path.
- Time out probes.
- Redact secrets.
- Fail with actionable installation guidance.

## Settings And Filtering

Settings can include packages and direct extensions:

```json
{
  "packages": [
    "npm:my-pi-package",
    {
      "source": "git:github.com/user/repo@v1.0.0",
      "extensions": ["src/index.ts", "!src/legacy.ts"],
      "skills": []
    }
  ],
  "extensions": [
    "/path/to/local/extension.ts",
    "/path/to/local/extension-dir"
  ]
}
```

Filtering rules:

- Omitted resource key: load all allowed resources of that type.
- Empty array: load none of that type.
- `!pattern`: exclude glob match.
- `+path`: force include exact path.
- `-path`: force exclude exact path.

Filters narrow the package manifest; `+path` does not expose a resource the package did not declare. Local relative paths are resolved from the settings file directory.

## Validation

Minimum checks:

```bash
npm install --ignore-scripts
npm run typecheck
npm test
pi -e .
```

For a single `.ts` file:

```bash
pi -e ./extension.ts
```

For auto-discovery:

1. Place the file under `~/.pi/agent/extensions/` or `.pi/extensions/`.
2. Start Pi or run `/reload`.
3. Confirm the tool/command/event behavior, not only TypeScript success.

For packages:

1. Inspect `npm pack --dry-run --json` for each declared entry point, runtime asset and unintended file. For Git distribution also check that the tag contains each required path.
2. With Pi 1.7+, use an empty profile: `pi --agent-dir <scratch-dir> install <source>`, then `pi --agent-dir <scratch-dir> list`. Use the intended source type: a local directory can resolve dev dependencies left in its checkout.
3. Start Pi with that profile and exercise the extension's command, tool or hook. For project-scoped packages repeat with `-l` in a temporary project.

## Release Checklist

- Identity, attribution and discovery fields match the chosen distribution channel (see [Manifest](#manifest)).
- Imports use `@earendil-works/*` packages.
- Runtime imports are in `dependencies` or Pi peer dependencies.
- Pure logic has tests.
- `tsc --noEmit` passes.
- `pi -e .` or `pi install .` was verified.
- README install command matches source type.
- Configuration examples avoid secrets.
- Non-interactive mode behavior is documented.
