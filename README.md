# CMFOC 3.1 Hardware Support Package · 2.0.0-beta.1

**一份安装包，一个 PreRUN，两套 Kinco 例程。** 面向 Windows MATLAB R2024b 的项目级硬件支持包。注册 CMFOC31，支持 Normal 离线仿真和 XCP on Serial 外部模式。两个例程共享 GD32F527RM 驱动、通信、调度、构建与下载入口。

[下载完整安装包](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/download/CMFOC_Hardware_V2.0.0-beta.1/CMFOC_Hardware_2.0.0-beta.1.zip) · [部署与二次开发](docs/DEPLOY.md) · [验证范围](docs/VERIFY.md)

## 1　安装一次

准备 MATLAB R2024b、Simulink、MATLAB Coder、Simulink Coder、Embedded Coder。验证环境为 Update 6。无需安装 C2000 支持包。解压到可写的短路径，在 MATLAB 中进入含 CMFOC_Install.m 的目录。首次使用建议新开 MATLAB 会话。

```matlab
cd('D:\CM31')
CMFOC_Install('COM10')
```

填 CH343 对应端口。也可不接板直接运行 `CMFOC_Install`，默认 COM10。出现 `INSTALL PASS` 后两套例程已配置。安装器不打开串口、烧录或使能电机。移动目录或更换电脑后重新安装。GitHub 的 Source code.zip 不含预编译附件，源码用户先运行 PowerShell 7 的 `./fetch.ps1`。

## 2　选择例程

以后只需将 MATLAB 当前目录切换到支持包根目录。下列命令按需单独执行。

| 目标 | MATLAB 命令 |
|---|---|
| 离线有感仿真 | `CMFOC_Open('ABZ','normal')` |
| 离线 I-f 强拖与 SMO 仿真 | `CMFOC_Open('SMO','normal')` |
| 打开有感外部模式 | `CMFOC_Open('ABZ')` |
| 打开无感外部模式 | `CMFOC_Open('SMO')` |
| 单独查看控制算法 | `CMFOC_Open('SMO','foc')` |
| 只改共享端口 | 先关闭模型，运行 `CMFOC_Port('COM7')`，再打开 |
| 检查两套本机文件 | `CMFOC_Status` |

也可直接双击 Examples/ABZ 或 Examples/SMO 下的 CM31_M1_XCP.slx。模型同名，不能同时打开。切换前停止、断开并保存编辑。不要对整个仓库执行 genpath。

![外部模式界面](docs/CM31_M1_XCP.png)

## 3　连接真实主板

**这版统一了安装和构建，板上仍有两种应用。** 已烧录匹配应用时，直接进入 [静止通信检查](docs/DEPLOY.md)。从有感切换至无感或反向切换时，需通过 DAPLink 写入对应固件一次。仅打开模型不会自动覆盖 Flash。端口设置和本机校验不能判断板上运行的是哪一版。

| 例程 | 随包应用 | M1 反馈 | M2 |
|---|---|---|---|
| ABZ | [1.7](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_Simulink_V1.7) | ABZ | ABZ |
| SMO | [1.3](https://github.com/a233a2/CMFOC_XCP_Simulink/releases/tag/CMFOC_XCP_SMO_V1.3) | 强拖与观测器，保留 ABZ 校验与保护 | ABZ |

两个例程使用同一份 [PreRUN.m](PreRUN.m)。端口号存放在 local/port.txt，独立于控制参数。修改电机、PI 或算法后必须重建并同步烧录。仅支持已适配的 CMFOC3.1 Kinco 对拖例程，未开放磁编码器热切换或任意第三方 SLX 直接运行。

项目文档以本页和 docs/DEPLOY.md 为准。docs/v1 及 docs/current 是旧版实验资料，路径和部署步骤可能不同。
