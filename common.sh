provider=sec-camera-provider
payloads='libcam.hal3a.v3.so libmtkcam_metastore.so libmtkcam_hwnode.so libmtkcam_3rdparty.mtk.so libmtkcam_pipelinepolicy.so'

file_sha() {
    /system/bin/sha256sum "$1" | /system/bin/cut -d ' ' -f 1
}

match_device() {
    [ "$(/system/bin/getprop ro.product.model)" = SM-M536B ] &&
        [ "$(/system/bin/getprop ro.build.PDA)" = M536BXXSFGZE2 ] &&
        [ "$(/system/bin/getprop ro.csc.sales_code)" = ZTO ] &&
        [ "$(/system/bin/getprop vendor.camera.unihal.enable)" = true ] &&
        [ "$(file_sha /vendor/lib64/hw/camera.unihal.default.so)" = b14828913b079a1a8065253a53e13b449b6f57728f2fdd01f1252a4edee6dfc8 ] &&
        [ "$(/system/bin/getenforce)" = Enforcing ] &&
        [ "$(file_sha /vendor/lib64/libmtkcam_metadata.so)" = 5b137d40ae6c2f9c9bd0ec07ef5d2f8a817355a4f2ded111c0899d8e7c7223a7 ]
}

target_stock() {
    case "$1" in
        libcam.hal3a.v3.so) printf '%s\n' d35bafb8c6fcf61ddb10554e91694b7cfcbc42adac6a9e88a1afe6c9843494af ;;
        libmtkcam_metastore.so) printf '%s\n' 52913e8ba9e59449f374fa19c042bd044a1f22fbaa7dcb98a54f3766f94678f1 ;;
        libmtkcam_hwnode.so) printf '%s\n' c9c3446cbfd8afd80a56913aeb601a753723d86ecccfc26016ffe3fb50fa461f ;;
        libmtkcam_3rdparty.mtk.so) printf '%s\n' 08928f3cb54261d850f3dd814c71d2ad05d4143c379847464a6b46b9907596fe ;;
        libmtkcam_pipelinepolicy.so) printf '%s\n' ac99be2f9660c79e359e94ec29f63caf7317ecb39a0f5402ee9d5a52d0d0ad20 ;;
    esac
}

target_patch() {
    case "$1" in
        libcam.hal3a.v3.so) printf '%s\n' 71eefe64b3fd67d93d9eadf0032b65c653eca135b7e59f0630249b13ba86482b ;;
        libmtkcam_metastore.so) printf '%s\n' ef17e50dd3153383462e8bc190d5d6ac98ad848606b6580e5daf364cf0992815 ;;
        libmtkcam_hwnode.so) printf '%s\n' 4db95c5ba3fca264555c9a38f25ebe52b11e954542eeaace069572c3905a0aea ;;
        libmtkcam_3rdparty.mtk.so) printf '%s\n' eaeae3a0c12c707561e767b4c49798d2f37a3b17acf8b164f37236668a0c7dd3 ;;
        libmtkcam_pipelinepolicy.so) printf '%s\n' 66b18966a1694b15de37771c8ddec7c4defde57585a5f17d5e7549c122b4c463 ;;
    esac
}

global_namespace() {
    [ "$(/system/bin/readlink /proc/1/ns/mnt)" = "$(/system/bin/readlink /proc/self/ns/mnt)" ]
}

is_mounted() {
    /system/bin/awk -v file="/vendor/lib64/$1" '$5==file {found=1} END {exit !found}' /proc/self/mountinfo
}

