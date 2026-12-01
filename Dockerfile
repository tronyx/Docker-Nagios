# syntax=docker/dockerfile:1
ARG BUILDKIT_SBOM_SCAN_CONTEXT=true
ARG BUILDKIT_SBOM_SCAN_STAGE=true

# Shared so the "nagios" account gets the same UID/GID in both stages
ARG NAGIOS_UID=5000
ARG NAGIOS_GID=5000

# Component versions, shared by the builder stage and the final image's labels
ARG NAGIOS_VERSION=4.5.14
ARG NAGIOS_PLUGINS_VERSION=2.5
ARG NRPE_VERSION=4.2.0
ARG NSCA_VERSION=2.10.3
ARG NCPA_VERSION=3.5.1
ARG NAGIOSTV_VERSION=0.10.0

# Multi-arch index digest, so the same value works for amd64 and arm64
ARG BASE_IMAGE=ubuntu:26.04@sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db

############################
# Builder stage: build Nagios and its plugins from source
############################
FROM ${BASE_IMAGE} AS builder

ARG NAGIOS_UID
ARG NAGIOS_GID
ARG NAGIOS_VERSION
ARG NAGIOS_PLUGINS_VERSION
ARG NRPE_VERSION
ARG NSCA_VERSION
# Exact upstream commits for every git source; tagged ones are also verified against their tag
ARG NAGIOS_COMMIT=cfa5684eb50facc3183d5ddb01d853b9eb9cc218
ARG NAGIOS_PLUGINS_COMMIT=8852bf48d5a190df3ca32da253ee4ddf38c35e16
ARG NRPE_COMMIT=cf47f059637fe4ad23dd4a5f2612e2787ce7c09d
ARG NSCA_COMMIT=c259e1c08d866cb0920bb807d36a174cca15b249
ARG NAGIOSGRAPH_COMMIT=c1d98baaea7df181dc558ebddfaa4338a2f70c5f
ARG QSTAT_COMMIT=84a2cac622afb6205dfae51a56110ca54e20890a
ARG WL_PLUGINS_COMMIT=4011ea1507eefa35a07ee11a3035a276d6c1fae0
ARG JR_PLUGINS_COMMIT=5914922632e59bb788db816a6940529e4c2f513f
ARG JE_PLUGINS_COMMIT=3b81f33e1277290475cddb78fb377701ddb38f95
ARG MSSQL_PLUGINS_COMMIT=c33be86a2ba5dc9671e4e1ff3fec7d496e32111b
ARG DF_PLUGINS_COMMIT=484c9fa8ad0d329aa0734fcc3615976d5b9b7c1c
ARG CHECK_MQTT_COMMIT=3e17c86d3b31dca30d2c249925d4843de6de71e9
ARG CHECK_NWC_HEALTH_COMMIT=22fcf6b5877e2e503316fed500581d538ae8cfea
ARG GNUCONFIG_COMMIT=428664896cf9e92d264976a960c76660938dffce
ARG GNUCONFIG_GUESS_SHA256=ac18bbd7dc3769e1646af49ebba331a391829f4a73579b735dc8d439bd1c7f07
ARG GNUCONFIG_SUB_SHA256=f9a31e9a3f5b7cbeb8d8c3f2015895a51e7222130114c9c363fcbccd78e4bf6b

ENV NAGIOS_HOME=/opt/nagios
ENV NAGIOS_USER=nagios
ENV NAGIOS_GROUP=nagios
ENV NAGIOS_CMDUSER=nagios
ENV NAGIOS_CMDGROUP=nagios
ENV DEBIAN_FRONTEND=noninteractive
ENV NG_CGI_URL=/cgi-bin
ENV NG_NAGIOS_CONFIG_FILE=${NAGIOS_HOME}/etc/nagios.cfg
ENV NG_CGI_DIR=${NAGIOS_HOME}/sbin
ENV NG_WWW_DIR=${NAGIOS_HOME}/share/nagiosgraph

