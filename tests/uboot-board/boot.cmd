# Network boot script of the test board. @UPDATE@ is y or n, @DUMP@ the path of the upload.
echo "Network boot script"
setenv imageaddr 0x10000000
setenv checkaddr 0x12000000
setenv envaddr 0x13000000
setenv dumpaddr 0x14000000

if tftpboot ${imageaddr} device1/image.bin && setenv imagesize 0x${filesize} && tftpboot ${progaddr} device1/program.img && setenv programsize 0x${filesize}; then
    echo "Download finished"
else
    echo "ERROR: download failed"
    exit 1
fi

if test "@UPDATE@" = "y"; then
    setenv needreset n
    sf probe 0 0 0 || exit 1
    if sf read ${checkaddr} ${imageoff} ${imagesize} && cmp.b ${imageaddr} ${checkaddr} ${imagesize} && sf read ${checkaddr} ${progoff} ${programsize} && cmp.b ${progaddr} ${checkaddr} ${programsize}; then
        echo "Flash is current, skipping"
    else
        sf erase ${imageoff} ${imagepart} && sf write ${imageaddr} ${imageoff} ${imagesize} && sf erase ${progoff} ${progpart} && sf write ${progaddr} ${progoff} ${programsize} && setenv needreset y || exit 1
    fi
    tftpboot ${envaddr} device1/update.env || exit 1
    setexpr.l newcrc *${envaddr}
    if test "${newcrc}" = "${appliedcrc}"; then
        echo "Environment is current, skipping"
    else
        # Without -d the variables of the file are merged, so the unit keeps its own.
        env import -c ${envaddr} 0x20000 && setenv appliedcrc ${newcrc} && saveenv && saveenv && setenv needreset y || exit 1
    fi
    if test "${needreset}" = "y"; then
        echo "Flash updated, resetting"
        reset
    fi
fi

if env export -t ${dumpaddr} ipaddr ethaddr && tftpput ${dumpaddr} ${filesize} @DUMP@_${ipaddr}.txt; then
    echo "Dump uploaded"
else
    echo "WARNING: dump upload failed"
fi

source ${progaddr}
