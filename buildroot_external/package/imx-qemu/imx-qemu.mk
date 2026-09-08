################################################################################
#
# imx-qemu
#
################################################################################

# NXP i.MX QEMU tree, tag lf-6.18.20-2.0.0 (QEMU 10.2.2), matching the
# NXP Xen tree of the imx-xen package.
IMX_QEMU_VERSION = b0e5325c046df1a2084d308fed222c8e77366bcb
IMX_QEMU_SITE = https://github.com/nxp-imx/imx-qemu.git
IMX_QEMU_SITE_METHOD = git
IMX_QEMU_LICENSE = GPL-2.0, LGPL-2.1, MIT, BSD-3-Clause, BSD-2-Clause, Others/BSD-1c
IMX_QEMU_LICENSE_FILES = COPYING COPYING.LIB
IMX_QEMU_CPE_ID_VENDOR = qemu
IMX_QEMU_CPE_ID_PRODUCT = qemu

IMX_QEMU_DEPENDENCIES = \
	host-meson \
	host-pkgconf \
	host-python3 \
	host-python-distlib \
	host-python-setuptools \
	host-python-wheel \
	rutabaga-gfx-ffi \
	dtc \
	imx-xen \
	libglib2 \
	pixman \
	zlib

# A git checkout, unlike a release tarball, does not contain the meson
# subprojects needed by the build, and the build runs with
# --disable-download. Pre-provide them (same versions as NXP's recipe).
IMX_QEMU_KEYCODEMAPDB_VERSION = f5772a62ec52591ff6870b7e8ef32482371f22c6
IMX_QEMU_SOFTFLOAT3_VERSION = b64af41c3276f97f0e181920400ee056b9c88037
IMX_QEMU_TESTFLOAT3_VERSION = e7af9751d9f9fd3b47911f51a5cfd08af256a9ab
IMX_QEMU_EXTRA_DOWNLOADS = \
	https://gitlab.com/qemu-project/keycodemapdb/-/archive/$(IMX_QEMU_KEYCODEMAPDB_VERSION)/keycodemapdb-$(IMX_QEMU_KEYCODEMAPDB_VERSION).tar.gz \
	https://gitlab.com/qemu-project/berkeley-softfloat-3/-/archive/$(IMX_QEMU_SOFTFLOAT3_VERSION)/berkeley-softfloat-3-$(IMX_QEMU_SOFTFLOAT3_VERSION).tar.gz \
	https://gitlab.com/qemu-project/berkeley-testfloat-3/-/archive/$(IMX_QEMU_TESTFLOAT3_VERSION)/berkeley-testfloat-3-$(IMX_QEMU_TESTFLOAT3_VERSION).tar.gz

