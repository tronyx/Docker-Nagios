# 📜 Changelog

The notable changes to the Docker-Nagios image, newest first.

The project doesn't use version numbers of its own. Each entry is one merge into `master`, which is published as `latest`, and links to its pull request for the full details. Changes waiting on `develop` are listed under **Unreleased**.

## Unreleased

Nothing yet.

## 2026-12-24 · [#84](https://github.com/tronyx/Docker-Nagios/pull/84)

### Security

- The image is rebuilt with updated Ubuntu packages. This fixes 23 CVEs. The scan rates the PHP and Kerberos CVEs as medium. The glibc CVEs are too new for the scan to know them.
  - PHP: 14 CVEs (`php8.5-cli`, `php8.5-common`, `php8.5-gd`, `php8.5-readline` and `libapache2-mod-php8.5` 8.5.4-0ubuntu1.8 → 8.5.4-0ubuntu1.9).
  - Kerberos: 6 CVEs (`libkrb5-3`, `libk5crypto3`, `libkrb5support0` and `libgssapi-krb5-2` 1.22.1-2ubuntu4.3 → 1.22.1-2ubuntu4.4).
  - glibc: CVE-2026-146837, CVE-2026-146838 and CVE-2026-148716 (`libc6`, `libc-bin` and `libc-gconv-modules-extra` 2.43-2ubuntu2.8 → 2.43-2ubuntu2.9).
