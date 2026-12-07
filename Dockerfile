# syntax=docker/dockerfile:1

# The workflow passes the base image pinned by digest, and records that digest
# so that it rebuilds only when the base image changes (docs/adr/0001).
ARG BASE_IMAGE=mcr.microsoft.com/dotnet/aspnet:10.0

# Downloads the Server package of the target architecture from nuget.org.
# It runs on the build machine's own platform: no emulation for arm64.
FROM --platform=$BUILDPLATFORM alpine:3 AS fetch
ARG TARGETARCH
# Empty: the latest stable release. The Server updates itself afterwards.
ARG SERVER_VERSION=
RUN apk add --no-cache curl jq unzip
RUN set -eu; \
    case "$TARGETARCH" in \
      amd64) rid=linux-x64 ;; \
      arm64) rid=linux-arm64 ;; \
      *) echo "Unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    id="codealta.server.$rid"; \
    version="${SERVER_VERSION:-$(curl -fsSL "https://api.nuget.org/v3-flatcontainer/$id/index.json" \
      | jq -r '[.versions[] | select(contains("-") | not)] | last')}"; \
    curl -fsSL -o /tmp/server.nupkg "https://api.nuget.org/v3-flatcontainer/$id/$version/$id.$version.nupkg"; \
    unzip -q /tmp/server.nupkg 'tools/*' -d /tmp/package; \
    mkdir -p /out/altaserver /out/data; \
    cp -R /tmp/package/tools/*/"$rid"/. /out/altaserver/; \
    chmod 755 /out/altaserver/altaserver; \
    echo "$version" > /out/altaserver/version.txt

FROM ${BASE_IMAGE}
COPY --link --from=fetch /out/altaserver /opt/altaserver
COPY --link --from=fetch --chown=1654:1654 /out/data /data
COPY --link THIRD-PARTY-NOTICES.md /opt/altaserver/

# HOME=/data: a user: of the stack that has no home folder in the image still
# gets a writable one, kept with the rest of the Server's state.
# ASPNETCORE_HTTP_PORTS: the base image listens on 8080; the Server takes --urls.
ENV ASPNETCORE_HTTP_PORTS= \
    DOTNET_ROOT=/usr/share/dotnet \
    PATH=/opt/altaserver:$PATH \
    HOME=/data

# The non-root user of the .NET images (UID 1654); a stack may run it as another.
USER app
EXPOSE 2586
VOLUME ["/data"]
ENTRYPOINT ["altaserver", "run", "--data-root", "/data"]

LABEL org.opencontainers.image.title="altaserver" \
      org.opencontainers.image.description="CodeAlta Server in a container, for a home NAS" \
      org.opencontainers.image.licenses="BSD-2-Clause" \
      org.opencontainers.image.source="https://github.com/martinskuta/altaserver-docker"
