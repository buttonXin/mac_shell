#!/bin/bash


has_device=false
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
		current_brand_info=$(adb -s "$connect_device" shell getprop |egrep "(ro.product.name|ro.product.model|ro.product.brand|ro.boot.hardware]|market|ro.soc.model|ro.system.build.type)")
		psn=$(adb -s "$connect_device" shell settings get system xreal_psn)
		echo "\n设备信息:\n${current_brand_info}"
		echo "psn=${psn}"
		echo "\n当前连接的 device: $connect_device \n"	
		
		has_device=true
	else
		connect_device=""
		echo "请先连接设备"
		has_device=false
	fi
	current_time=$(date "+%Y-%m-%d %H:%M:%S")
	echo "Current time: $current_time"
}
func_device


func_help_desc(){
	echo """
	请输入\n
	0/h 	:再次查看说明;
	16	:查看应用的so是否是16kb;拖入apk后, 会显示 2**12 和2**14
	a 	:执行 apk-parse.sh 脚本, 打开解析apk的应用
	am 	:adb启动应用的说明,启动到指定的display;
	c 	:执行 connect.sh 脚本, 读取ifconfig连接设备
	connect	:执行 adb connect的操作
	clear	:执行 clear操作
	-c 	:执行 adb logcat -c 
	d 	:查看所有 display 的id; scrcpy --list-display ; scrcpy --display 476 显示对应的屏幕id
	-d	:执行 disconnect
	dglass	:删除当前设备上的MyGlasses应用
	getlog	:获取眼镜内的log文件
	getmirror	:获取当前BP的镜像模式.adb shell getprop persist.sys.mirror_enable
	setmirror	:修改BP的镜像模式.adb shell setprop persist.sys.mirror_enable 1-镜像模式, 0-空间模式
	i 	:执行 install-apk.sh 脚本, 安装apk
	iall	:执行安装一堆apk
	shell	:执行 adb shell 脚本 如 input text/keyevent  ....
	l 	:执行 laogao_logcat.sh 脚本,读取设备里的logcat并生成文件
	log	:执行adb logcat | grep -E 'keyword1|keyword2'
	n 	:打开一个新的 Terminal 窗口
	ncm	:打开眼镜的ncm网卡
	o or open 	: 打开当前文件所在的文件夹
	p 	:新开窗口执行 getprop
	pilot	:单独升级pilot, 拖入文件即可.
	pid	:获取当前包名的所有进程号
	r 	:执行 readLog.sh 脚本, 读取Log文件并进行过滤;
	s 	:执行 scrcpy 脚本,并且可以选择不同的id
	sdkjson	:将sdk的trace日志push到传入包名的files目录下,传入null则默认到myGlasses的应用中
	sdkjsonr:删除传入包名files下的trace文件
	soc	:单独升级soc, 拖入文件即可.	
	top	:执行 adb shell top 在新的窗口.
	v	:version 输入包名查看当前应用的versionCode和versionName
	wm	:wm size 1920x1080 修改display分辨率, adb shell wm reset -d 158 恢复. 修改其他display:adb shell wm size 3840x1200 -d 158 
	"""
}
# 已过时	sid	:执行 scrcpy 脚本 需要传入display对应的id , 不输入回车默认为0

func_help_desc

mac_check_xreal_glasses(){
	return 0
	# USB_DEVICES=$(system_profiler SPUSBDataType | grep "Vendor ID")

	# if echo "$USB_DEVICES" | grep -q "0x3318"; then
    #     return 0  # true (找到设备)
    # else
    #     return 1  # false (未找到设备)
    # fi
}

# echo  "输入数字:"    
# # 把键盘输入放入变量               
# read  curNum

# 获取当前文件的路径
current_file_path=$(dirname $0)

