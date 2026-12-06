#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/common.sh"

if ! global_namespace; then
    [ "${1:-}" != global ] || exit 1
    exec /system/bin/nsenter -t 1 -m -- /system/bin/sh "$0" global
fi

umask 077
exec >>"$MODDIR/last-boot.log" 2>&1
/system/bin/date
[ ! -e "$MODDIR/disable" ] && [ ! -e "$MODDIR/remove" ] || exit 0
if duplicate=$(duplicate_module_path "${MODDIR%/*}"); then
    echo "ID Camera2 duplicado em $duplicate. Guarde a cópia fora do diretório de módulos."
    exit 1
fi
match_device && verify_files || { echo "Firmware ou bibliotecas incompatíveis."; exit 1; }
for name in $payloads; do
    if is_mounted "$name"; then
        echo "Já existe uma montagem específica para $name."
        exit 1
    fi
done

attempts=60
while [ "$(/system/bin/getprop sys.boot_completed)" != 1 ] && [ "$attempts" -gt 0 ]; do
    attempts=$((attempts-1))
    /system/bin/sleep 1
done
[ "$attempts" -gt 0 ] && wait_provider running ||
    { echo "Provedor indisponível. Montagem adiada."; exit 1; }

attempts=15
until camera_idle; do
    [ ! -e "$MODDIR/disable" ] && [ ! -e "$MODDIR/remove" ] || exit 0
    attempts=$((attempts-1))
    [ "$attempts" -gt 0 ] || { echo "Câmera ocupada. Montagem adiada."; exit 1; }
    /system/bin/sleep 2
done
[ ! -e "$MODDIR/disable" ] && [ ! -e "$MODDIR/remove" ] || exit 0

for name in $payloads; do
    src="$MODDIR/files/$name"
    /system/bin/chown 0:0 "$src" &&
        /system/bin/chmod 0644 "$src" &&
        /system/bin/chcon u:object_r:vendor_file:s0 "$src" || exit 1
done

/system/bin/chown 0:0 "$MODDIR/files/aux-policy.jar" &&
    /system/bin/chmod 0444 "$MODDIR/files/aux-policy.jar" || exit 1

complete=0
restart_requested=0
rollback_on_failure() {
    if [ "$complete" -ne 1 ]; then
        echo "Perfil v2.1.0 indisponível. Restaurando a configuração original."
        aux_policy restore || echo "Restauração da política Samsung incompleta."
        restore_original "$restart_requested" || echo "Restauração incompleta. Confira o provedor e as montagens."
    fi
}
trap rollback_on_failure EXIT
trap 'exit 1' HUP INT TERM

/system/bin/setprop ctl.stop "$provider" || exit 1
restart_requested=1
wait_provider stopped || exit 1
for name in $payloads; do
    dest="/vendor/lib64/$name"
    /system/bin/mount -o bind "$MODDIR/files/$name" "$dest" &&
        owned_mount_id "$name" >/dev/null &&
        [ "$(file_sha "$dest")" = "$(target_patch "$name")" ] || exit 1
done
/system/bin/setprop vendor.debug.camera.hal3.eis30 1 || true
start_provider || exit 1
restart_requested=0

attempts=24
while [ "$attempts" -gt 0 ]; do
    if camera_profiles_active && match_device; then
        complete=1
        echo "M53 Camera Unlocker v2.1.0 ativo: LEVEL_3 nas 6 lentes + Remosaic 108MP/32MP + RAW10 + Longa Exposicao + ISO 6400 + Zoom 10x + Frontal 4K + EIS 3.0."
        attempts=15
        while [ "$attempts" -gt 0 ]; do
            aux_policy apply && exit 0
            attempts=$((attempts-1))
            [ "$attempts" -eq 0 ] || /system/bin/sleep 2
        done
        echo "Aviso: política auxiliar não aplicada nesta inicialização; v2.1.0 mantido em todas as 6 lentes."
        exit 0
    fi
    attempts=$((attempts-1))
    /system/bin/sleep 1
done
exit 1
