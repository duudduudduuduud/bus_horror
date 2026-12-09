# Bus Horror

Project skeleton for a Roblox horror, survival, puzzle, racing, and transit-driver simulator based on `D:\roblox projects\ideas\game5.md`.

> **Current state:** Project skeleton, documentation, and tooling setup only. **No gameplay has been implemented and nothing has been published.**

## Documentation

- [PROJECT_BRIEF.md](PROJECT_BRIEF.md) — Source brief summary and open design questions from `game5.md`.
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — Planned client/server/shared layout and architectural boundaries.
- [docs/EXPERIENCE_STATUS.md](docs/EXPERIENCE_STATUS.md) — Verification of the active Roblox Studio place and repository status.
- [docs/SETUP_CHECKLIST.md](docs/SETUP_CHECKLIST.md) — Missing experience, tooling, and design setup required before gameplay implementation.

## Repository Layout

```text
bus_horror/
├── src/
│   ├── client/          # Client bootstrap stub + Controllers/, UI/, Interaction/
│   ├── server/          # Server bootstrap stub + Services/, Systems/
│   └── shared/          # Config/, Types/, Network/, Util/
├── tests/               # Lune-compatible unit test suites (*.spec.luau)
├── scripts/             # Tooling scripts (test_runner.luau)
├── docs/                # Architecture, experience verification, setup checklist
├── default.project.json # Rojo mapping (Shared -> src/shared, Packages -> roblox_packages)
├── pesde.toml           # Dependencies (vide)
└── rokit.toml           # Toolchain versions (rojo, lune, selene, stylua, luau-lsp, wally)
```

## Local Commands (Without `make`)

`make` is not currently installed on PATH on this machine; run the underlying toolchain commands directly from the project root:

```powershell
# Run Lune test suite
lune run scripts/test_runner

# Lint and format checks
selene src
selene --config tests/selene.toml tests
stylua --check src tests scripts

# Generate Rojo sourcemap / build local place file / live sync
rojo sourcemap default.project.json -o sourcemap.json
rojo build default.project.json -o bus_horror.rbxlx
rojo serve default.project.json
```

Do not publish to Roblox unless explicitly requested by the project owner.
