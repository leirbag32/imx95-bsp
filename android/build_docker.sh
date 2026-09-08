#!/bin/bash

docker build -t aosp --build-arg USER_UID="$(id -u)" --build-arg USER_GID="$(id -g)"