while  read -e -p "查看说明输入0,请输入:" curNum ; do

	if [[ "$curNum" == "0" ]] || [[ "$curNum" == "h" ]]; then
   		func_help_desc
   		continue
	fi

	if [ "$curNum" == "16" ]; then
   		echo "请拖入apk文件: 查看 2**12 / 2**14"      
		read -e apk
		if [ -z "$apk" ]; then
			echo "不能输入空的内容."
			continue
		fi
		sh $current_file_path/check_elf_alignment.sh "$apk"
   		continue
	fi

	if [ "$curNum" == "clear" ]; then
   		clear
   		continue
	fi

	if [ "$curNum" == "pilot" ]; then
		echo "请拖入pilot_file后 回车"
   		read -e pilot_file
		if [ -z "$pilot_file" ]; then
			echo "不能输入空的内容."
			continue
		fi
		chmod +x autoTest
		autoTest -pilot  $pilot_file
   		continue
	fi

	if [ "$curNum" == "soc" ]; then
		echo "请拖入soc_file后 回车"
   		read -e soc_file
		if [ -z "$soc_file" ]; then
			echo "不能输入空的内容."
			continue
		fi
		chmod +x autoTest
		autoTest -soc  $soc_file
   		continue
	fi

	if [[ "$curNum" == *connect* ]]; then
		# adb  connect "${curNum/connect/ }"
		connect_result=$(adb $curNum)
		echo $connect_result
   		continue
	fi

	if [ "$curNum" == "n" ]; then
   		echo 'tell application "Terminal" to do script "this is new Terminal"' > open_terminal.scpt
		osascript open_terminal.scpt
		rm open_terminal.scpt
   		continue
	fi

	if [ "$curNum" == "ncm" ]; then
		if mac_check_xreal_glasses; then
			echo '打开网卡ncm/ecm'
			chmod +x autoTest
			autoTest get_usb_config
			echo '上面是当前状态.'
			echo '发送打开网卡: d3 55 10 00 00 '
			autoTest sendmsg d3 55 10 00 00
			# autoTest sendmsg d3 aa 10 00 00
			sleep 3
			autoTest get_usb_config 
			echo '打开网卡ncm/ecm , 上面是状态'
		else
			echo '未插入眼镜'
		fi	
   		continue
	fi

	if [ "$curNum" == "getlog" ]; then
		if mac_check_xreal_glasses; then
			rm -rf "$current_file_path/log"
			chmod +x autoTest
			autoTest get_log 
			echo 'log已经抓取,并打开usb log文件'
			open $(dirname "$current_file_path/log/log.zip")
		else
			echo '未插入眼镜'
		fi	
   		continue
	fi

	if [[ "$curNum" == *open* ]] || [[ "$curNum" == "o" ]]; then
   		open "$(dirname "$0")"
   		echo
   		continue
	fi

	if [ "$curNum" == "r" ]; then
   		sh $current_file_path/readLog.sh
   		echo
   		continue
	fi
	
	if [ "$curNum" == "a" ]; then
   		sh $current_file_path/apk-parse.sh
   		echo
   		continue
	fi

	func_device

	# --------下面的脚本需要连接设备才能执行-----------

	if [ "$has_device" == false ]; then
   		continue
	fi

	if [ "$curNum" == "am" ]; then
   		echo  " adb shell am start -n ai.nreal.nebula.mainland/ai.nreal.nebula.MainActivity --display 157 可以指定到对应的display里" 
   		echo  """ adb -d shell am broadcast -a com.xreal.EvaPro.SystemProperty -n ai.nreal.commonmodule/.receiver.SystemPropertyReceiver --es data_key \\\"data_value\\\" \n发送带参数的广播	 -es表示String类型  \\时 data_value 内可以使用空格 """
   		echo  
   		continue
	fi

	if [ "$curNum" == "c" ]; then
   		sh $current_file_path/connect.sh
   		echo
   		continue
	fi

	if [ "$curNum" == "-c" ]; then
   		echo "logcat -c end  $(adb -s "$connect_device" logcat -c)"
   		continue
	fi

	if [ "$curNum" == "d" ]; then
   		echo  " 所有display -->\n$(adb -s "$connect_device" shell dumpsys display | grep ", fps=")" 
   		echo  "\nscrcpy info: $(scrcpy --list-display)"
   		echo
   		continue
	fi

	if [ "$curNum" == "-d" ]; then
   		echo  " disconnect -->\n$(adb -d disconnect)" 
		echo  " disconnect -->\n$(adb -s "$connect_device" disconnect)" 
   		echo
   		continue
	fi	

	if [ "$curNum" == "dglass" ]; then
		echo  " delete MyGlasses  -->$(adb -s "$connect_device" uninstall --user 0 com.xreal.evapro.nebula )" 
   		echo
   		continue
	fi	

	if [ "$curNum" == "getmirror" ]; then
		echo "1-镜像模式  0-空间模式 " 
		echo  "当前模式: getmirror  -->$(adb -s "$connect_device" shell getprop persist.sys.mirror_enable )" 
   		echo
   		continue
	fi	
	if [ "$curNum" == "setmirror" ]; then
		echo "1-镜像模式  0-空间模式 "
		echo  "当前模式: --> $(adb -s "$connect_device" shell getprop persist.sys.mirror_enable )"       
		read -e -p "请输入1或者0: " mirror
		if [ "$mirror" != "0" ] && [ "$mirror" != "1" ]; then
			echo "只能输入 1 或 0."
			continue
		fi
		echo  "$(adb -s "$connect_device" shell  setprop persist.sys.mirror_enable "$mirror") 配置完成" 
		echo  "当前模式: --> $(adb -s "$connect_device" shell getprop persist.sys.mirror_enable )" 
   		echo
   		continue
	fi
	if [ "$curNum" == "i" ]; then
   		sh $current_file_path/install-apk.sh
   		echo
   		continue
	fi

	if [ "$curNum" == "iall" ]; then
   		sh $current_file_path/install-apk-all.sh
   		echo
   		continue
	fi

	if [[ "$curNum" == "shell" ]]; then
		echo "adb shell "      
		read -e shellContent 
   		adb -s "$connect_device" shell  "$shellContent"
   		echo
   		continue
	fi	

	if [ "$curNum" == "l" ]; then
   		sh $current_file_path/laogao_logcat.sh
   		echo
   		continue
	fi	

	if [ "$curNum" == "log" ]; then
		echo " adb logcat | grep -E 'xx1|xx2' , 用 xx1|xx2 进行输入"
   		read -e logContent 
   		# adb -s "$connect_device" logcat | grep -E  "$logContent"
   		osascript <<EOF
