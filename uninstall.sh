#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/common.sh"

if ! global_namespace; then
    [ "${1:-}" != global ] || exit 1
    exec /system/bin/nsenter -t 1 -m -- /system/bin/sh "$0" global
fi
status=0
aux_policy restore || status=1
restore_original || status=1
exit "$status"
