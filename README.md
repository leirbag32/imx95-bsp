```
git clone https://github.com/leirbag32/imx95-bsp.git
cd imx95-bsp
git submodule update --init
```

**build.sh is a script to generate only the flash.bin**

The following contains documentation about different OS / software that can be built and run on the i.MX95 FRDM board (probably other variants too like EVK, etc.)

# Building Buildroot

See [buildroot_external/README.md](buildroot_external/README.md)

# Mesa Panfrost (Open-source Vulkan GPU driver)

See [mesa_panfrost/README.md](mesa_panfrost/README.md)

# Android

See [android/README.md](android/README.md)

# UniKraft (Xen Guest Only)

```
# Install Kraft build tool
curl -sSfL https://get.kraftkit.sh | sh

# Build
cd demos/unikraft/
kraft build --plat xen --arch arm64
```

# ThreadX (M7 Only)

Requires *arm-none-eabi-gcc*:

```
export PATH=$HOME/tools/arm-gnu-toolchain-15.3.rel1-x86_64-arm-none-eabi/bin/:$PATH
cmake -B build-m7 -G Ninja -DCMAKE_TOOLCHAIN_FILE=cmake/cortex_m7.cmake -DCMAKE_BUILD_TYPE=Release .
cmake --build build-m7
```

Then libthreadx can be used in an application that setups startup code, vector table, etc. I used "MCUXpresso SDK" as this support NXP IMX95

```
python3 -m venv ~/threadxproject/.venv && source ~/threadxproject/.venv/bin/activate
export ARMGCC_DIR=$HOME/tools/arm-gnu-toolchain-15.3.rel1-x86_64-arm-none-eabi
cd ~/threadxproject/
pip install west
west init -m https://github.com/nxp-mcuxpresso/mcuxsdk-manifests.git mcuxsdk
# The following command is long...
cd mcuxsdk && west update
cd mcuxsdk
pip install -r scripts/requirements.txt

west build -p always -b frdmimx95 ~/projects/imx95-bsp/demos/threadx_hello --toolchain armgcc --config release -Dcore_id=cm7 -d ~/projects/imx95-bsp/demos/threadx_hello/build

cp build/*.bin ~/imx-mkimage/iMX95/m7_image.bin
# Rebuild the flash.bin
```

You can also load the elf with remoteproc for debugging from the A55

```
# Load/run the M7 firmware from Linux (remoteproc):
cp app.elf /lib/firmware/
echo app.elf > /sys/class/remoteproc/remoteproc0/firmware
echo start   > /sys/class/remoteproc/remoteproc0/state
```

# Zephyr

See [zephyr/README.md](zephyr/README.md)

# Fuchsia

See [fuchsia/README.md](fuchsia/README.md)

# Building flash.bin

1. Get the imx-mkimage repos: tool to create the final flash.bin
2. Get the ELE container (NXP signed): mx95b0-ahab-container.img (part of firmware-ele-imx at https://layers.openembedded.org/layerindex/recipe/397389/)
3. Get the LPDDR4/5 binaries: (part of firmware-imx at https://layers.openembedded.org/layerindex/recipe/496714/)
4. Build the OEI image: oei-m33-ddr.bin: this image only contains the code to
   initialize the DDR but the actual training data is appended later. The
   linker script has some memory between the code section and the data section
   where it's added (see ./devices/MIMX95/gcc/MIMX95_cm33.ld) and
   ./oei/ddr/helper.c is loading the training data (header) right after the
   s_code_end section

```
export OEI_CROSS_COMPILE=${TOOLS}/arm-gnu-toolchain-15.3.rel1-aarch64-arm-none-eabi/bin/arm-none-eabi-
make board=mx95lp4x-15 oei=ddr r=B0
```

5. Build the ATF image: bl31.bin . This is a base implementation of a Secure Monitor on Cortex A55, it runs at EL3.

**WARNING:** Pay attention to the CROSS_COMPILE, we need a AARCH64 toolchain (I use the one from the package manager)

```
export CROSS_COMPILE=aarch64-linux-gnu-
make PLAT=imx95 bl31
```

6. Build U-Boot: u-boot.bin and u-boot-spl.bin

```
cp ~/tools/firmware-ele-imx-2.0.5-29313e0/mx95b0-ahab-container.img
cp ../imx-atf/build/imx95/release/bl31.bin .
export CROSS_COMPILE=aarch64-linux-gnu-
make imx95_15x15_frdm_defconfig
make -j8
```

7. Build the SM (System Manager): NXP Application running on M33 that handles request from A55 and M7 for clocks and other requests through SCMI

```
export SM_CROSS_COMPILE=/home/user/tools/arm-gnu-toolchain-15.3.rel1-aarch64-arm-none-eabi/bin/arm-none-eabi-
make config=mx95evk cfg
make -j8
```

8. Generate the flash.bin from imx-makeimage:

```
export CROSS_COMPILE=/home/user/tools/arm-gnu-toolchain-15.3.rel1-aarch64-arm-none-eabi/bin/arm-none-eabi-
cp ../uboot-imx/u-boot.bin \
   ../uboot-imx/spl/u-boot-spl.bin \
   ~/tools/firmware-ele-imx-2.0.5-29313e0/mx95b0-ahab-container.img \
   ~/tools/firmware-imx-8.31-4fa5b46/firmware/ddr/synopsys/lpddr4x_* \
   ../imx-atf/build/imx95/release/bl31.bin \
   ../imx-oei/build/mx95lp4x-15/ddr/oei-m33-ddr.bin \
   ../imx-sm/build/mx95evk/m33_image.bin \
   iMX95/
make SOC=iMX95 LPDDR_TYPE=lpddr4x flash_a55
```

# USB Download Mode
**WARNING**: Avoid running this in a Virtual Machine, the USB connection doesn't seem to be well supported in U-Boot and other firmware and flashing binaries might fail or hang.
Get latest uuu binary from: https://github.com/nxp-imx/mfgtools

1. BootROM start M33
2. Flash.bin is loaded with "uuu". This is an AHAB Container Format IMX95 (See IMX95 Container Format) which contain 2 container: ELE and OEM. The ELE is provided by NXP and no source is available (mx95b0-ahab-container.img)
3. The same command need to be run twice, once to load/start the M33 and the 2nd time for U-Boot SPL to load the U-Boot payload over USB

```
sudo ./uuu -v uuu_configs/uboot.uuu
# If needed to write/update the rootfs, make sure to reboot after partition
sudo ./uuu -v uuu_configs/partition.uuu
sudo ./uuu -v uuu_configs/write_rootfs.uuu

# Booting Xen DOM0
sudo ./uuu -v uuu_configs/xen_dom0.uuu
...
```
