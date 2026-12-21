#!/bin/bash
#install

# 定义APK所在目录
APK_DIR="/Users/nreal/person-data/apk/preinstalled-apk/"

catch_ctrl_c(){
    trap "echo '检测到 SIGINT, 退出脚本'; exit 0" SIGINT
}

func_device(){
    devices_result="$(adb  devices)"

    echo "---$devices_result"
    # 通过空格分割字符串
    array=(${devices_result// /})

    length=${#array[*]}
    # 长度大于2表示已经连接有设备，获取第一个设备就行
    if [ $length -gt 2 ]
    then
        connect_device=${array[1]}
        echo "connect_device  $connect_device \n"   
        
    else
        echo "no devices connected"
    fi
}
func_device

# Play 保护机制(Play 商店 Finsky VerifyApps)会对 adb 安装做校验,
# 判定 response=3 时弹"已屏蔽不安全的应用", 弹窗只有"知道了", 安装必失败.
# 开关逻辑放在 play-protect.sh: 安装前关闭, 脚本退出时自动恢复原值.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/play-protect.sh"
pp_install_traps

# 检查目录是否存在
if [ ! -d "$APK_DIR" ]; then
    echo "错误：目录 $APK_DIR 不存在！"
    exit 1
fi

# 获取所有APK文件
APK_FILES=("$APK_DIR"/*.apk)

# 检查是否有APK文件
if [ ${#APK_FILES[@]} -eq 0 ]; then
    echo "错误：在 $APK_DIR 目录下未找到APK文件！"
    exit 1
fi

# 统计APK数量
APK_COUNT=${#APK_FILES[@]}
echo "找到 $APK_COUNT 个APK文件"

# 安装结果统计, 单个失败不再中断整批
SUCCESS_APKS=()
FAILED_APKS=()
SKIPPED_APKS=()

disable_play_protect

# 遍历并安装每个APK
for ((i=0; i<$APK_COUNT; i++)); do
    apk="${APK_FILES[$i]}"
    
    # 检查文件是否存在（避免通配符未匹配到文件时的问题）
    if [ ! -f "$apk" ]; then
        continue
    fi
    
    echo "[$((i+1))/$APK_COUNT] 正在安装: $(basename "$apk")"
    
     # 获取APK包名
    package_name=$(aapt dump badging "$apk" | grep -o "package: name='[^']*'")
    echo "--->  $package_name" 
    package_name="${package_name#*\'}"  # 去除前缀直到第一个单引号
    package_name="${package_name%\'*}"  # 去除后缀从最后一个单引号开始
    echo "$package_name" 
    
    if [ -z "$package_name" ]; then
        echo "⚠️ 无法获取包名，跳过安装: $(basename "$apk")"
        SKIPPED_APKS+=("$(basename "$apk") (无法获取包名)")
        continue
    fi

    # 检查应用是否已安装: 精确匹配包名, 避免子串误判
    if adb -s "$connect_device" shell pm list packages 2>/dev/null | sed 's/^package://' | grep -qx "$package_name"; then
        echo "[$((i+1))/$APK_COUNT] ⚠️ 已安装: $package_name - $(basename "$apk")"
        SKIPPED_APKS+=("$(basename "$apk") (已安装)")
        continue
    fi

    # 执行ADB安装; 被 Play 保护机制拦下时, 关校验 + 杀掉 Play 商店再重试一次
    install_output=$(adb -s "$connect_device" install -g -r -t -d "$apk" 2>&1)
    if ! echo "$install_output" | grep -q "Success"; then
        echo "⚠️ 首次安装失败: $(echo "$install_output" | tail -1)"
        disable_play_protect
        adb -s "$connect_device" shell am force-stop com.android.vending >/dev/null 2>&1
        install_output=$(adb -s "$connect_device" install -g -r -t -d "$apk" 2>&1)
    fi

    if echo "$install_output" | grep -q "Success"; then
        echo "[$((i+1))/$APK_COUNT] ✅ 安装成功: $(basename "$apk")"
        SUCCESS_APKS+=("$(basename "$apk")")
    else
        echo "[$((i+1))/$APK_COUNT] ❌ 安装失败: $(basename "$apk")"
        echo "   原因: $(echo "$install_output" | tail -1)"
        FAILED_APKS+=("$(basename "$apk")")
    fi

    echo ""  # 空行分隔每次安装
done

echo "===== 安装汇总 ====="
echo "✅ 成功: ${#SUCCESS_APKS[@]} 个"
echo "⚠️ 跳过: ${#SKIPPED_APKS[@]} 个"
echo "❌ 失败: ${#FAILED_APKS[@]} 个"
if [ ${#FAILED_APKS[@]} -gt 0 ]; then
    echo "失败列表:"
    for name in "${FAILED_APKS[@]}"; do
        echo "  - $name"
    done
    echo "其余APK已处理完成！"
    exit 1
fi

echo "✅ 所有APK安装完成！"





