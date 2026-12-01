# pi-extension-template

Minimal Pi extension package.

## Install

```bash
pi -e .
```

For a persistent local install:

```bash
pi install .
```

## Package metadata

Before sharing, set the package description, author and project links, and add
the project's license text with a matching `license` field in `package.json`.
A published npm package with the `pi-package`
keyword is eligible for the Pi gallery. Git installs can use the repository
URL directly.

## Develop

```bash
npm install --ignore-scripts
npm run typecheck
npm test
pi -e .
```
