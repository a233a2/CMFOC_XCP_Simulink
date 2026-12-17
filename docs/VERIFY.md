# 2.0.0-beta.4 · 验证记录

Windows，MATLAB R2024b，Arm GCC 15.2.1。测试使用两套 SLX，固件仅生成一份。

| 测试 | 结果 |
|---|---|
| ABZ Normal 三段末端均值 | 30.0000 / 60.0000 / 60.0000 rpm |
| SMO Normal 三段末端均值 | 307.4149 / 600.0501 / 599.9990 rpm |
| 两套 ERT 顶层原生 XCP 校验字 | 1000947135 / 3178456481 / 2415818905 / 1541050268 |
| ARM 链接 Flash / RAM | 47,408 / 35,560 字节 |
| C 调度器虚拟对象 ABZ → SMO → ABZ | 30.000 / 300.003 / 30.000 rpm，三段故障均为 0 |
| 保护测试 | 空配置启动、非法增益、运行中切换均被拒绝，断开清零 |
| 信号库 | 12 个遥测块接入独立模型，经 1 至 29 测试向量验证 |

Beta 3 的 5 个快环块用独立向量逐路校验，17 个输出组全部通过。Beta 3 工具条验证使用 R2024b 注册、执行 JSON 中的例程切换和模式命令、拦截未保存改动。以模拟对话框和无效 OpenOCD 占位文件执行构建并取消下载，未调用调试器。未逐个手工点击 GUI 按钮。

## 复现

1. 在新目录解压完整包，进入根目录。MATLAB 执行 `CMFOC_Install('COM17')`，此处 COM17 仅为离线替代值。
2. 执行 `addpath('tests'); pair_smoke; host_smoke; library_smoke; fast_smoke; tab_smoke`。检查两套模型来回切换、共享 ELF 路径、未保存编辑拦截和库块输出。
3. 维护者在独立副本用 `CMFOC_Build` 指定 Arm GCC 根目录，然后执行 `dual_smoke`。后者用 MSVC 2017 MEX 编译实际 axis.c 和四份生成控制器，以模拟寄存器和 ADC 替换硬件。任何桥臂使能调用都会使测试失败。
4. 在 PowerShell 7 中运行 `./tests/package_check.ps1 -Archive <完整包路径>`。仅损坏解压副本的 ELF，验证下载前拦截。

本次未访问硬件。以上虚拟对象结果不包含串口传输、实际中断时序、实测速度或电机负载。后续必须先在实板验证 CMFOC_Verify，核对算法回读、丢帧、异常断开和桥臂状态。旧版本实测数据不作为本版本试验结果。

## Beta 4 参数隔离

在独立测试副本中按 SMO、ABZ、SMO 顺序运行同名脚本并打开 SLX。SMO 读取 COM34 和 Kp 0.007，ABZ 读取 COM17 和 Kp 0.012，切回 SMO 后保持原值。串口仅用于核对 ExtModeMexArgs 字符串。默认参数生成的 HEX 与 Beta 3 完全一致，SHA-256 为 54d7ba9931f77043b8bcc5951902a01e12cacdfb2ea1f50232ccc153417aecbe。