tell application "Terminal"	
		do script "adb -s  $connect_device logcat | grep -E  \"$logContent\""	
end tell
EOF
   		echo
   		continue
	fi	

	if [ "$curNum" == "p" ]; then
   		osascript <<EOF
tell application "Terminal"	
		do script "adb -s $connect_device shell getprop | grep user"	
end tell
EOF
   		echo
   		continue
	fi

	if [ "$curNum" == "pid" ]; then
		echo "请输入包名: 如 com.xreal.evapro.id.mainland "      
		read -e pkg_name
		if [ -z "$pkg_name" ]; then
			echo "不能输入空的内容.\n"
			continue
		fi
		adb -s $connect_device shell ps | grep $pkg_name
   		# PIDS=$(adb -s $connect_device shell ps | grep $pkg_name | awk '{print $2}')
		# echo "PIDs for com.example.myapp: $PIDS"
   		echo
   		continue
	fi		

	if [ "$curNum" == "s" ]; then
		sh $current_file_path/scrcpy_shell.sh

   		# echo 'tell application "Terminal" to do script "scrcpy"' > open_terminal.scpt
		# osascript open_terminal.scpt
		# rm open_terminal.scpt
   		echo
   		continue
	fi

# 上面的scrcpy_shell.sh脚本已经操作了
# 	if [ "$curNum" == "sid" ]; then 
# 		read -p "请输入display id (回车默认为0) :" display_id 
# 		# 如果 display_id 为空，设置为默认值 0
# 		if [ -z "$display_id" ]; then
#     		display_id=0
# 		fi
# 		# 每一行只能这样操作,否则命令行不识别次操作.
#    		osascript <<EOF
# tell application "Terminal"	
# 		do script "scrcpy --display-id $display_id"	
# end tell
# EOF
#    		echo
#    		continue
# 	fi

	if [ "$curNum" == "sdkjson" ]; then
		echo "请输入包名:  不输入默认 我的眼镜的包名(com.xreal.evapro.nebula) "      
		read -e pkg_name
		if [ -z "$pkg_name" ]; then
			pkg_name=com.xreal.evapro.nebula
		fi
		adb -s $connect_device shell "mkdir /sdcard/Android/data/$pkg_name/files/"
   		adb -s $connect_device push  $current_file_path/sdk_global.json /sdcard/Android/data/$pkg_name/files/ 
   		echo
   		continue
	fi

	if [ "$curNum" == "sdkjsonr" ]; then
		echo "请输入包名:  不输入默认 我的眼镜的包名(com.xreal.evapro.nebula) "      
		read -e pkg_name
		if [ -z "$pkg_name" ]; then
			pkg_name=com.xreal.evapro.nebula
		fi
		echo "当前files下的文件:\n$(adb -s $connect_device shell ls /sdcard/Android/data/$pkg_name/files/)"
		adb -s $connect_device shell rm /sdcard/Android/data/$pkg_name/files/sdk_global.json
		echo "\n删除后files下的文件:\n$(adb -s $connect_device shell ls /sdcard/Android/data/$pkg_name/files/)"
   		echo
   		continue
	fi


	if [ "$curNum" == "top" ]; then
   		osascript <<EOF
tell application "Terminal"	
		do script "adb -s $connect_device shell top"	
end tell
EOF
   		echo
   		continue
	fi

	if [ "$curNum" == "v" ]; then
		echo "请输入包名: 如 com.xreal.evapro.id.mainland "      
		read -e pkg_name 
		# 判断用户输入的字符串是否为空
		if [ -z "$pkg_name" ]; then
	    echo  "不能输入空的内容.\n"
	    continue
		fi

   		adb -s "$connect_device" shell dumpsys package  "$pkg_name" | grep version
   		echo
   		continue
	fi	


done







