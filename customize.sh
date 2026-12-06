MODDIR=$MODPATH
. "$MODDIR/common.sh"

[ "${KSU:-}" = true ] || abort "Instale com KernelSU."
if duplicate=$(duplicate_module_path /data/adb/modules); then
    abort "ID Camera2 duplicado em $duplicate. Guarde a cópia fora de /data/adb/modules."
fi
match_device || abort "Este módulo exige SM-M536B ZTO, M536BXXSFGZE2, UniHAL ativa e SELinux Enforcing."
verify_files install || abort "Os hashes das bibliotecas originais ou do módulo divergiram."

set_perm "$MODDIR/service.sh" 0 0 0755
set_perm "$MODDIR/uninstall.sh" 0 0 0755
set_perm "$MODDIR/files/aux-policy.jar" 0 0 0444
ui_print "Compatibilidade confirmada. LEVEL_3 (FULL + RAW + YUV_REPROCESSING) nos IDs 0, 1, 2, 50, 52 e 54. Mapa RAW no ID lógico 23."
