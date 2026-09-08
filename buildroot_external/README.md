Xen Config is for having Linux with Xen Tools and running as Dom0.

The other config without Xen is just a regular rootfs for doing some dev/debug (with panfrost or other OS)

```
cd ../buildroot/
make BR2_EXTERNAL="../buildroot_external/" imx95_xen_defconfig
# or
make BR2_EXTERNAL="../buildroot_external/" imx95_defconfig

make BR2_EXTERNAL="../buildroot_external/"
```

**I have some custom packages, the changes are mostly for Fuschsia to support virtualization of the GPU with virtio.
It's not well supported, it works but slow and the code is a mixed of AI generated and temporary hacks.**

# Xen

There is a `/data/` partition created in the fstab, it's mostly to hold the fuchsia images and update them without updating the rootfs.
