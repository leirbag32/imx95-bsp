/* SPDX-License-Identifier: GPL-2.0 WITH Linux-syscall-note */
/*
 * Userspace interface of /dev/xen_pfn_lookup. See xen_pfn_lookup.c.
 */
#ifndef XEN_PFN_LOOKUP_H
#define XEN_PFN_LOOKUP_H

#include <linux/ioctl.h>
#include <linux/types.h>

struct xen_pfn_lookup_translate {
	/* In: page-aligned start of a range in the caller's address space. */
	__u64 addr;
	/* In: number of pages to translate. */
	__u64 npages;
	/* In: user pointer to an array of npages __u64, receives the PFNs. */
	__u64 pfns;
	/* In: must be 0. */
	__u64 flags;
	/* Out: number of leading pages translated (also set on error). */
	__u64 done;
};

#define XEN_PFN_LOOKUP_IOC_MAGIC 'X'
#define XEN_PFN_LOOKUP_IOC_TRANSLATE \
	_IOWR(XEN_PFN_LOOKUP_IOC_MAGIC, 0x01, struct xen_pfn_lookup_translate)

#endif /* XEN_PFN_LOOKUP_H */