RUN apt-get -qq update && \
    apt-get -qq -y install --no-install-recommends \
        apache2 \
        autoconf \
        automake \
        build-essential \
        ca-certificates \
        freetds-dev \
        gettext \
        git \
        gperf \
        libcgi-pm-perl \
        libdbi-dev \
        libgd-dev \
        libgd-gd2-perl \
        libfile-slurp-perl \
        libjson-xs-perl \
        libldap2-dev \
        libmariadb-dev \
        libmariadb-dev-compat \
        libnagios-object-perl \
        libpq-dev \
        libpython3-dev \
        libradcli4 \
        librrds-perl \
        libssl-dev \
        libxpm-dev \
        m4 \
        python3 \
        python3-pip \
        snmp \
        unzip \
        wget && \
    apt-get -qq clean && \
    rm -rf /var/lib/apt/lists/* && \
    git config --global advice.detachedHead false

RUN ( grep -Ei "^${NAGIOS_GROUP}"    /etc/group || groupadd --gid ${NAGIOS_GID} ${NAGIOS_GROUP} ) && \
    ( grep -Ei "^${NAGIOS_CMDGROUP}" /etc/group || groupadd ${NAGIOS_CMDGROUP} )
RUN ( id -u ${NAGIOS_USER}    || useradd --system --uid ${NAGIOS_UID} -d ${NAGIOS_HOME} -g ${NAGIOS_GROUP}    ${NAGIOS_USER} ) && \
    ( id -u ${NAGIOS_CMDUSER} || useradd --system -d ${NAGIOS_HOME} -g ${NAGIOS_CMDGROUP} ${NAGIOS_CMDUSER} )

RUN update-ca-certificates -f

# Usage: git-fetch-commit <url> <commit> <dir> [<tag>]
# With <tag>, the tag is fetched too (build scripts use git describe) and must point at <commit>.
COPY --chmod=755 <<'EOF' /usr/local/bin/git-fetch-commit
#!/bin/sh
set -eu
url=$1 commit=$2 dir=$3 tag=${4:-}
fetch() {
    n=1
    until git -C "$dir" fetch -q --depth 1 "$url" "$@"; do
        [ "$n" -lt 4 ] || return 1
        echo "$url: fetch failed, retrying in $((n * 10))s" >&2
        sleep $((n * 10))
        n=$((n + 1))
    done
}
git init -q "$dir"
if [ -n "$tag" ]; then
    fetch "refs/tags/$tag:refs/tags/$tag"
    tagged=$(git -C "$dir" rev-parse "refs/tags/$tag^{commit}")
    if [ "$tagged" != "$commit" ]; then
        echo "$url: tag $tag is $tagged, but the pinned commit is $commit" >&2
        exit 1
    fi
else
    fetch "$commit"
fi
git -C "$dir" checkout -q "$commit"
EOF

# Install Nagios Core
RUN cd /tmp && \
    git-fetch-commit https://github.com/NagiosEnterprises/nagioscore.git ${NAGIOS_COMMIT} nagioscore nagios-${NAGIOS_VERSION} && \
    cd nagioscore && \
    cp /usr/share/misc/config.* . && \
    ./configure \
        --prefix=${NAGIOS_HOME} \
        --exec-prefix=${NAGIOS_HOME} \
        --enable-event-broker \
        --with-command-user=${NAGIOS_CMDUSER} \
        --with-command-group=${NAGIOS_CMDGROUP} \
        --with-nagios-user=${NAGIOS_USER} \
        --with-nagios-group=${NAGIOS_GROUP} && \
    make -j"$(nproc)" all && \
    make install && \
    make install-config && \
    make install-commandmode && \
    make install-webconf && \
    make clean && \
    cd /tmp && rm -Rf nagioscore

# Install QStat (must precede Nagios Plugins, whose configure only builds check_game if qstat is found)
RUN cd /tmp && \
    git-fetch-commit https://github.com/multiplay/qstat.git ${QSTAT_COMMIT} qstat && \
    cd qstat && \
    ./autogen.sh && \
    ./configure && \
    make -j"$(nproc)" && \
    make install && \
    make clean && \
    cd /tmp && rm -Rf qstat

# Install Nagios Plugins
RUN cd /tmp && \
    git-fetch-commit https://github.com/nagios-plugins/nagios-plugins.git ${NAGIOS_PLUGINS_COMMIT} nagios-plugins release-${NAGIOS_PLUGINS_VERSION} && \
    cd nagios-plugins && \
    ./tools/setup && \
    ./configure \
        --prefix=${NAGIOS_HOME} \
        --with-ipv6 \
        --with-ping-command="/usr/bin/ping -n -U -W %d -c %d %s" \
        --with-ping6-command="/usr/bin/ping -6 -n -U -W %d -c %d %s" && \
    make -j"$(nproc)" && \
    make install && \
    make clean && \
    mkdir -p /usr/lib/nagios/plugins && \
    ln -sf ${NAGIOS_HOME}/libexec/utils.pm /usr/lib/nagios/plugins && \
    chown root:root ${NAGIOS_HOME}/libexec/check_icmp && \
    chmod u+s ${NAGIOS_HOME}/libexec/check_icmp && \
    cd /tmp && rm -Rf nagios-plugins

# Nagios Plugins can't build check_radius on 26.04 (no freeradius-client/radiusclient package), so take
# Ubuntu's radcli-based build from monitoring-plugins-standard; extracted, not installed, to skip its other plugins
RUN cd /tmp && \
    apt-get -qq update && \
    apt-get -qq download monitoring-plugins-standard && \
    dpkg-deb -x monitoring-plugins-standard_*.deb monitoring-plugins && \
    install -m 755 monitoring-plugins/usr/lib/nagios/plugins/check_radius ${NAGIOS_HOME}/libexec/ && \
    rm -rf monitoring-plugins monitoring-plugins-standard_*.deb /var/lib/apt/lists/*

# Install NRPE
RUN cd /tmp && \
    git-fetch-commit https://github.com/NagiosEnterprises/nrpe.git ${NRPE_COMMIT} nrpe nrpe-${NRPE_VERSION} && \
    cd nrpe && \
    ./configure && \
    make -j"$(nproc)" check_nrpe > /dev/null && \
    cp src/check_nrpe ${NAGIOS_HOME}/libexec/ && \
    make clean && \
    cd /tmp && rm -Rf nrpe

# Install NagiosGraph
RUN cd /tmp && \
    git-fetch-commit https://git.code.sf.net/p/nagiosgraph/git ${NAGIOSGRAPH_COMMIT} nagiosgraph && \
    cd nagiosgraph && \
    ./install.pl --install \
        --prefix /opt/nagiosgraph \
        --nagios-user ${NAGIOS_USER} \
        --www-user ${NAGIOS_USER} \
        --nagios-perfdata-file ${NAGIOS_HOME}/var/perfdata.log \
        --nagios-cgi-url /cgi-bin && \
    cp share/nagiosgraph.ssi ${NAGIOS_HOME}/share/ssi/common-header.ssi && \
    cd /tmp && rm -Rf nagiosgraph

# Install NSCA
# aarch64 isn't recognized by the config.guess/config.sub shipped with this NSCA tag, so they're
# replaced (on both architectures) with current ones from a pinned, checksum-verified gnuconfig commit
RUN cd /tmp && \
    git-fetch-commit https://github.com/NagiosEnterprises/nsca.git ${NSCA_COMMIT} nsca nsca-${NSCA_VERSION} && \
    cd nsca && \
    wget -q --tries=5 --waitretry=10 --retry-on-http-error=429,500,502,503,504 -O config.guess "https://raw.githubusercontent.com/spack/gnuconfig/${GNUCONFIG_COMMIT}/config.guess" && \
    wget -q --tries=5 --waitretry=10 --retry-on-http-error=429,500,502,503,504 -O config.sub "https://raw.githubusercontent.com/spack/gnuconfig/${GNUCONFIG_COMMIT}/config.sub" && \
    echo "${GNUCONFIG_GUESS_SHA256}  config.guess" | sha256sum -c - && \
    echo "${GNUCONFIG_SUB_SHA256}  config.sub" | sha256sum -c - && \
    ./configure \
        --prefix=${NAGIOS_HOME} \
        --with-nsca-user=${NAGIOS_USER} \
        --with-nsca-grp=${NAGIOS_GROUP} && \
    make -j"$(nproc)" all && \
    cp src/nsca ${NAGIOS_HOME}/bin/ && \
    cp src/send_nsca ${NAGIOS_HOME}/bin/ && \
    cp sample-config/nsca.cfg ${NAGIOS_HOME}/etc/ && \
    cp sample-config/send_nsca.cfg ${NAGIOS_HOME}/etc/ && \
    sed -i 's/^#server_address.*/server_address=0.0.0.0/'  ${NAGIOS_HOME}/etc/nsca.cfg && \
    cd /tmp && rm -Rf nsca

