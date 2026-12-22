# Development

```bash
make build        # bin/katame
make test         # race-enabled tests
make lint         # golangci-lint
make fmt
make vet
make vulncheck
make fuzz
make podman-build
make release-snapshot
```

Requires Go **1.26.12+** (see `go.mod`). CI uses `setup-go` with `go-version-file: go.mod` and `GOTOOLCHAIN=local`. With that env var, setup-go installs the version from the `go` directive (not `toolchain`), so the patch version on the `go` line is what clears stdlib findings in govulncheck.

## Project structure

```text
cmd/katame/          # CLI entrypoint
cmd/katame-c/        # C-shared library (cshared tag)
cmd/katame-wasm/     # WASM build
pkg/katame/          # Public Go SDK
internal/cli/           # Cobra commands
internal/crypto/        # AEAD, KDF, hybrid, PQ, SSS
internal/bundle/        # ZIP I/O, manifest
internal/katameop/       # Shared protect/decrypt/rewrap ops
internal/kms/           # AWS / GCP / Azure / mock
internal/keysource/     # URI key loaders
internal/policy/        # YAML/JSON/Rego
internal/audit/         # Audit chain, Merkle seal, provenance
internal/serve/         # HTTP API
internal/repo/          # Tamper-evident repo
internal/transparency/  # Rekor / Fulcio
internal/plugin/        # Plugin discovery
internal/cloud/         # S3 / GCS / Azure / HTTP fetch
internal/config/        # Viper config
bindings/               # Python, TypeScript
examples/               # Plugin examples
docs/                   # This documentation
```

## Tests

~70+ `*_test.go` files including fuzz targets under `internal/crypto` and `internal/bundle`.

### CI pipeline (`.github/workflows/`)

| Workflow | What it does |
|----------|----------------|
| `ci.yml` | `go mod tidy`/`verify`, golangci-lint, race tests (Unix) + Windows tests, coverage artifact, govulncheck, short fuzz (crashers uploaded on failure), cross-build matrix (linux/darwin/windows × amd64/arm64) with linux/amd64 smoke, Podman image build+smoke, and a single **CI success** gate job for branch protection |
| `codeql.yml` | CodeQL `security-extended` on push/PR + weekly schedule |
| `release.yml` | Preflight (race tests + govulncheck) → GoReleaser (SBOM + cosign) → cosign spot-check → Chocolatey |
| Dependabot | Weekly Go modules + Actions |
| `container-base.yml` | Monthly distroless digest bump in `Containerfile` |

Local parity: `make test`, `make lint`, `make vulncheck`, `make fuzz`.
