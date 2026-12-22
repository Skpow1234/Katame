APP_NAME   := katame
MODULE     := github.com/Skpow1234/Katame
BUILD_DIR  := bin
VERSION    ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
LDFLAGS    := -ldflags "-s -w -X $(MODULE)/internal/cli.Version=$(VERSION)"

.PHONY: build build-pkcs11 build-piv man test lint fmt vet vulncheck fuzz clean podman-build podman-run release release-snapshot sbom help

## build: Compile the binary into bin/
build:
	go build $(LDFLAGS) -o $(BUILD_DIR)/$(APP_NAME) ./cmd/katame

## build-pkcs11: Binary with native SoftHSM PKCS#11 (M251; requires CGO + SoftHSM)
build-pkcs11:
	CGO_ENABLED=1 go build -tags katame_pkcs11 $(LDFLAGS) -o $(BUILD_DIR)/$(APP_NAME) ./cmd/katame

## build-piv: Binary with native YubiKey PIV (M252; requires CGO + PC/SC)
build-piv:
	CGO_ENABLED=1 go build -tags katame_piv $(LDFLAGS) -o $(BUILD_DIR)/$(APP_NAME) ./cmd/katame

## man: Generate man pages from cobra (M107)
man:
	go run ./cmd/gendocs man

## test: Run all tests with race detector
test:
	go test -race -count=1 ./...

## lint: Run golangci-lint (must be installed)
lint:
	golangci-lint run ./...

## vet: Run go vet
vet:
	go vet ./...

## vulncheck: Run govulncheck for known vulnerabilities
vulncheck:
	go run golang.org/x/vuln/cmd/govulncheck@latest ./...

## fuzz: Run all fuzz targets for 30s each (single package paths; go test -fuzz rejects /...)
fuzz:
	go test -fuzz=FuzzUnmarshalManifest -fuzztime=30s ./internal/bundle
	go test -fuzz=FuzzCanonicalManifest -fuzztime=30s ./internal/bundle
	go test -fuzz=FuzzDecryptAESGCM -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzEncryptDecryptRoundTrip -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzDecryptChaCha20Poly1305 -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzDecryptXChaCha20Poly1305 -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzDecryptAES256GCMSIV -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzStreamEncryptDecryptRoundTrip -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzDecryptStreamCorrupted -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzHybridX25519Decapsulate -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzCombineSharesCorrupted -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzDeriveKeyWeakParams -fuzztime=30s ./internal/crypto
	go test -fuzz=FuzzMLDSA65Verify -fuzztime=30s ./internal/crypto

## fmt: Format code with gofumpt (falls back to gofmt)
fmt:
	@which gofumpt > /dev/null 2>&1 && gofumpt -w . || gofmt -w .

## clean: Remove build artifacts
clean:
	rm -rf $(BUILD_DIR)

## podman-build: Cross-compile a static Linux binary and pack it with Podman
podman-build:
	CGO_ENABLED=0 GOOS=linux go build $(LDFLAGS) -o $(BUILD_DIR)/$(APP_NAME).linux ./cmd/katame
	podman build --pull=missing -t $(APP_NAME):$(VERSION) -t $(APP_NAME):latest -f Containerfile .

## podman-run: Run the image with tight resource limits
podman-run:
	podman run --rm --network=none --memory=32m --memory-swap=32m --cpus=0.25 --pids-limit=32 --read-only --security-opt=no-new-privileges --cap-drop=all -v "$(CURDIR):/work:Z" $(APP_NAME):latest $(ARGS)

## release: Run goreleaser (requires tag, GITHUB_TOKEN for publish)
release:
	goreleaser release

## release-snapshot: Build and archive like a release, no publish
release-snapshot:
	goreleaser release --snapshot --clean

## sbom: Generate SBOM for current dir (requires syft)
sbom:
	@command -v syft >/dev/null 2>&1 || (echo "syft not found: install from https://github.com/anchore/syft"; exit 1)
	syft . -o cyclonedx-json=sbom.cyclonedx.json
	@echo "Wrote sbom.cyclonedx.json"

## help: Show this help
help:
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/## //' | column -t -s ':'
