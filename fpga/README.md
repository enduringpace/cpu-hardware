# EGO1 下载与自检

目标板卡为带 USB-C JTAG 接口的 E-ELEMENTS EGO1，Vivado 器件选用 `xc7a35tcsg324-1`。板上 100 MHz 晶振接 P17，S6 `RESET#` 接 P15，按下为低电平。约束使用 `LVCMOS33`。[EGO1 用户手册 v2.1](https://manuals.plus/m/8d6d3d135d095f703756e5edf670173f4d96683233ecd4ec3e71009a0f1fd9ee.pdf)

## 下载

1. 用支持数据传输的 USB-C 线接板上的 J6 `JTAG & UART`，打开开发板电源。
2. 在 Vivado Hardware Manager 中选择 **Open Target → Auto Connect**，选中识别到的 `xc7a35t`，再选择 **Program Device**。
3. 先选择 [5 条指令烟测比特流](../build/ego1/isa5/ego1_la32_5.bit)，确认 D2 点亮。然后以同样方式加载 [46 条指令完整自检比特流](../build/ego1/isa46/ego1_la32_46.bit)，再次确认 D2 点亮。
4. 按下并松开 S6 `RESET#` 可重新运行自检。每个比特流都已内置测试程序与初始数据。JTAG 配置在断电后丢失。

| 板面丝印 | 点亮时的含义 |
|---|---|
| D1 | 自检正在运行，执行很快时可能看不到 |
| D2 | 自检通过，程序写入签名 `0x0000600D` |
| D3 | 自检写入失败签名 |
| D4 | 自检未在约 1 秒内写入签名 |

## 重新构建

在仓库根目录运行以下命令。把 `--vivado-bin` 替换为本机安装目录，Vivado 已加入 PATH 时可省略该参数。

```powershell
python -B fpga/build_ego1.py --level 5 --vivado-bin D:\Xilinx\Vivado\2019.2\bin
python -B fpga/build_ego1.py --level 46 --vivado-bin D:\Xilinx\Vivado\2019.2\bin
```

构建把 `imem.hex` 和 `dmem.hex` 嵌入片上 BRAM，并在对应的 `build/ego1/isa5/` 或 `build/ego1/isa46/` 下生成比特流、指令覆盖表、布线检查点、时序报告和资源报告。通过布线后的建立和保持时序检查才会写出比特流。
