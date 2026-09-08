# Build

See: https://fuchsia.dev/fuchsia-src/get-started/build_fuchsia

Once it's pulled, you can apply the patch
```
cd fuchsia
git am fuchsia.patch
fx set workbench.xen-arm64
fx build
```

Copy the images to the target

```
scp out/workbench_eng.xen-arm64-balanced/obj/products/workbench/workbench_eng.xen-arm64/product_bundle/system_a/fuchsia.zbi root@10.0.0.2:/data/
simg2img out/workbench_eng.xen-arm64-balanced/obj/products/workbench/workbench_eng.xen-arm64/product_bundle/system_a/fxfs.sparse.blk fuchsia-disk.img
scp fuchsia-disk.img root@10.0.0.2:/data/
```

# Run (Xen)

