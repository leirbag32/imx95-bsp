################################################################################
#
# imx-xen
#
################################################################################

# NXP i.MX Xen tree, tag lf-6.18.20-2.0.0 (Xen 4.21)
IMX_XEN_VERSION = 5b50ecdab259f803211b2099afccda212a0662b5
IMX_XEN_SITE = https://github.com/nxp-imx/imx-xen.git
IMX_XEN_SITE_METHOD = git
IMX_XEN_LICENSE = GPL-2.0
IMX_XEN_LICENSE_FILES = COPYING LICENSES/GPL-2.0
IMX_XEN_CPE_ID_VENDOR = xen
IMX_XEN_CPE_ID_PRODUCT = xen
IMX_XEN_CPE_ID_PREFIX = cpe:2.3:o

IMX_XEN_DEPENDENCIES = \
	host-acpica \
	host-meson \
	host-pkgconf \
	host-python3 \
	host-python-distlib

IMX_XEN_CONF_OPTS = \
	--disable-golang \
	--disable-ocamltools \
	--with-initddir=/etc/init.d \
	--disable-werror

IMX_XEN_CONF_ENV = PYTHON=$(HOST_DIR)/bin/python3
IMX_XEN_MAKE_ENV = \
	XEN_TARGET_ARCH=arm64 \
	CROSS_COMPILE=$(TARGET_CROSS) \
	HOST_EXTRACFLAGS="-Wno-error" \
	XEN_HAS_CHECKPOLICY=n \
	$(TARGET_CONFIGURE_OPTS)

ifeq ($(BR2_PACKAGE_IMX_XEN_HYPERVISOR),y)
IMX_XEN_MAKE_OPTS += dist-xen
IMX_XEN_INSTALL_IMAGES = YES
define IMX_XEN_INSTALL_IMAGES_CMDS
	cp $(@D)/xen/xen $(BINARIES_DIR)
endef
else
IMX_XEN_CONF_OPTS += --disable-xen
endif

ifeq ($(BR2_PACKAGE_IMX_XEN_TOOLS),y)
IMX_XEN_DEPENDENCIES += \
	dtc \
	libaio \
	libglib2 \
	ncurses \
	openssl \
	pixman \
	slirp \
	util-linux \
	yajl
ifeq ($(BR2_PACKAGE_ARGP_STANDALONE),y)
IMX_XEN_DEPENDENCIES += argp-standalone
endif
IMX_XEN_MAKE_OPTS += dist-tools
IMX_XEN_INSTALL_TARGET_OPTS = DESTDIR=$(TARGET_DIR) install-tools

# The libraries, headers and pkg-config files are needed to build
# imx-qemu with Xen support.
IMX_XEN_INSTALL_STAGING = YES
IMX_XEN_INSTALL_STAGING_OPTS = DESTDIR=$(STAGING_DIR) install-tools

# Use the QEMU from the imx-qemu package as device model, instead of
# building Xen's bundled qemu-xen. The i386 target provides the "xenpv"
# machine used by xencommons and libxl for the Dom0 / PV backends;
# guests use qemu-system-aarch64 ("xenpvh") via device_model_override.
IMX_XEN_CONF_OPTS += --with-system-qemu=/usr/bin/qemu-system-i386

define IMX_XEN_INSTALL_INIT_SYSV
	mv $(TARGET_DIR)/etc/init.d/xencommons $(TARGET_DIR)/etc/init.d/S50xencommons
	mv $(TARGET_DIR)/etc/init.d/xen-watchdog $(TARGET_DIR)/etc/init.d/S50xen-watchdog
	mv $(TARGET_DIR)/etc/init.d/xendomains $(TARGET_DIR)/etc/init.d/S60xendomains
endef
else
IMX_XEN_INSTALL_TARGET = NO
IMX_XEN_CONF_OPTS += --disable-tools
endif

$(eval $(autotools-package))
