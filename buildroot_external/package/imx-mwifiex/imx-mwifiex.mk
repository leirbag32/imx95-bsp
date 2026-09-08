################################################################################
#
# imx-mwifiex
#
################################################################################

# NXP i.MX Wi-Fi driver, tag lf-6.18.20-2.0.0
IMX_MWIFIEX_VERSION = 2e481212d262758cbd4d0fc7ea95a2ad5f704bc3
IMX_MWIFIEX_SITE = https://github.com/nxp-imx/mwifiex.git
IMX_MWIFIEX_SITE_METHOD = git
IMX_MWIFIEX_LICENSE = GPL-2.0
IMX_MWIFIEX_LICENSE_FILES = LICENSE

IMX_MWIFIEX_MODULE_MAKE_OPTS = KERNELDIR=$(LINUX_DIR)

define IMX_MWIFIEX_LINUX_CONFIG_FIXUPS
	$(call KCONFIG_ENABLE_OPT,CONFIG_NET)
	$(call KCONFIG_ENABLE_OPT,CONFIG_WIRELESS)
	$(call KCONFIG_ENABLE_OPT,CONFIG_CFG80211)
	$(call KCONFIG_ENABLE_OPT,CONFIG_MMC)
	$(call KCONFIG_ENABLE_OPT,CONFIG_PCI)
	$(call KCONFIG_ENABLE_OPT,CONFIG_RTC_CLASS)
endef

$(eval $(kernel-module))
$(eval $(generic-package))
