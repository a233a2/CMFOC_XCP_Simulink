# Windows x64 离线包 · OpenOCD

解压整个 CMFOC_Hardware_2.1.0-dev.7.zip 到本地可写的短路径，例如 D:\CMFOC。不要只取 SLX 和 PreRUN。使用 Windows MATLAB R2024b 并按 README 安装工具箱和 ARM 工具链。

1. 在 MATLAB 进入解压后的支持包根目录，执行一次 `CMFOC_Install('COM10','dual')`，端口按设备管理器填写。
2. 检查命令窗口的 OpenOCD 路径指向本包 tools/openocd。保持 PreRUN.m 的 OpenOcdRoot 为空。
3. 打开 Examples/DualFOC/DualFOC.slx，选择符合台架的目标和电机参数。先运行 Normal。实机操作请遵循[原生部署说明](NATIVE.md)，核对两路输出关闭、台架停稳和烧录确认信息。

在支持包根目录执行 `pwsh -File ./tools/check_openocd.ps1` 可校验全部文件并解析 GD32F527 配置。该命令不初始化探头、不下载固件。报错请先检查解压是否完整，勿从其他版本单独补 DLL。需要替换整套工具时在 PreRUN.m 显式指定 OpenOcdRoot。命令行 deploy.ps1 与 flash.ps1 也默认使用包内工具，手动替换用 -OpenOcdRoot。

## 打包维护

工具来源为 GD32 Embedded Builder v1.5.12_Rel 随附的 xPack OpenOCD 0.12.0+dev1.16.0-01850-geb6f2745b-dirty，包含 gd32f527 Flash 驱动。保留原目录和 distro-info/licenses。OpenOCD 为 GPL-2.0-or-later，各依赖许可见各自目录。该工具作为独立进程运行。

源码归档不含厂商二进制。维护者准备好 release.json 指定的两份板端文件后，运行 `pwsh -File ./package.ps1 -OpenOcdRoot 'D:\Tools\openocd'`。打包脚本使用 Git HEAD，并校验整套工具的路径与内容摘要。默认输入为 tools/openocd。公开分发前需核对并提供对应版本的完整源码和构建材料，不能用通用上游版本代替厂商改版。