- Nagios Core is updated to [4.5.15](https://github.com/NagiosEnterprises/nagioscore/blob/nagios-4.5.15/Changelog). It fixes these security problems in the web interface:
  - The JSON CGIs were missing authorization checks.
  - The JSON CGIs could read outside a buffer, and the JSON escaping could overflow a buffer on invalid multibyte input.
  - The CSRF cookie used weak random numbers.

## 2026-12-01 · [#80](https://github.com/tronyx/Docker-Nagios/pull/80)

### Project

- The build retries its downloads when they fail. Before, one brief error from GitHub stopped the whole build, as it did for the first `master` build of #79.

## 2026-12-01 · [#79](https://github.com/tronyx/Docker-Nagios/pull/79)

### Security

- The image is rebuilt with updated Ubuntu packages. This fixes 65 CVEs, all of them medium. The scan counts each CVE once for each package that has it, so it showed 122 alerts:
  - `rsync`: 33 CVEs (3.4.1+ds1-7ubuntu0.3 → 3.5.2+ds1-2ubuntu0.26.04.1).
  - Kerberos: 19 CVEs (`libkrb5-3`, `libkrb5support0`, `libk5crypto3` and `libgssapi-krb5-2` 1.22.1-2ubuntu4.1 → 1.22.1-2ubuntu4.3).
  - Expat: 10 CVEs (`libexpat1` 2.7.4-1ubuntu0.2 → 2.7.4-1ubuntu0.3).
  - LibTIFF: 2 CVEs (`libtiff6` 4.7.0-3ubuntu5 → 4.7.0-3ubuntu5.1).
  - libXrender: 1 CVE (`libxrender1` 1:0.9.12-1build1 → 1:0.9.12-1ubuntu0.26.04.1).

### Project

- A new `rebuild` workflow rebuilds `master` and `develop` from scratch every Monday, the day before the weekly scan. The published images now get Ubuntu's security fixes within a week, without a `[no-cache]` commit. The `build` workflow can also be run by hand from the Actions tab, with or without the cache.
- Dependabot opens a weekly pull request against `develop` that updates the GitHub Actions the workflows use, including their SHA pins.

## 2026-11-23 · [#78](https://github.com/tronyx/Docker-Nagios/pull/78)

### Security

- The image is rebuilt with the PHP security update from Ubuntu. This fixes 17 CVEs that newer PHP releases also fix (`php8.5-cli`, `php8.5-common`, `php8.5-gd`, `php8.5-readline` and `libapache2-mod-php8.5` 8.5.4-0ubuntu1.5 → 8.5.4-0ubuntu1.6). Ubuntu keeps the version number 8.5.4 and adds the fixes to it, so `php -v` still shows 8.5.4.

## 2026-11-20 · [#76](https://github.com/tronyx/Docker-Nagios/pull/76)

### Project

- The vulnerability scans use Trivy 0.76.2. The image of Trivy 0.76.1 has known vulnerabilities in `musl` and in `libcurl` (24 CVEs, one of them high), and in two Go modules. Trivy 0.76.2 fixes them.
- The workflows refer to each action that is not from GitHub by the SHA of its commit, with its version in a comment. These actions are from Docker (`setup-buildx-action`, `login-action`, `build-push-action` and `metadata-action`) and `peter-evans/create-pull-request`. A version tag can move to other code, but a SHA cannot. The versions do not change.

## 2026-11-18 · [#75](https://github.com/tronyx/Docker-Nagios/pull/75)

### Security

- The image is rebuilt with updated Ubuntu packages. This fixes 83 CVEs. All of them are medium, except where the list says otherwise:
  - MySQL client library: 65 CVEs (`libmysqlclient24` 8.4.11-0ubuntu0.26.04.1 → 8.4.13-0ubuntu0.26.04.2).
  - Apache: 10 CVEs, including CVE-2026-119618 (high) and CVE-2026-109163 (low) (`apache2`, `apache2-bin`, `apache2-data` and `apache2-utils` 2.4.66-2ubuntu2.6 → 2.4.66-2ubuntu2.8).
  - glibc: 6 CVEs (`libc6`, `libc-bin` and `libc-gconv-modules-extra` 2.43-2ubuntu2.4 → 2.43-2ubuntu2.7).
  - Perl: CVE-2026-82560 (`perl`, `perl-base`, `perl-modules-5.40` and `libperl5.40` 5.40.1-7ubuntu0.3 → 5.40.1-7ubuntu0.4).
  - libheif: CVE-2026-120208 (`libheif1` and `libheif-plugin-aomdec` 1.21.2-3ubuntu0.6 → 1.21.2-3ubuntu0.7).

## 2026-11-07 · [#73](https://github.com/tronyx/Docker-Nagios/pull/73)

### Security

- The build now also upgrades the packages that come with the Ubuntu base image. `apt-get install` leaves those at the base image's versions, so their security fixes only arrived with a new base image, and the current `ubuntu:26.04` doesn't have these yet. This fixes CVE-2026-109518 in APT (`apt` and `libapt-pkg7.0` 3.2.0 → 3.2.1ubuntu0.1, high) and CVE-2026-86145, CVE-2026-89156, CVE-2026-89157, CVE-2026-89158, CVE-2026-89160, CVE-2026-89161, CVE-2026-89162 and CVE-2026-103111 in PCRE2 (`libpcre2-8-0` 10.46-1build1 → 10.46-1ubuntu0.1, medium).

### Changed

- NCPA is updated to [3.5.1](https://github.com/NagiosEnterprises/ncpa/blob/v3.5.1/CHANGES.rst). The image only includes its `check_ncpa.py` plugin, which is unchanged in this release, so only the version shown in the README and the image labels changes.

## 2026-10-29 · [#72](https://github.com/tronyx/Docker-Nagios/pull/72)

### Security

- The image is rebuilt with updated Ubuntu packages, fixing CVE-2026-111497, an out-of-bounds write in the Brotli decoder (`libbrotli1` 1.2.0-3build1 → 1.2.0-3ubuntu0.1, high).

## 2026-10-26 · [#71](https://github.com/tronyx/Docker-Nagios/pull/71)

### Security

- `setuptools`, which the Python plugins' `pywbem` depends on, is updated from 84.0.0 to 84.2.1, fixing [GHSA-xmj3-9gf7-h52w](https://github.com/advisories/GHSA-xmj3-9gf7-h52w) (low).

## 2026-10-22 · [#69](https://github.com/tronyx/Docker-Nagios/pull/69)

### Security

- certifi, which the Python plugins use, is updated to 2026.10.19. The old version trusted emSign root certificates whose intermediate CA keys were compromised ([GHSA-6q48-6c7w-9gw2](https://github.com/advisories/GHSA-6q48-6c7w-9gw2)).

### Changed

- NRPE is updated to [4.2.0](https://github.com/NagiosEnterprises/nrpe/releases/tag/nrpe-4.2.0), with upstream fixes for memory leaks and build warnings. The image includes only the `check_nrpe` plugin, so the new configuration options for the NRPE daemon do not apply.

### Project

- The vulnerability scans use Trivy 0.76.1, which distrusts the compromised eMudhra intermediate CA certificates. Trivy is now pinned by digest as well as by version.

## 2026-10-14 · [#68](https://github.com/tronyx/Docker-Nagios/pull/68)

### Project

- A `sync-develop` workflow fast-forwards `develop` to `master` after each release, so the release's merge commit no longer leaves `develop` one commit behind.

## 2026-10-14 · [#67](https://github.com/tronyx/Docker-Nagios/pull/67)

### Changed

- NagiosTV is updated to [0.10.0](https://github.com/chriscareycode/nagiostv-react/releases/tag/v0.10.0), with more AI summary options, sorting by next scheduled check, faster loading and more reliable polling.
- The Pebble service manager that the Ubuntu 26.04 base image ships is removed. The image uses runit, so Pebble never ran, but vulnerability scans check the Go runtime it's built with, and only a new base image could update it.

## 2026-10-06 · [#63](https://github.com/tronyx/Docker-Nagios/pull/63)

### Project

- A changelog (this file), linked from the README. The contributing guide and the pull request template ask for a line under **Unreleased** with each change.

## 2026-10-06 · [#62](https://github.com/tronyx/Docker-Nagios/pull/62)

### Security

- The image is rebuilt on the current `ubuntu:26.04` base with updated packages, fixing CVE-2026-42772 and CVE-2026-54873 in OpenSSL (`openssl`, `libssl3t64` and `openssl-provider-legacy` 3.5.5-1ubuntu3.6 → 3.5.5-1ubuntu3.7, low) and CVE-2026-94287 in `libxpm4` (1:3.5.17-1ubuntu0.26.04.1 → 1:3.5.17-1ubuntu0.26.04.2, medium).

### Changed

- `check_nwc_health` is updated to the latest upstream commit.

### Project

- The `update-pins` workflow never refreshed the base image digest. The script stopped silently while looking it up in CI (`awk` quitting early killed `docker buildx imagetools inspect`, and `pipefail` with `set -e` ended the script without a message), and the step still passed because its shell had no `pipefail`, so a pull request was opened with only the pins changed before that point and an empty summary. The script now asks buildx for the digest directly, and the step fails if the script does.
- `develop` is now the repository's default branch, so scheduled and manually started workflows run from it. The README's build badge shows `master`'s status, since that's what `latest` is built from.

## 2026-10-05 · [#60](https://github.com/tronyx/Docker-Nagios/pull/60)

### Fixed

- After `docker restart` (or `docker stop` and `docker start`), NSCA and Apache could get stuck restarting, logging `There's already an NSCA server running (PID 21). Bailing out...` and `httpd (pid 19) already running` over and over. A restart keeps the container's files, including their PID files in `/run`, and the new start reuses the same low process IDs, so a leftover PID file could point at a different, running service. Leftover PID files are now removed at startup, before any service starts. A container recreated with `docker compose up` was never affected.

### Project

- The smoke test also restarts the container with stale PID files in place and checks that it comes back healthy with no service restart-looping.

## 2026-09-30 · [#59](https://github.com/tronyx/Docker-Nagios/pull/59)

### Project

- The README notes that `update-pins` needs `peter-evans/create-pull-request` allowed when the repository restricts which actions can run.

## 2026-09-30 · [#58](https://github.com/tronyx/Docker-Nagios/pull/58)

### Changed

- **There's no default admin password any more.** On first start, the web interface password comes from `NAGIOSADMIN_PASS_FILE` (for Docker secrets) or `NAGIOSADMIN_PASS`; with neither set, a random one is generated and printed in the container log. An existing `htpasswd.users` is left as it is.
- `NAGIOS_TIMEZONE` and `NAGIOS_FQDN` are applied when the container starts instead of when the image is built, so setting them on `docker run` now takes effect.
- The container shuts down cleanly within a few seconds, well inside Docker's 10-second stop timeout, and exits with code 0.
- NCPA is updated to 3.5.0.
- The final image has 22 layers instead of 37.

### Added

- `check_nwc_health`, with its Perl dependencies (thanks to [FliesLikeABrick](https://github.com/FliesLikeABrick), [#55](https://github.com/tronyx/Docker-Nagios/pull/55)).
- Authenticated SMTP relays with TLS, set with `MAIL_RELAY_HOST`, `MAIL_RELAY_USERNAME` and `MAIL_RELAY_PASSWORD`, for sending notifications through a mail service (thanks to [FliesLikeABrick](https://github.com/FliesLikeABrick)). The credentials are kept in a separate, root-only file rather than Postfix's world-readable `main.cf`.
- Apache's `authnz_ldap` module is enabled, for LDAP logins in a customised site configuration (thanks to [FliesLikeABrick](https://github.com/FliesLikeABrick), [#54](https://github.com/tronyx/Docker-Nagios/pull/54)).
- `check_mysql` and `check_mysql_query`.
- `check_radius` is back. Nagios Plugins can't build it on Ubuntu 26.04, so the image includes Ubuntu's build from Monitoring Plugins instead; the README's new "Using check_radius" section shows how to set it up.
- `python-is-python3`, so plugins whose first line asks for `python` run.

### Fixed

- `check_game` wasn't built, because QStat was built after Nagios Plugins.
- A custom `NAGIOSADMIN_USER` could log in but had none of the admin permissions, which `cgi.cfg` gave to `nagiosadmin` only. They're now given to the configured user on first start.
- Without an `nsca.cfg`, the NSCA service restarted every second. It now stays idle until there is one.
- SMTP relay authentication didn't work on arm64, which was missing the SASL modules.
- NagiosGraph's multi-select fix wasn't applied to the default configuration, and its fallback for a missing `ngshared.pm` was broken. It's now restored from the image's copy.
- `check_icmp` could stop working when the plugin folder's owner was changed at startup.
- runit's `svlogd` template was being started as a service.

### Security

- Passwords are stored with bcrypt instead of unsalted SHA-1, and passed to `htpasswd` on its input instead of its command line, where other processes could see them. This applies when `htpasswd.users` is first created; an existing file isn't converted.
- Apache no longer shows its version in response headers and error pages. The README's new "Reverse Proxy and TLS" section covers serving the web interface over HTTPS.
- Binaries, CGIs, plugins and web files are owned by root, so the `nagios` user can only write to its configuration and data.
- The unused `xinetd` and `snmpd` packages are removed, and `ping` no longer has an unnecessary setuid bit.
- Published images carry an SBOM and build provenance.

### Project

- Every upstream source is pinned: git sources to an exact commit (tagged releases are checked against their tag, so a moved tag fails the build), the Ubuntu base image to its digest, downloads to a SHA-256 checksum, and the Python plugin packages, with their dependencies, to versions and hashes in `requirements.txt`. `scripts/update-pinned-checksums.sh` refreshes them, and the `update-pins` workflow runs it every other week and opens a pull request against `develop`.
- Every image is smoke-tested (`scripts/smoke-test.sh`) on both architectures before it's published: logins, the web interface, key plugins, file permissions and a clean shutdown.
- Every image is scanned with Trivy, with the results in the repository's Code scanning page. An image with a fixable critical vulnerability isn't published. A weekly `scan` workflow also rescans the published `master` and `develop` images.
- A `lint` workflow checks the Dockerfile (hadolint), the shell scripts (shellcheck) and the workflows (actionlint).
- The amd64 and arm64 Dockerfiles are merged into one `Dockerfile`.
- The build cache is kept in the GitHub Actions cache instead of a `tronyx/docker-nagios` repository on Docker Hub, and `[no-cache]` in a pushed commit's message rebuilds everything from scratch.
- Workflow tokens get only the permissions they need, GHCR is pushed to with the built-in token instead of a personal access token, buildx and BuildKit are pinned to released versions, and the Nagios components build with parallel `make`.
- Pull requests are built and tested but don't push images or cache.
- Stale-closed issues are locked by the `stale` workflow.
- The README is rewritten, with sections on credentials, `check_radius`, running behind a reverse proxy, and maintaining the image.

## 2026-09-03 · [#52](https://github.com/tronyx/Docker-Nagios/pull/52)

### Changed

- **The image is based on Ubuntu 26.04 LTS.**
- Nagios Core is updated to 4.5.14, Nagios Plugins to 2.5, NCPA to 3.4.3 and NagiosTV to 0.9.11.
- The image is built in stages, so build tools and sources stay out of the final image, cutting its size by nearly 60%.
- The NagiosTV and NCPA downloads are checked against SHA-256 checksums, and the Python plugin packages are pinned to versions.

### Added

- A Docker health check, which doesn't depend on the web interface credentials.

### Fixed

- Postfix couldn't start in its chroot.

### Project

- arm64 images are built on GitHub's arm64 runners instead of under QEMU emulation, with a build cache.
- The unsupported arm-v7 Dockerfile is removed.

## 2025-07-24 · [#45](https://github.com/tronyx/Docker-Nagios/pull/45)

### Fixed

- The NSCA build downloads `config.guess` and `config.sub` from Savannah's git server instead of its old CVS address.

## 2025-07-23 · [#44](https://github.com/tronyx/Docker-Nagios/pull/44)

### Changed

- Nagios Core is updated to 4.5.9, NRPE to 4.1.3, NCPA to 3.1.3 and NagiosTV to 0.9.5.

### Project

- A `stale` workflow marks and closes inactive issues.

## Earlier

Changes before July 2025 are listed in the [merged pull requests](https://github.com/tronyx/Docker-Nagios/pulls?q=is%3Apr+is%3Amerged+base%3Amaster).
