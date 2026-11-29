# syntax=docker/dockerfile:1

# swift-service-kit is a private repository, so forward your SSH agent when building:
#
#   docker buildx build --ssh default --platform linux/arm64 \
#     --build-arg VERSION=v0.1.0 --build-arg REVISION="$(git rev-parse HEAD)" \
#     -t ghcr.io/labsonline/crontab:v0.1.0 .
#
# Pass several platforms (e.g. linux/amd64,linux/arm64) with --push for a multi-arch image.
# Each platform is built natively for that platform (under emulation if it is not the host's).
# Only amd64 and arm64 are built: the Swift images publish no riscv64 variant.

# Why this builds against glibc and not Swift's static Linux SDK (musl): Yams 5.4.0, which
# swiftkube/client pins below 6, fails to compile for the static SDK ("ambiguous use of
# 'DBL_DECIMAL_DIG'": the symbol is found in both the _float and _Builtin_float clang modules).
# Yams 6.x fixes it, but no swiftkube/client release allows 6.x. Linking the Swift runtime
# statically on glibc avoids the problem. Revisit when the client allows Yams 6.
FROM swift:6.4.3@sha256:e0f67c4120502628d4ced5058df25d334332e21501ae1a0797fd0c0a96486e79 AS builder

ARG VERSION=dev

# Read by the VersionGenerator plugin. There is no git history in the build context, so
# without this the binary would report `dev`.
ENV VERSION=${VERSION}

WORKDIR /src

# Resolve dependencies before copying sources so this layer is reused until the manifest
# or lockfile changes. The SSH mount is only present for this step.
COPY Package.swift Package.resolved ./
RUN --mount=type=ssh <<EOF
set -eu
mkdir -p ~/.ssh
ssh-keyscan -t rsa,ed25519 github.com >> ~/.ssh/known_hosts 2>/dev/null
git config --global url."ssh://git@github.com/".insteadOf "https://github.com/"
swift package resolve
EOF

COPY Sources/ ./Sources/
COPY Tests/ ./Tests/

# Run the tests first so a failing test fails the image build, then build the release binary
# with the Swift runtime linked in so it does not need the full toolchain image to run.
RUN <<EOF
set -eu
swift test
swift build --configuration release --static-swift-stdlib --product crontab
cp "$(swift build --configuration release --static-swift-stdlib --show-bin-path)/crontab" /crontab
EOF

# The slim image carries the glibc and system libraries the binary still links against.
FROM swift:6.4.3-slim@sha256:83704c95e2fd70913dd81da47110b9982e4912b9c00f2f713cbce49fd5a3f692

# ARGs do not carry across stages.
ARG VERSION=dev
ARG REVISION=unknown

# `title` is set because the base image's own title ("ubuntu") would otherwise be inherited.
LABEL org.opencontainers.image.title="crontab" \
      org.opencontainers.image.description="Kubernetes controller that reconciles CronTab resources into CronJobs" \
      org.opencontainers.image.licenses="GPL-3.0" \
      org.opencontainers.image.source="https://github.com/labsonline/crontab" \
      org.opencontainers.image.revision="${REVISION}" \
      org.opencontainers.image.version="${VERSION}"

# Run as an unprivileged user; 65532 matches the chart's securityContext. The group is created
# explicitly because `useradd` alone leaves the GID without a name.
RUN groupadd --gid 65532 nonroot \
 && useradd --uid 65532 --gid 65532 --no-create-home --shell /usr/sbin/nologin nonroot

COPY --from=builder /crontab /crontab

USER 65532:65532

ENTRYPOINT ["/crontab"]
