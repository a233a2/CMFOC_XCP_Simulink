# CMFOC Arm GCC · Windows x64 完整包

## 用户安装

准备 MATLAB R2024b、Simulink、MATLAB Coder、Simulink Coder、Embedded Coder。将 dev.8.1 完整 ZIP 解压到可写的短英文路径，例如 D:\CM31。保留 tools、firmware、Examples 和其他同级目录。GitHub 源码归档和历史版本不含这套完整工具。

在 MATLAB 当前文件夹进入支持包根目录，按实际串口改第一行。

~~~matlab
CMFOC_Install('COM10','dual')
open_system(fullfile(pwd,'Examples','DualFOC','DualFOC.slx'))
~~~

检查输出含 Compiler | CMFOC Arm GCC 15.2.1、OpenOCD 包内目录和 INSTALL PASS。默认 Virtual 模式可直接运行 Normal。原生硬件页见[监控并调节](NATIVE.md)。仅离线验证请在烧录确认框选取消，预期会有 startApplication 取消提示。不要为排除提示而确认烧录。

安装器在 local 生成本机工具链描述，不改系统 PATH。移动目录后重启 MATLAB 并重新安装。新版本首次使用应重新构建，不能沿用不同编译器的缓存。下载仍需要 Windows 正常识别 DAPLink 和串口设备，并允许执行可信的本地 PowerShell 脚本。若系统策略禁止运行脚本，请联系管理员。日常 MATLAB 入口使用 Windows 自带的 PowerShell，打包维护脚本需要 PowerShell 7。

## 适用范围与维护

工具链为 Arm GNU Toolchain 15.2.Rel1 的 C 语言子集，面向 Cortex-M33、Thumb、FPv5-SP-D16、hard float，包含编译器、汇编器、链接器、newlib-nano、数学库和 objcopy。无需 EIDE 或额外注册 MathWorks ARM 编译器。未提供 C++、其他芯片的多架构库或通用 GDB。源码用户缺少本包 GCC 时仍可使用旧 MathWorks 工具链。

维护者从相同版本的 Windows arm-none-eabi 工具目录准备组件。在干净源码目录执行以下命令。打包还需要已校验的[OpenOCD](OPENOCD.md)和 release.json 对应的预编译文件。

~~~powershell
./tools/stage_arm.ps1 -Source 'D:\Tools\gcc_arm'
./tools/check_arm.ps1
./package.ps1
~~~

在独立解压目录使用 R2024b 批处理运行 `addpath('tests'); bundled_arm_smoke`。它在单独会话中移除支持包搜索路径，确认旧 ARM 工具链不可见，用无效串口及虚拟目标调用原生入口，自动取消下载。

本地开发包用于离线验证。编译器切换可能影响执行时间、代码尺寸和浮点行为。公开分发前应备齐各组件许可证、对应源码及构建资料并核实分发条件。
