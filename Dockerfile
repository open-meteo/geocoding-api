# ================================
# Build image
# ================================
FROM swift:6.4-jammy AS build
WORKDIR /build

# First just resolve dependencies.
# This creates a cached layer that can be reused
# as long as your Package.swift/Package.resolved
# files do not change.
COPY ./Package.* ./
RUN swift package resolve

# Copy entire repo into container
COPY . .

# Compile with optimizations
RUN swift build -c release --product geocoding-api
RUN mkdir /out && cp .build/release/geocoding-api /out/ && \
    find -H .build/release -maxdepth 1 -name '*.resources' -exec cp -a {} /out/ \;

# ================================
# Run image
# ================================
FROM swift:6.4-jammy-slim

# Create a vapor user and group with /app as its home directory
RUN useradd --user-group --create-home --system --skel /dev/null --home-dir /app vapor

# Switch to the new home directory
WORKDIR /app

# Copy build artifacts
COPY --from=build --chown=vapor:vapor /out/ /app/

# Ensure all further commands run as the vapor user
USER vapor:vapor

ENV VAPOR_ENV=production API_HOSTNAME=0.0.0.0 API_PORT=8080
ENTRYPOINT ["./geocoding-api"]
CMD ["serve"]
