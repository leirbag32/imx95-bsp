################################################################################
#
# xen-pfn-lookup
#
################################################################################

# Local kernel module: /dev/xen_pfn_lookup, used by the patched QEMU (Xen
# device model) to translate VM_PFNMAP mappings (panvk/panthor buffers) that
# /proc/self/pagemap can't see.
XEN_PFN_LOOKUP_VERSION = 1.0
XEN_PFN_LOOKUP_SITE = $(BR2_EXTERNAL_IMX95_CUSTOM_PATH)/package/xen-pfn-lookup/src
XEN_PFN_LOOKUP_SITE_METHOD = local
XEN_PFN_LOOKUP_LICENSE = GPL-2.0

$(eval $(kernel-module))
$(eval $(generic-package))