duplicate_module_path() {
    for properties in "$1"/*/module.prop; do
        [ -f "$properties" ] || continue
        dir=${properties%/module.prop}
        [ "$properties" != "$1/m53-camera-unlocker/module.prop" ] || continue
        if /system/bin/grep -qx 'id=m53-camera-unlocker' "$properties"; then
            printf '%s\n' "$dir"
            return 0
        fi
        if /system/bin/grep -qx 'id=m53-camera2-full-primary' "$properties" &&
            [ ! -e "$dir/disable" ] && [ ! -e "$dir/remove" ]; then
            printf '%s\n' "$dir"
            return 0
        fi
    done
    return 1
}

verify_files() {
    [ "$(file_sha "$MODDIR/files/aux-policy.jar")" = 1c131117638f6b17d23e30f094188bca1e3e9881aa969f875ecc2678d5ce8942 ] ||
        return 1
    for name in $payloads; do
        current=$(file_sha "/vendor/lib64/$name")
        [ "$(file_sha "$MODDIR/files/$name")" = "$(target_patch "$name")" ] || return 1
        [ "$current" = "$(target_stock "$name")" ] && continue
        [ "${1:-}" = install ] || return 1
        case "$name:$current" in
            libcam.hal3a.v3.so:5c43f4e1eecca2afce720324c50b491ca947ba5180ebb5e5335540ebbb6bf68c) ;;
            libmtkcam_metastore.so:188f7e94b77e1ce12df37a505e23c427a3a48aca0e84ae60145bf24d026c4b4f) ;;
            libmtkcam_metastore.so:31d17590a57b38866a7192db3b1c71985306ba47e7928a28555fa3d0e1679f69) ;;
            libmtkcam_metastore.so:4295fc105dd83b6c3ab8f5df14e28e088c955e2bd660035c436d96be17932372) ;;
            libmtkcam_metastore.so:7e3919dc1de6f0a0907903238d192973f47dafdc2845dfa0f1e5273c032f5788) ;;
            libmtkcam_metastore.so:f5b1c5c6070038136b9255e61e48409959f88c8249c0a2b879082fa2bcd3877a) ;;
            libmtkcam_metastore.so:dc159a46a9573e02ece43f1fa8be32332fb95c30cb2f1c6c537525100a755bc7) ;;
            libmtkcam_metastore.so:3fb7a2a47ddf2ed3351cc8aa5e211aa8445299ac2e145924c38fb1a6571ef3ce) ;;
            *) [ "$current" = "$(target_patch "$name")" ] || return 1 ;;
        esac
    done
}

aux_policy() {
    if [ "$1" = restore ] && [ ! -e "$MODDIR/.aux-policy" ]; then
        return 0
    fi
    CLASSPATH="$MODDIR/files/aux-policy.jar" /system/bin/app_process \
        /system/bin AuxCameraPolicy "$1" "$MODDIR"
}

wait_provider() {
    attempt=0
    while [ "$attempt" -lt 20 ]; do
        [ "$(/system/bin/getprop "init.svc.$provider")" != "$1" ] || return 0
        attempt=$((attempt+1))
        /system/bin/sleep 1
    done
    return 1
}

camera_idle() {
    /system/bin/dumpsys -t 6 media.camera | /system/bin/awk '
        /^Active Camera Clients:/ {getline; idle=($0 ~ /^[[:space:]]*\[[[:space:]]*\]$/)}
        END {exit !idle}
    '
}

camera_profiles_active() {
    /system/bin/dumpsys -t 6 media.camera | /system/bin/awk '
        /^Number of normal camera devices:/ {normal=$NF}
        /^[[:space:]]*==/ {
            camera=""
            if ($0 ~ /\/(0|1|2|50|52|54) \(v[0-9.]+\) static information:/) {
                camera=$0
                sub(/^.*\//, "", camera)
                sub(/ .*/, "", camera)
            }
        }
        camera!="" && $1=="android.info.supportedHardwareLevel" {
            getline
            l3[camera]=($0 ~ /\[(3|LEVEL_3)[[:space:]]*\]/)
        }
        camera!="" && $1=="android.request.availableCapabilities" {
            getline
            raw[camera]=($0 ~ /[[:space:]]RAW([[:space:]]|\])/)
            reproc[camera]=($0 ~ /[[:space:]]YUV_REPROCESSING([[:space:]]|\])/)
        }
        END {
            ok = (normal >= 3)
            ids[1]="0"; ids[2]="1"; ids[3]="2"; ids[4]="50"; ids[5]="52"; ids[6]="54"
            for (i = 1; i <= 6; i++) {
                c = ids[i]
                if (!l3[c] || !raw[c] || !reproc[c]) ok = 0
            }
            exit !ok
        }
    '
}

