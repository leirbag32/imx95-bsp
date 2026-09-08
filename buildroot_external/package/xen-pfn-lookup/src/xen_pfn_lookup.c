// SPDX-License-Identifier: GPL-2.0
/*
 * /dev/xen_pfn_lookup: translates ranges of the calling process's own
 * VM_PFNMAP / VM_IO mappings to page frame numbers.
 *
 * /proc/self/pagemap reports VM_PFNMAP mappings as holes, so it can't
 * translate DRM GEM mappings such as panthor buffers that panvk returns from
 * vkMapMemory(). The Xen device model (QEMU) needs those frames to map
 * virtio-gpu hostmem blobs into a guest's p2m (see the matching Xen and QEMU
 * patches). On a direct-mapped dom0 the PFNs are machine frames; Xen still
 * checks that every frame is RAM owned by dom0 before mapping it.
 *
 * Only the caller's own address space is translated, and only for
 * CAP_SYS_ADMIN, the same requirement /proc/self/pagemap has for showing PFNs.
 * The PFNs are only valid while the mapping stays in place: the caller must
 * keep the mapping alive (and the backing object pinned) for as long as it
 * uses them.
 */

#include <linux/capability.h>
#include <linux/fs.h>
#include <linux/kernel.h>
#include <linux/miscdevice.h>
#include <linux/mm.h>
#include <linux/mmap_lock.h>
#include <linux/module.h>
#include <linux/slab.h>
#include <linux/uaccess.h>

#include "xen_pfn_lookup.h"

/* Pages translated per mmap_lock hold; results are copied out between holds. */
#define XPL_CHUNK_PAGES 512
/* Largest range per call (1 GiB of 4 KiB pages). */
#define XPL_MAX_PAGES (1ULL << 18)

static long xpl_translate(struct xen_pfn_lookup_translate __user *uarg)
{
	struct xen_pfn_lookup_translate arg;
	struct mm_struct *mm = current->mm;
	u64 __user *out;
	u64 done = 0;
	long ret = 0;
	u64 *buf;

	if (copy_from_user(&arg, uarg, sizeof(arg)))
		return -EFAULT;
	if (arg.flags || !arg.npages || arg.npages > XPL_MAX_PAGES)
		return -EINVAL;
	if (arg.addr & ~PAGE_MASK)
		return -EINVAL;
	if (arg.addr + (arg.npages << PAGE_SHIFT) < arg.addr)
		return -EINVAL;
	if (!mm)
		return -EINVAL;

	out = u64_to_user_ptr(arg.pfns);
	buf = kmalloc_array(XPL_CHUNK_PAGES, sizeof(*buf), GFP_KERNEL);
	if (!buf)
		return -ENOMEM;

	while (done < arg.npages && !ret) {
		u64 n = min_t(u64, XPL_CHUNK_PAGES, arg.npages - done);
		u64 i;

		if (mmap_read_lock_killable(mm)) {
			ret = -EINTR;
			break;
		}
		for (i = 0; i < n; i++) {
			unsigned long va = arg.addr + ((done + i) << PAGE_SHIFT);
			struct follow_pfnmap_args fa = {
				.vma = vma_lookup(mm, va),
				.address = va,
			};

			if (!fa.vma) {
				ret = -EFAULT;
				break;
			}
			/* Fails for non-PFNMAP/IO VMAs and for absent PTEs. */
			if (follow_pfnmap_start(&fa)) {
				ret = -ENOENT;
				break;
			}
			buf[i] = fa.pfn;
			follow_pfnmap_end(&fa);
		}
		mmap_read_unlock(mm);

		/* copy_to_user() can fault, so never call it under mmap_lock. */
		if (i && copy_to_user(out + done, buf, i * sizeof(*buf))) {
			ret = -EFAULT;
			break;
		}
		done += i;
	}

	kfree(buf);
	if (put_user(done, &uarg->done))
		return -EFAULT;
	return ret;
}

static long xpl_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	if (!capable(CAP_SYS_ADMIN))
		return -EPERM;

	switch (cmd) {
	case XEN_PFN_LOOKUP_IOC_TRANSLATE:
		return xpl_translate((struct xen_pfn_lookup_translate __user *)arg);
	default:
		return -ENOTTY;
	}
}

static const struct file_operations xpl_fops = {
	.owner = THIS_MODULE,
	.unlocked_ioctl = xpl_ioctl,
	.compat_ioctl = compat_ptr_ioctl,
};

static struct miscdevice xpl_misc = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = "xen_pfn_lookup",
	.fops = &xpl_fops,
	.mode = 0600,
};

module_misc_device(xpl_misc);

MODULE_DESCRIPTION("Translate a process's own PFNMAP user mappings to PFNs");
MODULE_LICENSE("GPL");
