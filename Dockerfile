FROM cloudron/base:6.0.3@sha256:ea744c8ea9444a4a04a5e73de8e9dff6e40c69f6c7d1992147e7674710d00979 AS builder

RUN apt-get update && \
    apt-get install -y libpq-dev pkg-config && \
    rm -rf /var/cache/apt /var/lib/apt/lists

# renovate: datasource=github-releases depName=mozilla-services/syncstorage-rs versioning=semver
ARG SYNCSTORAGE_VERSION=0.25.2

WORKDIR /build
RUN curl -sSLf "https://github.com/mozilla-services/syncstorage-rs/archive/refs/tags/${SYNCSTORAGE_VERSION}.tar.gz" | tar -xz --strip-components 1

# the toolchain follows upstream's rust-version so a release bump cannot outrun it
RUN rust_version=$(sed -n 's/^rust-version = "\([^"]*\)".*/\1/p' Cargo.toml) && \
    curl -sSLf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain "${rust_version}"

# version.json is compiled into the /__version__ endpoint
RUN printf '{"source": "https://github.com/mozilla-services/syncstorage-rs", "version": "%s", "commit": "", "build": ""}\n' "${SYNCSTORAGE_VERSION}" > version.json

# py_verifier is left out, the native verifier needs no Python runtime - https://github.com/mozilla-services/syncstorage-rs/tree/master/tokenserver-auth/src/oauth
RUN /root/.cargo/bin/cargo install --path ./syncserver --locked --root /build/out \
        --no-default-features --features=postgres --features=tokenserver-db/postgres

FROM cloudron/base:6.0.3@sha256:ea744c8ea9444a4a04a5e73de8e9dff6e40c69f6c7d1992147e7674710d00979

RUN mkdir -p /app/code /app/pkg
WORKDIR /app/code

COPY --from=builder /build/out/bin/syncserver /app/code/syncserver

COPY env.sh.template start.sh purge.sh /app/pkg/

CMD [ "/app/pkg/start.sh" ]
