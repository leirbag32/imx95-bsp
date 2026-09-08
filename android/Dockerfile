FROM ubuntu:22.04

ARG DEBIAN_FRONTEND=noninteractive
ARG USER_NAME=builder
ARG USER_UID=1000
ARG USER_GID=1000

# Packages required by the AOSP build (per source.android.com "Set up for AOSP development"),
# plus tools that are handy in a container (ccache, rsync, python, sudo, locales).
RUN apt-get update && apt-get install -y --no-install-recommends \
        git-core gnupg flex bison build-essential zip unzip curl \
        zlib1g-dev libc6-dev-i386 x11proto-core-dev libx11-dev lib32z1-dev \
        libgl1-mesa-dev libxml2-utils xsltproc fontconfig \
        python3 python-is-python3 wget \
        ca-certificates rsync ccache bc cpio file lz4 openssl libssl-dev \
        locales sudo procps less vim-tiny \
	uuid uuid-dev zlib1g-dev liblz-dev liblzo2-2 \
	     liblzo2-dev lzop git curl u-boot-tools mtd-utils \
	     android-sdk-libsparse-utils device-tree-compiler gdisk m4 bison \
	     flex make libssl-dev gcc-multilib libgnutls28-dev \
	     swig liblz4-tool libdw-dev dwarves bc cpio tar lz4 rsync \
	     ninja-build clang libelf-dev build-essential libncurses5 \
	python3-six python3-cryptography python3-pip \
	build-essential libparted-dev python3.10-dev pkg-config \
	xxd unzip efitools \
    && rm -rf /var/lib/apt/lists/*

# The build expects a UTF-8 locale
RUN locale-gen en_US.UTF-8
ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    AARCH32_GCC_CROSS_COMPILE=/opt/arm-gnu-toolchain-12.3.rel1-x86_64-arm-none-eabi/bin/arm-none-eabi- \
    AARCH64_GCC_CROSS_COMPILE=/opt/arm-gnu-toolchain-12.3.rel1-x86_64-aarch64-none-linux-gnu/bin/aarch64-none-linux-gnu- \
    MY_XEN_BOOTLOADER=/aosp/xen_bootloader/ \
    MY_XEN_KERNEL=/aosp/xen_kernel/ \
    KERNEL_PREBUILTS_PATH=/opt/android-kernel-prebuilts-6.18

RUN pip3 install west
RUN pip3 install pyparted

# Google's repo launcher
RUN curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o /usr/local/bin/repo \
    && chmod a+rx /usr/local/bin/repo

# AOSP should not be built as root; create a user matching the host UID/GID
RUN groupadd -g ${USER_GID} ${USER_NAME} \
    && useradd -m -u ${USER_UID} -g ${USER_GID} -s /bin/bash ${USER_NAME} \
    && echo "${USER_NAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USER_NAME} \
    && mkdir -p /aosp /ccache \
    && chown ${USER_UID}:${USER_GID} /aosp /ccache

# ccache speeds up rebuilds; mount /ccache from the host to keep it between runs
ENV USE_CCACHE=1 \
    CCACHE_EXEC=/usr/bin/ccache \
    CCACHE_DIR=/ccache

# Configure git identity at startup (repo refuses to run without one)
RUN printf '%s\n' \
    '#!/bin/bash' \
    'set -e' \
    'git config --global user.name  "Gabriel Huau"' \
    'git config --global user.email "ghuau@pm.me"' \
    'git config --global color.ui auto' \
    'ccache -M "${CCACHE_SIZE:-50G}" >/dev/null 2>&1 || true' \
    'exec "$@"' \
    > /usr/local/bin/entrypoint.sh && chmod +x /usr/local/bin/entrypoint.sh

USER ${USER_NAME}
WORKDIR /aosp

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/bin/bash"]
