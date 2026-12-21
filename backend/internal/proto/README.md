# Wayland Protocol Bindings (`internal/proto`)

This directory contains pure Go Wayland client wire-protocol bindings generated from upstream Wayland protocol XML specifications.

---

## Directory Structure

```
backend/internal/proto/
├── README.md               # Architecture and maintenance documentation
├── generate.go             # go:generate directives for all protocols
├── xml/                    # Source Wayland protocol XML specifications
│   └── wlr-screencopy-unstable-v1.xml
└── wlr_screencopy/         # Generated ZwlrScreencopyManagerV1 bindings
    └── screencopy.go
```

---

## Code Generation & Maintenance

### Regenerating All Protocols

To re-generate all Go bindings from their XML definitions:

```bash
# From backend/ directory:
make generate

# Or with standard Go tool:
go generate ./...
```

The generation pipeline uses `go-wayland-scanner` from `github.com/duxlabs-dev/dux-go` to parse the XML files and produce typed Go proxy structs (`client.BaseProxy`) compatible with `dux-go/wayland/client`.

---

## Adding a New Wayland Protocol

1. Download the protocol XML specification (from `wayland-protocols` or `wlr-protocols`) into `backend/internal/proto/xml/<protocol-name>.xml`.
2. Create the target package directory, e.g. `backend/internal/proto/<package_name>/`.
3. Add a `//go:generate` directive in `backend/internal/proto/generate.go`:
   ```go
   //go:generate go run github.com/duxlabs-dev/dux-go/cmd/go-wayland-scanner -i xml/<protocol-name>.xml -o <package_name>/<filename>.go -pkg <package_name>
   ```
4. Run `make generate` to produce the Go source file.
5. Commit the XML and generated `.go` files to git.

---

## Why are Generated Files Committed to Git?

- **Zero Build Dependencies:** Anyone building Matushell with `make build` or `go build` does not need `go-wayland-scanner` or external XML tools installed.
- **Reproducible CI:** Ensures identical compilation across machines and clean distribution packages.
- **Stability:** Wayland wire protocol opcodes and interfaces are strictly backwards-compatible and rarely change.