# Install additional plugins
# Python packages come from requirements.txt, which pins every package and dependency by version and hash
COPY requirements.txt /tmp/requirements.txt
RUN mkdir -p /opt/nagios-pyplugins && \
    cd /opt && \
    pip3 install --break-system-packages --no-cache-dir --require-hashes --only-binary :all: \
        --target=/opt/nagios-pyplugins -r /tmp/requirements.txt && \
    rm /tmp/requirements.txt && \
    git-fetch-commit https://github.com/willixix/naglio-plugins.git ${WL_PLUGINS_COMMIT} WL-Nagios-Plugins && \
    git-fetch-commit https://github.com/JasonRivers/nagios-plugins.git ${JR_PLUGINS_COMMIT} JR-Nagios-Plugins && \
    git-fetch-commit https://github.com/justintime/nagios-plugins.git ${JE_PLUGINS_COMMIT} JE-Nagios-Plugins && \
    git-fetch-commit https://github.com/nagiosenterprises/check_mssql_collection.git ${MSSQL_PLUGINS_COMMIT} nagios-mssql && \
    git-fetch-commit https://github.com/danfruehauf/nagios-plugins.git ${DF_PLUGINS_COMMIT} DF-Nagios-Plugins && \
    git-fetch-commit https://github.com/jpmens/check-mqtt.git ${CHECK_MQTT_COMMIT} jpmens-mqtt && \
    chmod +x /opt/WL-Nagios-Plugins/check* && \
    chmod +x /opt/JE-Nagios-Plugins/check_mem/check_mem.pl && \
    chmod +x /opt/DF-Nagios-Plugins/check_sql/check_sql && \
    chmod +x /opt/DF-Nagios-Plugins/check_jenkins/check_jenkins && \
    chmod +x /opt/DF-Nagios-Plugins/check_vpn/check_vpn && \
    chmod +x /opt/jpmens-mqtt/check-mqtt.py && \
    cp /opt/JE-Nagios-Plugins/check_mem/check_mem.pl ${NAGIOS_HOME}/libexec/ && \
    cp /opt/nagios-mssql/check_mssql_database.py ${NAGIOS_HOME}/libexec/ && \
    cp /opt/nagios-mssql/check_mssql_server.py ${NAGIOS_HOME}/libexec/ && \
    cp /opt/DF-Nagios-Plugins/check_sql/check_sql ${NAGIOS_HOME}/libexec/ && \
    cp /opt/DF-Nagios-Plugins/check_jenkins/check_jenkins ${NAGIOS_HOME}/libexec/ && \
    cp /opt/DF-Nagios-Plugins/check_vpn/check_vpn ${NAGIOS_HOME}/libexec/ && \
    cp /opt/jpmens-mqtt/check-mqtt.py ${NAGIOS_HOME}/libexec/ && \
    find /opt -maxdepth 2 -type d -name .git -exec rm -rf {} +