define IMX_QEMU_INSTALL_SUBPROJECTS
	rm -rf $(@D)/subprojects/keycodemapdb
	mkdir -p $(@D)/subprojects/keycodemapdb
	$(TAR) --strip-components=1 -C $(@D)/subprojects/keycodemapdb \
		-xf $(IMX_QEMU_DL_DIR)/keycodemapdb-$(IMX_QEMU_KEYCODEMAPDB_VERSION).tar.gz
	rm -rf $(@D)/subprojects/berkeley-softfloat-3
	mkdir -p $(@D)/subprojects/berkeley-softfloat-3
	$(TAR) --strip-components=1 -C $(@D)/subprojects/berkeley-softfloat-3 \
		-xf $(IMX_QEMU_DL_DIR)/berkeley-softfloat-3-$(IMX_QEMU_SOFTFLOAT3_VERSION).tar.gz
	cp -f $(@D)/subprojects/packagefiles/berkeley-softfloat-3/* \
		$(@D)/subprojects/berkeley-softfloat-3/
	rm -rf $(@D)/subprojects/berkeley-testfloat-3
	mkdir -p $(@D)/subprojects/berkeley-testfloat-3
	$(TAR) --strip-components=1 -C $(@D)/subprojects/berkeley-testfloat-3 \
		-xf $(IMX_QEMU_DL_DIR)/berkeley-testfloat-3-$(IMX_QEMU_TESTFLOAT3_VERSION).tar.gz
	cp -f $(@D)/subprojects/packagefiles/berkeley-testfloat-3/* \
		$(@D)/subprojects/berkeley-testfloat-3/
endef
IMX_QEMU_POST_EXTRACT_HOOKS += IMX_QEMU_INSTALL_SUBPROJECTS

# Need the LIBS variable because librt and libm are
# not automatically pulled. :-(
IMX_QEMU_LIBS = -lrt -lm

IMX_QEMU_VARS = LIBTOOL=$(HOST_DIR)/bin/libtool

# aarch64: "xenpvh" machine, the device model of the Android guest.
# i386: "xenpv" machine, used by xencommons and libxl on all
# architectures for the Dom0 / PV backends.
IMX_QEMU_OPTS = \
	--target-list="aarch64-softmmu i386-softmmu" \
	--enable-system \
	--disable-linux-user \
	--enable-xen \
	--enable-rutabaga-gfx \
	--disable-kvm \
	--enable-tcg \
	--enable-fdt \
	--enable-vnc \
	--disable-vnc-sasl \
	--disable-vnc-jpeg \
	--disable-png \
	--disable-slirp \
	--disable-install-blobs \
	--enable-trace-backends=nop \
	--disable-guest-agent

ifeq ($(BR2_TOOLCHAIN_USES_UCLIBC),y)
IMX_QEMU_OPTS += --disable-vhost-user
else
# NXP's vhost-user backends (e.g. vhost-user-video) need Xen grant
# support in libvhost-user, as enabled by NXP's own recipe.
IMX_QEMU_OPTS += --enable-vhost-user -Dlibvhost-user:xen=enabled
endif

ifeq ($(BR2_PACKAGE_IMX_QEMU_SDL),y)
IMX_QEMU_OPTS += --enable-sdl
IMX_QEMU_DEPENDENCIES += sdl2
IMX_QEMU_VARS += SDL2_CONFIG=$(STAGING_DIR)/usr/bin/sdl2-config
else
IMX_QEMU_OPTS += --disable-sdl
endif

ifeq ($(BR2_PACKAGE_IMX_QEMU_OPENGL),y)
IMX_QEMU_OPTS += --enable-opengl
IMX_QEMU_DEPENDENCIES += libepoxy
else
IMX_QEMU_OPTS += --disable-opengl
endif

ifeq ($(BR2_PACKAGE_IMX_QEMU_VIRGLRENDERER),y)
IMX_QEMU_OPTS += --enable-virglrenderer
IMX_QEMU_DEPENDENCIES += virglrenderer
else
IMX_QEMU_OPTS += --disable-virglrenderer
endif

ifeq ($(BR2_PACKAGE_IMX_QEMU_TOOLS),y)
IMX_QEMU_OPTS += --enable-tools
else
IMX_QEMU_OPTS += --disable-tools
endif

ifeq ($(BR2_PACKAGE_LIBSECCOMP),y)
IMX_QEMU_OPTS += --enable-seccomp
IMX_QEMU_DEPENDENCIES += libseccomp
else
IMX_QEMU_OPTS += --disable-seccomp
endif

ifeq ($(BR2_PACKAGE_ZSTD),y)
IMX_QEMU_OPTS += --enable-zstd
IMX_QEMU_DEPENDENCIES += zstd
else
IMX_QEMU_OPTS += --disable-zstd
endif

# Override CPP, as it expects to be able to call it like it'd
# call the compiler.
define IMX_QEMU_CONFIGURE_CMDS
	unset TARGET_DIR; \
	cd $(@D); \
		LIBS='$(IMX_QEMU_LIBS)' \
		$(TARGET_CONFIGURE_OPTS) \
		$(TARGET_CONFIGURE_ARGS) \
		CPP="$(TARGET_CC) -E" \
		$(IMX_QEMU_VARS) \
		./configure \
			--prefix=/usr \
			--cross-prefix=$(TARGET_CROSS) \
			--audio-drv-list= \
			--python=$(HOST_DIR)/bin/python3 \
			--ninja=$(HOST_DIR)/bin/ninja \
			--disable-alsa \
			--disable-asan \
			--disable-bpf \
			--disable-brlapi \
			--disable-bsd-user \
			--disable-cap-ng \
			--disable-capstone \
			--disable-containers \
			--disable-coreaudio \
			--disable-curl \
			--disable-curses \
			--disable-dbus-display \
			--disable-docs \
			--disable-download \
			--disable-dsound \
			--disable-fuse \
			--disable-hvf \
			--disable-jack \
			--disable-libiscsi \
			--disable-libssh \
			--disable-libusb \
			--disable-linux-aio \
			--disable-linux-io-uring \
			--disable-malloc-trim \
			--disable-membarrier \
			--disable-mpath \
			--disable-netmap \
			--disable-nettle \
			--disable-numa \
			--disable-oss \
			--disable-pa \
			--disable-pipewire \
			--disable-plugins \
			--disable-rbd \
			--disable-selinux \
			--disable-sparse \
			--disable-spice \
			--disable-strip \
			--disable-ubsan \
			--disable-usb-redir \
			--disable-vde \
			--disable-vhost-crypto \
			--disable-vhost-user-blk-server \
			--disable-virtfs \
			--disable-whpx \
			--enable-attr \
			--enable-vhost-net \
			--disable-hexagon-idef-parser \
			$(IMX_QEMU_OPTS)
endef

define IMX_QEMU_BUILD_CMDS
	unset TARGET_DIR; \
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D)
endef

define IMX_QEMU_INSTALL_TARGET_CMDS
	unset TARGET_DIR; \
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D) DESTDIR=$(TARGET_DIR) install
endef

$(eval $(generic-package))
