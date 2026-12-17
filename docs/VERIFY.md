# 2.0.0-beta.1 · 安装与构建验证

2026-12-17，Windows，MATLAB R2024b，Arm GCC 15.2.1。CH343 默认 6 Mbaud，支持包不要求连接硬件才能完成安装。

| 项目 | ABZ | SMO |
|---|---|---|
| 引用发布固件 | 1.7 | 1.3 |
| Normal 三段末端均值 rpm | 30.0000 / 60.0000 / 60.0000 | 307.4149 / 600.0501 / 599.9990 |
| 结构校验首字（实际检查全部四字） | 2862878932 | 386943791 |
| Flash / RAM 链接用量，字节 | 41536 / 34488 | 43344 / 34552 |
| 公共源码重新构建 HEX | 与 1.7 SHA-256 一致 | 与 1.3 SHA-256 一致 |

两组预编译 ELF 与 HEX 的完整散列及结构校验记录在各自的 release.json 中。重新编译的 ELF 含调试信息，其文件哈希会变化，不能和原 release.json 混用。安装包附带原版两对文件。

## 复现

- 在空白目录解压完整包。MATLAB 进入根目录，执行 `CMFOC_Install('COM17')`。COM17 只用于检查字符串写入，没有打开端口。再改为实际端口。
- 执行 `addpath('tests'); host_smoke`。连续打开 ABZ、SMO、ABZ，检查模型路径、硬件注册、ELF、端口、停止状态、参数隔离、无效端口和未保存编辑拦截。单独验证过解除路径后直接加载 SMO，以及打开 ABZ 的 Normal 模式。
- PowerShell 7 使用 `./deploy.ps1 -Example ABZ` 或 SMO 校验主机文件。对安装后立即生成的两套 ERT 代码，分别执行 `./build.ps1 -Example ABZ -ReuseCode -GccRoot <工具链目录>` 和 SMO 等价命令，在开发副本生成新文件。
- 发布维护者使用干净 Git 提交和原版二进制运行 package.ps1，再用 tests/package_check.ps1 -Archive 指定 ZIP。后者只在临时副本中模拟误放 ELF。

本次未连接设备、未烧录、未做实机通信和试转。历史台架数据见原版 Release。双算法驻留、运行时电机参数下载与任意模型支持不属于本版验证范围。
