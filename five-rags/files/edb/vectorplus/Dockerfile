# syntax=docker/dockerfile:1
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# EDB Vector Plus (extension edb_vectorplus) for PostgreSQL 18 on EL 9, as an image that holds only the extension's
# files, to be mounted like EDB's own extension images. EDB publishes the package, not such an image.
#
# Private: the package is licensed software from EDB's repository. Build it for yourself and do not push it. That is
# why this file is not in images/, whose images the CI publishes.
#   docker build --secret id=edb_token,env=EDB_SUBSCRIPTION_TOKEN -t local/five-rags-vectorplus:0.1.0 files/edb/vectorplus
FROM almalinux:9.7@sha256:2d57aea965da8fbda97736ec5125c1b683ce271438038ea1906b2391e89b77d2 AS package
RUN dnf install -y -q dnf-plugins-core cpio
# The token is part of the repository's address. The repository file, the cache and the logs, which would keep that
# address, are on tmpfs and so in no layer; what dnf prints is shown only on an error, without the token.
RUN --mount=type=secret,id=edb_token,required=true \
    --mount=type=tmpfs,target=/etc/yum.repos.d \
    --mount=type=tmpfs,target=/var/cache/dnf \
    --mount=type=tmpfs,target=/var/log \
    --mount=type=tmpfs,target=/tmp \
    --network=default bash -euc '\
      token=$(</run/secrets/edb_token); \
      base="https://downloads.enterprisedb.com/$token/enterprise"; \
      printf "[edb]\nname=EDB\nbaseurl=%s/rpm/el/9/\$basearch\ngpgcheck=1\nrepo_gpgcheck=1\ngpgkey=%s/gpg.E71EB0829F1EF813.key\n" "$base" "$base" > /etc/yum.repos.d/edb.repo; \
      said=$(dnf download -y --disablerepo="*" --enablerepo=edb --destdir=/tmp/rpm edb-pg18-vectorplus-0.1.0-1.el9 2>&1) || { echo "${said//$token/***}"; exit 1; }; \
      mkdir /unpacked && cd /unpacked; \
      rpm2cpio /tmp/rpm/edb-pg18-vectorplus-*.rpm | cpio -idm --quiet; \
      rpm -qp --qf "%{name} %{version}-%{release}.%{arch}\n" /tmp/rpm/*.rpm > /unpacked/VERSION'
RUN mkdir -p /out/lib /out/share && cp -a /unpacked/usr/pgsql-18/lib/. /out/lib/ && rm -rf /out/lib/bitcode \
    && cp -a /unpacked/usr/pgsql-18/share/extension /out/share/ && cp /unpacked/VERSION /out/ \
    && if [ -d /unpacked/usr/share/licenses ]; then cp -a /unpacked/usr/share/licenses /out/; fi

FROM scratch
COPY --from=package /out/ /