# Add check_apc.pl check
COPY plugins/check_apc.pl ${NAGIOS_HOME}/libexec/
RUN chmod +x ${NAGIOS_HOME}/libexec/check_apc.pl

# Add check_nwc_health
RUN cd /tmp && \
    git-fetch-commit https://github.com/lausser/check_nwc_health.git ${CHECK_NWC_HEALTH_COMMIT} check_nwc_health && \
    cd check_nwc_health && \
    git submodule update --init && \
    autoreconf && \
    ./configure && \
    make -j"$(nproc)" && \
    cp plugins-scripts/check_nwc_health ${NAGIOS_HOME}/libexec/ && \
    cd /tmp/ && \
    rm -rf check_nwc_health

# Discover the runtime shared-library packages actually linked by everything just
# built, so the final stage can install those instead of the full -dev packages.
RUN { find "${NAGIOS_HOME}/bin" "${NAGIOS_HOME}/sbin" "${NAGIOS_HOME}/libexec" -type f -perm -u+x; \
        find /usr/local/bin -maxdepth 1 -type f -perm -u+x; \
        find /opt/nagios-pyplugins -type f -name '*.so'; \
    } 2>/dev/null | sort -u | xargs -r -I{} ldd {} 2>/dev/null \
        | awk '{print $3}' | grep '^/' | sort -u \
        | xargs -r dpkg -S 2>/dev/null | cut -d: -f1 | sort -u > /runtime-packages.txt && \
    test -s /runtime-packages.txt

