# Podman/OCI image (`make podman-build`). The Go binary is built on the host
# so this file only copies it into distroless — no in-container toolchain.
#
#   make podman-build
#   podman run --rm -v "$PWD:/work:Z" katame:latest --version

FROM gcr.io/distroless/static-debian12:nonroot@sha256:afa5c872c891853ca7fcf1f12c3edb23f7eeef36189728842dd51042ff57f7ab

COPY --chmod=0755 bin/katame.linux /usr/local/bin/katame

USER nonroot:nonroot
WORKDIR /work

ENTRYPOINT ["katame"]
