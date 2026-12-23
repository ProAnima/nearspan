# Packs the server package: nothing is compiled here, so all it needs are
# dpkg-deb (in the base system) and rpmbuild.
# packaging/linux/build.ps1 builds it and runs build.sh in it.
# The same system as the app's image, pinned by digest (sec-dep-build,
# sec-dep-image).
FROM ubuntu:22.04@sha256:5ec03bb3441e8b0bf3b4f9cd4629a1ae763010dc3035bb8da3ae6cf026486401
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
RUN apt-get update \
 && apt-get install -y --no-install-recommends rpm xz-utils \
 && rm -rf /var/lib/apt/lists/*
