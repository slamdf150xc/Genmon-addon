ARG BUILD_FROM=ghcr.io/home-assistant/base-python:3.12-alpine3.22
FROM ${BUILD_FROM}

# Install lightweight runtime dependencies in a stable cached layer
RUN apk add --no-cache \
        git \
        libffi \
        libstdc++ \
        net-tools \
        openssl \
        procps-ng \
        sudo \
        tzdata

# Pin upstream GenMon version and commit so Docker busts cache on updates
ARG GENMON_VERSION="2.0.6"
ARG GENMON_COMMIT="ceb52001da438e02d5d6a4ae8442314fd0bbb5f2"

WORKDIR /opt/genmon

# Fetch pinned GenMon commit, install Python dependencies, and strip build toolchain
RUN set -eux \
    && apk add --no-cache --virtual .build-deps \
        cargo \
        cmake \
        g++ \
        gcc \
        libffi-dev \
        linux-headers \
        make \
        musl-dev \
        openssl-dev \
        python3-dev \
        rust \
    && git init /opt/genmon \
    && git -C /opt/genmon remote add origin https://github.com/jgyates/genmon.git \
    && git -C /opt/genmon fetch --depth 1 origin "${GENMON_COMMIT}" \
    && git -C /opt/genmon checkout --quiet FETCH_HEAD \
    && pip install --no-cache-dir --upgrade pip setuptools wheel \
    && pip install --no-cache-dir --prefer-binary -r /opt/genmon/requirements.txt \
    && python3 -c 'import sys; sys.path.insert(0, "/opt/genmon"); from genloader import Loader; Loader.RemoveStrayPackages()' \
    && sed -i "s|baseUrl:[[:space:]]*'/cmd/'|baseUrl:      'cmd/'|" /opt/genmon/static/js/genmon.js \
    && chmod +x \
        /opt/genmon/genmonmaint.sh \
        /opt/genmon/startgenmon.sh \
        /opt/genmon/genloader.py \
        /opt/genmon/genserv.py \
        /opt/genmon/genmon.py \
    && apk del --purge .build-deps \
    && rm -rf /root/.cache /root/.cargo /root/.rustup /tmp/*

COPY run.sh /run.sh
RUN chmod a+x /run.sh

EXPOSE 8000 9083

CMD [ "/run.sh" ]

# Build arguments for OCI / Home Assistant labels (must be declared after FROM)
ARG BUILD_ARCH
ARG BUILD_DATE
ARG BUILD_DESCRIPTION
ARG BUILD_NAME
ARG BUILD_REF
ARG BUILD_REPOSITORY
ARG BUILD_VERSION

LABEL \
    io.hass.name="${BUILD_NAME}" \
    io.hass.description="${BUILD_DESCRIPTION}" \
    io.hass.arch="${BUILD_ARCH}" \
    io.hass.type="addon" \
    io.hass.version="${BUILD_VERSION}" \
    maintainer="Randy Brown <slamdf150xc@gmail.com>" \
    org.opencontainers.image.title="${BUILD_NAME}" \
    org.opencontainers.image.description="${BUILD_DESCRIPTION}" \
    org.opencontainers.image.vendor="Randy Brown" \
    org.opencontainers.image.authors="Randy Brown <slamdf150xc@gmail.com>" \
    org.opencontainers.image.licenses="MIT" \
    org.opencontainers.image.url="https://github.com/slamdf150xc/Genmon-addon" \
    org.opencontainers.image.source="https://github.com/${BUILD_REPOSITORY}" \
    org.opencontainers.image.documentation="https://github.com/${BUILD_REPOSITORY}/blob/main/genmon/DOCS.md" \
    org.opencontainers.image.created="${BUILD_DATE}" \
    org.opencontainers.image.revision="${BUILD_REF}" \
    org.opencontainers.image.version="${BUILD_VERSION}" \
    org.genmon.version="${GENMON_VERSION}" \
    org.genmon.commit="${GENMON_COMMIT}"
