# Base OS: Debian 13 (trixie) with stable Perl (or use perl:5.44-slim-trixie for latest)
FROM perl:5.40-slim-trixie

# 1. Upgrade OS packages and install runtime-only dependencies
RUN apt-get update && apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
    tcsh libfreetype6 libxpm4 libxmu6 libidn-dev \
    procps libxinerama-dev python3 python3-venv && \
    LIBXPM=$(find /usr/lib -name 'libXpm.so.4' -print -quit) && \
    [ -n "$LIBXPM" ] && \
    ln -s "$LIBXPM" "$(dirname "$LIBXPM")/libXp.so.6" && \
    rm -rf /var/lib/apt/lists/*

# 2. Copy Generate code
RUN /bin/mkdir /data
COPY . /app
RUN /bin/chmod +x /app/python/notify.py

# 3. IDL installation (strip unused graphical Workbench & bundled JRE in same layer)
ARG IDL_INSTALLER
ARG IDL_VERSION
RUN /bin/mkdir /root/idl_install \
    && /bin/tar -xf /app/idl/install/$IDL_INSTALLER -C /root/idl_install/ \
    && /bin/cp /app/idl/install/idl_answer_file /root/idl_install/ \
    && /root/idl_install/install.sh -s < /root/idl_install/idl_answer_file \
    && /bin/cp /app/idl/install/lic_server.dat /usr/local/idl/license/ \
    && /bin/ln -s /usr/local/idl/$IDL_VERSION/bin/idl /usr/local/bin \
    && /usr/bin/find /usr/local/idl/$IDL_VERSION -type d \( -name 'jre' -o -name 'idlde' \) -prune -exec /bin/rm -rf {} + \
    && /bin/rm -rf /app/idl/install /root/idl_install

# 4. Build Perl & Python libraries, then purge compilers & kernel headers in the same layer
RUN apt-get update && \
    apt-get install -y --no-install-recommends build-essential curl && \
    (command -v cpanm >/dev/null || (/usr/bin/yes | /usr/local/bin/cpan App::cpanminus)) && \
    /usr/local/bin/cpanm --notest Bit::Vector Date::Calc Bundle::LWP File::NFSLock JSON && \
    /usr/bin/python3 -m venv /app/env && \
    /app/env/bin/pip install --no-cache-dir --upgrade pip boto3 requests && \
    apt-get purge -y --auto-remove -o APT::AutoRemove::RecommendsImportant=false \
        build-essential curl libc6-dev linux-libc-dev && \
    rm -rf ~/.cpanm /var/lib/apt/lists/*

LABEL version="0.2" \
      description="Containerized Generate: Processor"

ENTRYPOINT [ "/bin/tcsh", "/app/shell/ghrsst_seatmp_manager.sh" ]