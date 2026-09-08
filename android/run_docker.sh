#!/bin/bash

docker run -it --rm --hostname aosp -v /mnt/aosp/:/aosp -v ~/.ccache:/ccache/ -v /opt/:/opt/ aosp /bin/bash