# Done here rather than in the final stage so COPY --from carries ownership over without duplicating
# every file in a chown layer. nagios also runs Apache/PHP, so it only gets write access to its data,
# not binaries, CGIs or web files. chown clears setuid bits, so check_icmp's and check_dhcp's are re-applied.
RUN chown -R root:${NAGIOS_GROUP} ${NAGIOS_HOME} /opt/nagiosgraph && \
    find ${NAGIOS_HOME} /opt/nagiosgraph -mindepth 1 -maxdepth 1 \! -name etc \! -name var \
        -exec chmod -R go-w '{}' + && \
    chmod u+s ${NAGIOS_HOME}/libexec/check_icmp ${NAGIOS_HOME}/libexec/check_dhcp && \
    chown -R ${NAGIOS_USER}:${NAGIOS_GROUP} \
        ${NAGIOS_HOME}/etc ${NAGIOS_HOME}/var /opt/nagiosgraph/etc /opt/nagiosgraph/var

############################
# Final image: runtime-only packages plus the artifacts copied from the builder
############################
FROM ${BASE_IMAGE}

ARG NAGIOS_UID
ARG NAGIOS_GID
ARG NAGIOS_VERSION
ARG NAGIOS_PLUGINS_VERSION
ARG NRPE_VERSION
ARG NSCA_VERSION
ARG NCPA_VERSION
ARG NAGIOSTV_VERSION

# CI overrides created/revision/source/url/version with build-specific values
LABEL org.opencontainers.image.title="Nagios" \
      org.opencontainers.image.description="Nagios Core with NagiosGraph, NRPE, NCPA, NSCA, NagiosTV and extra plugins" \
      org.opencontainers.image.url="https://github.com/tronyx/Docker-Nagios" \
      org.opencontainers.image.source="https://github.com/tronyx/Docker-Nagios" \
      org.opencontainers.image.documentation="https://github.com/tronyx/Docker-Nagios/blob/master/README.md" \
      org.opencontainers.image.authors="Tronyx <tronyx@tronflix.app>" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.version="${NAGIOS_VERSION}" \
      nagiosVersion="${NAGIOS_VERSION}" \
      nagiosPluginsVersion="${NAGIOS_PLUGINS_VERSION}" \
      nrpeVersion="${NRPE_VERSION}" \
      nscaVersion="${NSCA_VERSION}" \
      ncpaVersion="${NCPA_VERSION}" \
      nagiostvVersion="${NAGIOSTV_VERSION}"

