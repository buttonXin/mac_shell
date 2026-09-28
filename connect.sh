#!/bin/bash


echo "-----start connect-----"
adb devices


timeout() {
  perl -e 'alarm shift @ARGV; exec @ARGV' "$@"
}

# 取电脑本机所有网卡的 IP, 只在连不上时用来排查.
# 注意: 连上没有外网的 WiFi 时没有默认路由, 走 route 会查不到, 所以直接遍历网卡.
get_local_ips() {
    local i ip out=""
    for i in $(ifconfig -l); do
        ip=$(ipconfig getifaddr "$i" 2>/dev/null)
        [ -n "$ip" ] && out="$out $i=$ip"
    done
    echo "${out# }"
}

local_ip=$(get_local_ips)


# 选择操作目标: 优先用 USB 设备; 没有数据线时用已经连上的网络设备,
# 这样拔掉数据线之后脚本还能跑(否则 adb -d 会直接报 no devices found)
usb_serial=$(adb devices | awk '$2=="device" && $1 !~ /:/{print $1; exit}')
net_serial=$(adb devices | awk '$2=="device" && $1 ~ /:/{print $1; exit}')

if [ -n "$usb_serial" ]; then
    ADB_DEV=(-d)
    WIRELESS_ONLY=0
elif [ -n "$net_serial" ]; then
    ADB_DEV=(-s "$net_serial")
    WIRELESS_ONLY=1
    echo "没有数据线, 使用已连接的网络设备: $net_serial"
else
    echo "没有找到设备: 请插上数据线(首次需要), 或者先手动 adb connect <手机IP>:5555"
    exit 1
fi


func(){
    # adb -d tcpip 5555
    adb disconnect
}

# 纯无线模式下不要 disconnect: 那样会把唯一可用的连接断掉, 之后也没法再去查手机 IP
if [ "$WIRELESS_ONLY" -eq 0 ]; then
    echo "wait connect "

    #  这里需要sleep 4秒, 时间太短, func里的方法执行时,会导致下面的链接失败.
    func & sleep 3

    adb "${ADB_DEV[@]}" tcpip 5555
fi

# tcpip 会重启手机上的 adbd, 期间 USB 设备会短暂消失(实测 0.08 秒到数秒不等),
# 原来固定 sleep 2 撞上慢的那次就会 "no devices found", 改成轮询等设备真的回来.
# ip="$(adb -d shell "ifconfig wlan0 | grep 192.168  | cut -c9- |
#  xargs -n1 | grep addr | xargs -n 1 echo | tr 'addr:' ' '")"
#ip=$(adb -d shell ifconfig wlan0 | awk '/inet addr/{print substr($2,6)}')

ifconfig_raw=""
for _ in $(seq 1 20); do
    ifconfig_raw=$(adb "${ADB_DEV[@]}" shell ifconfig 2>/dev/null)
    [ -n "$ifconfig_raw" ] && break
    sleep 0.5
done

echo "$ifconfig_raw"

ip_str=$(echo "$ifconfig_raw" | awk '/inet addr/{print substr($2,6)}')

echo "current devices all ip = $ip_str"

echo

# 使用正则表达式提取IP地址并存储到数组中
ips=($(echo "$ip_str" | grep -E -o "([0-9]{1,3}\.){3}[0-9]{1,3}"))


# 逐个探测手机 IP 能不能 ping 通.
# 不能只比 /24 网段: 有些路由器给 2.4G/5G 分的是不同网段, 但网关互通, 照样能连.
targets=()
unreachable=()
for ip in "${ips[@]}"; do
    if [[ "$ip" == *.0.1* ]]; then
        echo "Skipping even number: $ip"
        continue
    fi

    if ping -c 1 -t 1 "$ip" >/dev/null 2>&1; then
        echo "ping 通: $ip"
        targets+=("$ip")
    else
        echo "ping 不通: $ip"
        unreachable+=("$ip")
    fi
done

# 一个都 ping 不通时, 提前提示大概率是网络不对; 但仍然兜底尝试连接
# (有些网络会拦 ICMP, ping 不通不代表连不上)
if [ ${#targets[@]} -eq 0 ] && [ ${#unreachable[@]} -gt 0 ]; then
    echo "======================================================"
    echo "  提示: 电脑 ping 不通手机, 大概率不在同一个局域网"
    echo "  电脑 IP : ${local_ip:-没找到本机 IP}"
    echo "  手机 IP : ${unreachable[*]}"
    echo ""
    echo "  请检查:"
    echo "    1. 手机和电脑连的是不是同一个 WiFi (2.4G 和 5G 可能是两个网段)"
    echo "    2. 手机是否连着热点/VPN, 或者只开了移动数据"
    echo "    3. 路由器是否开启了 AP 隔离"
    echo ""
    echo "  下面仍然会尝试连接一次"
    echo "======================================================"
    targets=("${unreachable[@]}")
fi

# 一个 IP 都没取到: 设备掉线了, 或者 shell 命令失败
if [ ${#ips[@]} -eq 0 ]; then
    echo "没有读到手机 IP, 设备可能已经掉线, 请重新执行本脚本"
    adb devices
    exit 1
fi

for ip in "${targets[@]}"; do
    echo "current ip =$ip , start connect"

    # perl alarm 触发后进程被 SIGALRM 杀死, 返回 142 而不是 124;
    # 2>/dev/null 用来屏蔽 bash 打印的 "Alarm clock" 报错
    timeout 3 adb connect $ip:5555 2>/dev/null
    if [ $? -eq 142 ]; then
        echo "connect timeout, skipped"
    fi
    echo
done

#  上面未连接的情况下 再次使用这个方式进行连接
IP_ADDRESS=$(adb "${ADB_DEV[@]}" shell ip addr show wlan0 | grep "inet " | awk '{print $2}' | cut -d/ -f1)
echo "The device IP address is: $IP_ADDRESS"

if [ -n "$IP_ADDRESS" ]; then
    timeout 5 adb connect $IP_ADDRESS:5555 2>/dev/null
fi


adb devices

echo "如果都没有连接成功,请查看手机与电脑是否在同一网关里"
