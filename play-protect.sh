#!/bin/bash
# Play 保护机制开关, 供 install-apk.sh / install-apk-all.sh source 使用.
# 只用 shell 权限写 settings, 不 adb root.
#
# 状态模型:
#   1. 安装前: 记录 package_verifier_enable / verifier_verify_adb_installs 原值
#   2. 安装期间: 两个值临时置 0
#   3. 全部安装结束(正常结束/失败/Ctrl-C 都会触发): 恢复原值(null 用 delete 还原),
#      打印前后值做核对
#
# 用法:
#   . "$SCRIPT_DIR/play-protect.sh"
#   pp_install_traps          # 注册退出时自动恢复
#   disable_play_protect      # 安装前调用
#
# 想故意保持关闭(安装后不恢复): KEEP_PLAY_PROTECT_OFF=1 跑脚本

PP_ORIG_ENABLE=""
PP_ORIG_ADB=""
PP_SAVED=0

pp_get(){
    adb -s "$connect_device" shell settings get global "$1" 2>/dev/null | tr -d '\r'
}

pp_put0(){
    adb -s "$connect_device" shell settings put global "$1" 0 >/dev/null 2>&1
}

# 安装前调用: 快照原值 -> 临时关闭 -> 打印当前值
disable_play_protect(){
    if [ "$PP_SAVED" != "1" ]; then
        PP_ORIG_ENABLE=$(pp_get package_verifier_enable)
        PP_ORIG_ADB=$(pp_get verifier_verify_adb_installs)
        PP_SAVED=1
        echo "[设备状态] 安装前: package_verifier_enable=$PP_ORIG_ENABLE, verifier_verify_adb_installs=$PP_ORIG_ADB"
    fi

    echo "=> 临时关闭 Play 保护机制对 adb 安装的校验 ..."
    pp_put0 package_verifier_enable
    pp_put0 verifier_verify_adb_installs

    if [ "$(pp_get verifier_verify_adb_installs)" != "0" ]; then
        echo "⚠️ shell 写入未生效, 继续安装; 若仍弹窗, 需手动处理该设备"
    fi

    echo "   当前: package_verifier_enable=$(pp_get package_verifier_enable), verifier_verify_adb_installs=$(pp_get verifier_verify_adb_installs)"
}

# 脚本退出时自动调用(EXIT/INT/TERM): 恢复安装前的状态
restore_play_protect(){
    [ "$PP_SAVED" == "1" ] || return 0
    [ -n "$connect_device" ] || return 0

    if [ "$KEEP_PLAY_PROTECT_OFF" == "1" ]; then
        echo "=> KEEP_PLAY_PROTECT_OFF=1, 保持关闭状态, 不恢复"
        return 0
    fi

    echo "=> 恢复安装前的设置 ..."
    if [ -z "$PP_ORIG_ENABLE" ] || [ "$PP_ORIG_ENABLE" == "null" ]; then
        adb -s "$connect_device" shell settings delete global package_verifier_enable >/dev/null 2>&1
    else
        adb -s "$connect_device" shell settings put global package_verifier_enable "$PP_ORIG_ENABLE" >/dev/null 2>&1
    fi
    if [ -z "$PP_ORIG_ADB" ] || [ "$PP_ORIG_ADB" == "null" ]; then
        adb -s "$connect_device" shell settings delete global verifier_verify_adb_installs >/dev/null 2>&1
    else
        adb -s "$connect_device" shell settings put global verifier_verify_adb_installs "$PP_ORIG_ADB" >/dev/null 2>&1
    fi

    now_enable=$(pp_get package_verifier_enable)
    now_adb=$(pp_get verifier_verify_adb_installs)
    echo "[设备状态] 安装后: package_verifier_enable=$now_enable, verifier_verify_adb_installs=$now_adb"
    if [ "$now_enable" == "$PP_ORIG_ENABLE" ] && [ "$now_adb" == "$PP_ORIG_ADB" ]; then
        echo "   ✔ 与安装前一致"
    else
        echo "   ✘ 与安装前不一致: 安装前=$PP_ORIG_ENABLE/$PP_ORIG_ADB"
    fi
}

# 手动打开 Play 保护机制(两个值都恢复为开启)
enable_play_protect(){
    adb -s "$connect_device" shell settings put global package_verifier_enable 1 >/dev/null 2>&1
    adb -s "$connect_device" shell settings put global verifier_verify_adb_installs 1 >/dev/null 2>&1
    echo "=> Play 保护机制已开启: $(pp_get package_verifier_enable) / $(pp_get verifier_verify_adb_installs)"
}

# 无论正常结束、报错、Ctrl-C 都会执行 restore
pp_install_traps(){
    trap restore_play_protect EXIT
    trap 'echo "检测到 SIGINT, 退出脚本"; exit 0' INT TERM
}
