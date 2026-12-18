```
export BR=$HOME/projects/imx95-bsp/buildroot/output_imx95/

sudo apt build-dep -y mesa
sudo apt install -y git curl rsync

# Rust toolchain
curl --proto '=https' -sSf https://sh.rustup.rs | sh -s -- -y
source $HOME/.cargo/env
rustup target add aarch64-unknown-linux-gnu
cargo install bindgen-cli

# Mesa source
git clone https://gitlab.freedesktop.org/mesa/mesa.git
cd mesa

# LLVM
LLVM_VER=$(llvm-config --version | cut -d. -f1)
cat > env.sh << EOF
export PATH=\$HOME/.cargo/bin:\$HOME/mesa-host/bin:\$PATH
export LIBCLANG_PATH=/usr/lib/llvm-$LLVM_VER/lib
export CLANG_PATH=/usr/lib/llvm-$LLVM_VER/bin/clang
export BR=$BR
EOF
source env.sh

# Meson machine config files
cat > rust-native.ini << EOF
[binaries]
rust = '$HOME/.cargo/bin/rustc'
bindgen = '$HOME/.cargo/bin/bindgen'
EOF

cat > rust-aarch64.ini << EOF
[binaries]
rust = ['rustc', '--target', 'aarch64-unknown-linux-gnu']
rust_ld = '$(ls $BR/host/bin/aarch64-*-linux-gnu-gcc | head -1)'
EOF

cat > host-tools.ini << EOF
[binaries]
mesa_clc = '$HOME/mesa-host/bin/mesa_clc'
vtn_bindgen2 = '$HOME/mesa-host/bin/vtn_bindgen2'
panfrost_compile = '$HOME/mesa-host/bin/panfrost_compile'
EOF

# Build Host Tools
meson setup build-host --prefix=$HOME/mesa-host --native-file rust-native.ini \
  -Dgallium-drivers= -Dvulkan-drivers= -Dplatforms= -Dglx=disabled \
  -Dtools=panfrost \
  -Dmesa-clc=enabled -Dinstall-mesa-clc=true \
  -Dprecomp-compiler=enabled -Dinstall-precomp-compiler=true
ninja -C build-host install

# Build for arm64
meson setup build-arm64 \
  --cross-file $BR/host/etc/meson/cross-compilation.conf \
  --cross-file rust-aarch64.ini \
  --native-file rust-native.ini --native-file host-tools.ini \
  --prefix=/usr --buildtype=debugoptimized \
  -Dgallium-drivers=panfrost -Dvulkan-drivers=panfrost \
  -Dplatforms= -Dglx=disabled -Degl=enabled -Dgbm=enabled \
  -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system
ninja -C build-arm64
```

Deploy:

```
DESTDIR=/tmp/mesa-out ninja -C build-arm64 install
rsync -av /tmp/mesa-out/usr/ root@10.0.0.2:/usr/
```

After the first build, we can only run:

```
source env.sh
ninja -C build-host install
ninja -C build-arm64
rm -rf /tmp/mesa-out && DESTDIR=/tmp/mesa-out ninja -C build-arm64 install
rsync -av /tmp/mesa-out/usr/ root@10.0.0.2:/usr/
```
