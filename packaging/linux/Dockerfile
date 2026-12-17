# The Linux build environment of the app: Ubuntu 22.04, so the app runs on
# every distribution with glibc 2.35 or newer (Ubuntu 22.04+, Debian 12+,
# Fedora 36+, Mint 21+), Flutter as in ci.yml, the GTK and AppIndicator
# headers the runner needs, and the package tools (dpkg-deb, rpmbuild).
# packaging/linux/build.ps1 builds it and runs build.sh in it.
# Pinned by digest, so a rebuild starts from the same system (sec-dep-build);
# to update: docker pull ubuntu:22.04, then its RepoDigests.
FROM ubuntu:22.04@sha256:5ec03bb3441e8b0bf3b4f9cd4629a1ae763010dc3035bb8da3ae6cf026486401

ARG FLUTTER_VERSION=3.50.1
# From https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json
ARG FLUTTER_SHA256=4ad17fc8462fbcef2ba19ff4a78c0a16b7147fde1add8578e267ea62cdb92678

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils file \
      clang cmake ninja-build pkg-config \
      libgtk-3-dev libayatana-appindicator3-dev liblzma-dev libstdc++-12-dev \
      dpkg-dev rpm \
 && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /tmp/flutter.tar.xz \
      "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
 && echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c - \
 && tar -xJf /tmp/flutter.tar.xz -C /opt \
 && rm /tmp/flutter.tar.xz \
 && git config --global --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN flutter config --no-analytics --enable-linux-desktop \
 && flutter precache --linux --no-android --no-ios --no-web \
 && flutter --version