# Environment variables
ENV NAGIOS_HOME=/opt/nagios
ENV NAGIOS_USER=nagios
ENV NAGIOS_GROUP=nagios
ENV NAGIOS_CMDUSER=nagios
ENV NAGIOS_CMDGROUP=nagios
ENV NAGIOS_FQDN=nagios.example.com
ENV NAGIOSADMIN_USER=nagiosadmin
ENV APACHE_RUN_USER=nagios
ENV APACHE_RUN_GROUP=nagios
ENV APACHE_LOCK_DIR=/var/run
ENV APACHE_LOG_DIR=/var/log/apache2
ENV NAGIOS_TIMEZONE=UTC
ENV DEBIAN_FRONTEND=noninteractive
ENV NG_CGI_URL=/cgi-bin
ENV NG_NAGIOS_CONFIG_FILE=${NAGIOS_HOME}/etc/nagios.cfg
ENV NG_CGI_DIR=${NAGIOS_HOME}/sbin
ENV NG_WWW_DIR=${NAGIOS_HOME}/share/nagiosgraph
ENV PYTHONPATH=/opt/nagios-pyplugins

COPY --from=builder /runtime-packages.txt /runtime-packages.txt
# $(cat /runtime-packages.txt) is split into package names on purpose
# The upgrade applies Ubuntu's fixes to the packages that come with the base image, which install leaves as they are
# hadolint ignore=SC2046
RUN echo postfix postfix/main_mailer_type string "'Internet Site'" | debconf-set-selections && \
    echo postfix postfix/mynetworks string "127.0.0.0/8" | debconf-set-selections && \
    echo postfix postfix/mailname string ${NAGIOS_FQDN} | debconf-set-selections && \
    apt-get -qq update && \
    apt-get -qq -y upgrade && \
    apt-get -qq -y install --no-install-recommends \
        $(cat /runtime-packages.txt) \
        apache2 \
        apache2-utils \
        bc \
        bsd-mailx \
        ca-certificates \
        curl \
        dnsutils \
        fping \
        gettext \
        iputils-ping \
        jq \
        libapache2-mod-php \
        libcache-memcached-perl \
        libcgi-pm-perl \
        libcrypt-des-perl \
        libcrypt-rijndael-perl \
        libcrypt-x509-perl \
        libdbd-mysql-perl \
        libdbd-pg-perl \
        libdbi-perl \
        libdigest-hmac-perl \
        libgd-gd2-perl \
        libfile-slurp-perl \
        libjson-perl \
        libjson-xs-perl \
        libnagios-object-perl \
        libmonitoring-plugin-perl \
        libnet-snmp-perl \
        libnet-tftp-perl \
        libnet-xmpp-perl \
        libredis-perl \
        librrds-perl \
        libsasl2-modules \
        libswitch-perl \
        libtext-glob-perl \
        libwww-perl \
        net-tools \
        netcat-traditional \
        openssh-client \
        php-cli \
        php-gd \
        postfix \
        python-is-python3 \
        python3 \
        python3-nagiosplugin \
        rsync \
        rsyslog \
        runit \
        smbclient \
        snmp \
        snmp-mibs-downloader \
        unzip \
        wget && \
    apt-get -qq clean && \
    rm -rf /var/lib/apt/lists/* /runtime-packages.txt /var/log/apt/* /var/log/dpkg.log /var/lib/dpkg/*-old && \
    rm -rf /usr/bin/pebble /var/lib/pebble

RUN ( grep -Ei "^${NAGIOS_GROUP}"    /etc/group || groupadd --gid ${NAGIOS_GID} ${NAGIOS_GROUP} ) && \
    ( grep -Ei "^${NAGIOS_CMDGROUP}" /etc/group || groupadd ${NAGIOS_CMDGROUP} ) && \
    ( id -u ${NAGIOS_USER}    || useradd --system --uid ${NAGIOS_UID} -d ${NAGIOS_HOME} -g ${NAGIOS_GROUP}    ${NAGIOS_USER} ) && \
    ( id -u ${NAGIOS_CMDUSER} || useradd --system -d ${NAGIOS_HOME} -g ${NAGIOS_CMDGROUP} ${NAGIOS_CMDUSER} ) && \
    update-ca-certificates -f

# Copy the compiled Nagios stack and plugins from the builder stage
COPY --from=builder ${NAGIOS_HOME} ${NAGIOS_HOME}
COPY --from=builder /opt/nagiosgraph /opt/nagiosgraph
COPY --from=builder /opt/nagios-pyplugins /opt/nagios-pyplugins
COPY --from=builder /opt/WL-Nagios-Plugins /opt/WL-Nagios-Plugins
COPY --from=builder /opt/JR-Nagios-Plugins /opt/JR-Nagios-Plugins
COPY --from=builder /opt/JE-Nagios-Plugins /opt/JE-Nagios-Plugins
COPY --from=builder /opt/nagios-mssql /opt/nagios-mssql
COPY --from=builder /opt/DF-Nagios-Plugins /opt/DF-Nagios-Plugins
COPY --from=builder /opt/jpmens-mqtt /opt/jpmens-mqtt
COPY --from=builder /usr/lib/nagios/plugins /usr/lib/nagios/plugins
COPY --from=builder /usr/local/bin/qstat /usr/local/bin/qstat
# Apache 2.4 default-denies /share and /sbin (cgi-bin) unless this vhost is enabled, or every request 403s.
COPY --from=builder /etc/apache2/sites-available/nagios.conf /etc/apache2/sites-available/nagios.conf

# Fail the build if the runtime package detection above missed a library anything we copied needs
RUN missing=$( { find ${NAGIOS_HOME}/bin ${NAGIOS_HOME}/sbin ${NAGIOS_HOME}/libexec /usr/local/bin -type f -perm -u+x; \
        find /opt/nagios-pyplugins -type f -name '*.so'; } | xargs -r ldd 2>/dev/null | grep 'not found' | sort -u ) && \
    if [ -n "${missing}" ]; then echo "Missing shared libraries:"; echo "${missing}"; exit 1; fi

# Install NCPA and NagiosTV
ARG NCPA_CHECK_SHA256=7b8a2634b8ca1cdd9479e9d1841fd5c49f471097d2ed3006c89338bdeba04c50
ARG NAGIOSTV_SHA256=842cece3b9237ed2089b910e534f3b91c777001b2cea4e22afce38b6f8429045
RUN wget -q --tries=5 --waitretry=10 --retry-on-http-error=429,500,502,503,504 -O ${NAGIOS_HOME}/libexec/check_ncpa.py https://raw.githubusercontent.com/NagiosEnterprises/ncpa/v${NCPA_VERSION}/client/check_ncpa.py && \
    echo "${NCPA_CHECK_SHA256}  ${NAGIOS_HOME}/libexec/check_ncpa.py" | sha256sum -c - && \
    chmod 755 ${NAGIOS_HOME}/libexec/check_ncpa.py && \
    cd /tmp && \
    wget -q --tries=5 --waitretry=10 --retry-on-http-error=429,500,502,503,504 https://github.com/chriscareycode/nagiostv-react/releases/download/v${NAGIOSTV_VERSION}/nagiostv-${NAGIOSTV_VERSION}.tar.gz && \
    echo "${NAGIOSTV_SHA256}  nagiostv-${NAGIOSTV_VERSION}.tar.gz" | sha256sum -c - && \
    tar --no-same-owner --no-same-permissions -xf nagiostv-${NAGIOSTV_VERSION}.tar.gz -C ${NAGIOS_HOME}/share/ && \
    rm nagiostv-${NAGIOSTV_VERSION}.tar.gz && \
    echo '{}' > ${NAGIOS_HOME}/share/nagiostv/client-settings.json && \
    chown ${NAGIOS_USER}:${NAGIOS_GROUP} ${NAGIOS_HOME}/share/nagiostv/client-settings.json

# Configure Apache, SNMP MIBs and Postfix
RUN sed -i.bak 's/.*\=www\-data//g' /etc/apache2/envvars && \
    sed -i "s,DocumentRoot.*,DocumentRoot ${NAGIOS_HOME}/share," /etc/apache2/sites-enabled/000-default.conf && \
    sed -i "s,</VirtualHost>,<IfDefine ENABLE_USR_LIB_CGI_BIN>\nScriptAlias /cgi-bin/ ${NAGIOS_HOME}/sbin/\n</IfDefine>\n</VirtualHost>," /etc/apache2/sites-enabled/000-default.conf && \
    ln -s /etc/apache2/mods-available/cgi.load /etc/apache2/mods-enabled/cgi.load && \
    a2enmod -q session session_cookie session_crypto auth_form request authnz_ldap && \
    sed -i -e 's/^ServerTokens .*/ServerTokens Prod/' -e 's/^ServerSignature .*/ServerSignature Off/' \
        /etc/apache2/conf-available/security.conf && \
    # Single-quoted so Apache resolves NAGIOS_FQDN from the container's environment at startup
    echo 'ServerName ${NAGIOS_FQDN}' > /etc/apache2/conf-available/servername.conf && \
    echo "PassEnv TZ" > /etc/apache2/conf-available/timezone.conf && \
    ln -s /etc/apache2/conf-available/servername.conf /etc/apache2/conf-enabled/servername.conf && \
    ln -s /etc/apache2/conf-available/timezone.conf /etc/apache2/conf-enabled/timezone.conf && \
    ln -s /etc/apache2/sites-available/nagios.conf /etc/apache2/sites-enabled/nagios.conf && \
    install -d -m 0755 /usr/share/snmp/mibs && \
    touch /usr/share/snmp/mibs/.foo && \
    ln -s /usr/share/snmp/mibs ${NAGIOS_HOME}/libexec/mibs && \
    download-mibs && echo "mibs +ALL" > /etc/snmp/snmp.conf && \
    ln -s ${NAGIOS_HOME}/bin/nagios /usr/local/bin/nagios && \
    mkdir -p ${NAGIOS_HOME}/etc/conf.d ${NAGIOS_HOME}/etc/monitor && \
    install -d -m 700 -o ${NAGIOS_USER} -g ${NAGIOS_GROUP} ${NAGIOS_HOME}/.ssh && \
    postfix check && \
    cp /etc/services /var/spool/postfix/etc/ && \
    echo "smtp_address_preference = ipv4" >> /etc/postfix/main.cf && \
    rm -rf /etc/rsyslog.d /etc/rsyslog.conf /etc/sv/getty-5 /etc/sv/svlogd

