#!/bin/bash

set -e

export TOOLS=/home/user/tools/
export OEI_CROSS_COMPILE=${TOOLS}/arm-gnu-toolchain-15.3.rel1-aarch64-arm-none-eabi/bin/arm-none-eabi-
export SM_CROSS_COMPILE=/home/user/tools/arm-gnu-toolchain-15.3.rel1-aarch64-arm-none-eabi/bin/arm-none-eabi-

cd imx-oei/
make board=mx95lp4x-15 oei=ddr r=B0
cd ..

cd imx-atf/
export CROSS_COMPILE=aarch64-linux-gnu-
make PLAT=imx95 bl31
cd ..

cd uboot-imx/
cp ~/tools/firmware-ele-imx-2.0.5-29313e0/mx95b0-ahab-container.img .
cp ../imx-atf/build/imx95/release/bl31.bin .
make imx95_15x15_frdm_defconfig
make -j8
cd ..

cd imx-sm
make config=mx95evk cfg
make -j8
cd ..

cd imx-mkimage/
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
cp iMX95/flash.bin ../
cd ..
