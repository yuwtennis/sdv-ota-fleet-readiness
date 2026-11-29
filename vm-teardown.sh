#!/usr/bin/bash

HOST_NAME=vehicle

virsh destroy $HOST_NAME
virsh undefine $HOST_NAME --nvram --remove-all-storage