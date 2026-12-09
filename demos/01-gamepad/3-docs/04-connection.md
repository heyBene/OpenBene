# 第 4 步：连接手机和小车

## 两种底盘，能用的连接方式不一样

| 底盘 | USB 串口 | 蓝牙 | 蓝牙名 |
| --- | --- | --- | --- |
| RTR_520 | 可以 | 可以 | `OpenBot_520` |
| RTR_TT | 可以 | 不行 | — |

第一次建议先用 USB，稳定，不用配对。

## 先选连接方式

打开 App，右上角齿轮进 Settings，找到 **Connection Type → Connectivity Mode**，点开选 Bluetooth 或 USB。

![Settings 里的 Connection Type](images/settings-connection-type.jpg)

![选择 Bluetooth 还是 USB](images/connection-mode-dialog.jpg)

选完回主页，顶部右侧会显示当前的连接状态，蓝牙或 USB 的图标亮着就说明链路是通的。

## 用蓝牙连（只有 520）

1. 小车开机，开关拨到“—”。
2. 手机系统设置 → 蓝牙，打开蓝牙，等列表里出现 `OpenBot_520` 或 `OpenBot: RTR_520`。
3. 回到 App，在设备列表里点右边的 **Connect**。

![蓝牙设备列表](images/bluetooth-device-list.jpg)

## 用 USB 连

1. 数据线一头插手机，一头插车上的 USB 口。手机如果弹“允许访问 USB 设备”，点允许。
2. 进 Settings → USB，确认 **USB Serial** 是打开的，Baud Rate 是 **115200**。

![USB 设置](images/usb-settings.jpg)

3. 回主页，等顶部右侧的 USB 图标亮起来。

## 520 还要多看一眼电池线

RTR_520 上有两根电池接线，**两根都插好**车才能正常工作，只插一根会出现“有电但不动”。

![520 的两根电池线](images/battery-cables.jpg)

## 确认真的连上了

主页点 **Robot Info**，就是图上红框那张卡片。

![主页上的 Robot Info](images/home-robot-info.png)

进去之后，Sensors 里 Voltage Divider、Sonar、Bumpers 都打勾，Readings 里有电压、轮速、声呐数字，说明已经连上了。

![Robot Info 的传感器和读数](images/robot-info-sensors.jpg)

## 出问题

| 现象 | 先查 | 处理 |
| --- | --- | --- |
| 蓝牙列表里没有车 | 车没开机，或开关还在“O” | 拨到“—”，重启 App 再搜 |
| 点 Connect 没反应 | 距离太远，或别的手机占着 | 靠近一点，关掉其他已连接的设备 |
| USB 连不上 | 线只能充电 | 换一根能传数据的线 |
| 有电压但没有轮速 | 520 的电池线只插了一根 | 两根都插好 |

## 下一步

[第 5 步：运动测试](05-motion-test.md)