file_mount_id() (
    exec 9<"$1"
    /system/bin/awk '$1 == "mnt_id:" { print $2; exit }' < /proc/self/fdinfo/9
)

owned_mount_id() {
    # fdinfo identifies the visible mount even when several binds share a target.
    # Status 2 means our source is mounted underneath another layer.
    source_path="$MODDIR/files/$1"
    target_path="/vendor/lib64/$1"
    source_id=$(file_mount_id "$source_path") || return 1
    target_id=$(file_mount_id "$target_path") || return 1
    [ -n "$source_id" ] && [ -n "$target_id" ] || return 1
    /system/bin/awk -v sid="$source_id" -v tid="$target_id" \
        -v source="$source_path" -v target="$target_path" '
        $1 == sid {
            prefix = ($5 == "/" ? "/" : $5 "/")
            if (index(source, prefix) == 1) {
                root = ($4 == "/" ? "/" : $4 "/") substr(source, length(prefix) + 1)
                device = $3
            }
        }
        $5 == target {
            mounts[$3, $4] = 1
            if ($1 == tid) { target_root = $4; target_device = $3 }
        }
        END {
            if (root == "" || !mounts[device, root]) exit 1
            if (root != target_root || device != target_device) exit 2
            print tid
        }
    ' /proc/self/mountinfo
}

start_provider() {
    /system/bin/setprop ctl.start "$provider" && wait_provider running
}

restore_original() {
    restart_requested=${1:-0}
    restored=0
    /system/bin/setprop vendor.debug.camera.hal3.eis30 0 || true
    frame_mount=$(owned_mount_id libcam.hal3a.v3.so) || {
        [ "$?" -ne 2 ] || restored=1
        frame_mount=
    }
    metastore_mount=$(owned_mount_id libmtkcam_metastore.so) || {
        [ "$?" -ne 2 ] || restored=1
        metastore_mount=
    }
    hwnode_mount=$(owned_mount_id libmtkcam_hwnode.so) || {
        [ "$?" -ne 2 ] || restored=1
        hwnode_mount=
    }
    thirdparty_mount=$(owned_mount_id libmtkcam_3rdparty.mtk.so) || {
        [ "$?" -ne 2 ] || restored=1
        thirdparty_mount=
    }
    pipelinepolicy_mount=$(owned_mount_id libmtkcam_pipelinepolicy.so) || {
        [ "$?" -ne 2 ] || restored=1
        pipelinepolicy_mount=
    }
    if [ -z "$frame_mount$metastore_mount$hwnode_mount$thirdparty_mount$pipelinepolicy_mount" ]; then
        [ "$restart_requested" = 0 ] || start_provider || return 1
        [ "$restored" -eq 0 ]
        return $?
    fi

    if ! /system/bin/setprop ctl.stop "$provider" || ! wait_provider stopped; then
        start_provider
        return 1
    fi
    for library in $payloads; do
        case "$library" in
            libcam.hal3a.v3.so) expected_mount=$frame_mount ;;
            libmtkcam_metastore.so) expected_mount=$metastore_mount ;;
            libmtkcam_hwnode.so) expected_mount=$hwnode_mount ;;
            libmtkcam_3rdparty.mtk.so) expected_mount=$thirdparty_mount ;;
            libmtkcam_pipelinepolicy.so) expected_mount=$pipelinepolicy_mount ;;
        esac
        [ -n "$expected_mount" ] || continue
        if [ "$(owned_mount_id "$library")" != "$expected_mount" ] ||
            ! /system/bin/umount "/vendor/lib64/$library"; then
            restored=1
        fi
    done
    start_provider || return 1
    [ "$restored" -eq 0 ]
}