COPY overlay /

# The NagiosGraph fix must run before /orig/graph-etc is seeded so fresh bind mounts get the patched ngshared.pm.
# /orig holds the example config start_nagios copies in when a user starts with empty volumes.
RUN cd /opt/nagiosgraph/etc && \
    sh fix-nagiosgraph-multiple-selection.sh && \
    rm fix-nagiosgraph-multiple-selection.sh && \
    chown -R ${NAGIOS_USER}:${NAGIOS_GROUP} ${NAGIOS_HOME}/etc /opt/nagiosgraph/etc && \
    mkdir -p /orig && \
    cp -Rp ${NAGIOS_HOME}/var /orig/var && \
    cp -Rp ${NAGIOS_HOME}/etc /orig/etc && \
    cp -Rp /opt/nagiosgraph/etc /orig/graph-etc && \
    cp -Rp /opt/nagiosgraph/var /orig/graph-var && \
    ln -sf /etc/sv/* /etc/service

# Web UI (Apache) and NSCA
EXPOSE 80 5667

# Specify volumes
VOLUME "${NAGIOS_HOME}/var" "${NAGIOS_HOME}/etc" "/var/log/apache2" "/opt/Custom-Nagios-Plugins" "/opt/nagiosgraph/var" "/opt/nagiosgraph/etc"

# Fails unless Apache is answering HTTP requests and runit reports the nagios service as up.
# Deliberately credential-free: any HTTP response (even a 401) proves Apache is up; only a
# failed connection should count against the healthcheck. nagios.lock isn't used here since
# the runit run script execs nagios without -d/--daemon, so nagios never writes that file.
# hadolint ignore=DL3025
HEALTHCHECK --interval=30s --timeout=5s --start-period=45s --retries=3 \
    CMD curl -so /dev/null http://localhost/ && sv check /etc/service/nagios >/dev/null 2>&1 || exit 1

# Start command
CMD [ "/usr/local/bin/start_nagios" ]
