```
mkdir -p ~/zephyrproject/
python3 -m venv ~/zephyrproject/.venv && source ~/zephyrproject/.venv/bin/activate
pip install west
west init ~/zephyrproject && cd ~/zephyrproject
west update
west zephyr-export
pip install -r zephyr/scripts/requirements.txt
west sdk install                      # Zephyr SDK (toolchains)

west build -p -b imx95_evk_15x15/mimx9596/a55 zephyr/samples/hello_world
```

See zephyr.uuu to flash the .bin, we can pack it for M7 too but it will need to be part of the flash.bin

