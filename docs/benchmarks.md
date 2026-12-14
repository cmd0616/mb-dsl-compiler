# 基准说明

本项目当前提供的是 **CLI 级粗粒度基线**，用于观察进程启动、CLI 解析和编译管线的整体耗时。它不是微基准，也不用于比较单个算法实现。

## 方法

在 Windows / PowerShell 环境中，对同一表达式连续运行 20 次 `moon run cmd/main -- eval ... --json`：

```powershell
$sw = [Diagnostics.Stopwatch]::StartNew()
1..20 | ForEach-Object {
  moon run cmd/main -- eval "1 + 2 * 3" --json | Out-Null
}
$sw.Stop()
$sw.Elapsed.TotalMilliseconds
```

## 基线结果

| 场景 | 20 次耗时 | 单次平均 | 说明 |
|---|---:|---:|---|
| `1 + 2 * 3` | 约 2232 ms | 约 112 ms | 简单算术表达式 |
| `sum_array([1, 2, 3])` | 约 2140 ms | 约 107 ms | 数组字面量与内置函数 |

结果包含：

- 进程启动；
- MoonBit 运行时初始化；
- CLI 参数解析；
- 完整编译管线；
- JSON 输出。

因此它反映的是用户感知延迟，而不是纯编译算法性能。

## 解读

- 两个场景耗时接近，说明数组与内置函数没有引入数量级差异。
- 主要成本来自进程启动与 CLI 层。
- 若需要算法级性能结论，应在库内循环中直接调用 `compile()` 并增加独立 benchmark package。

## 后续工作

- 增加 `bench` package，直接在进程内循环调用 `compile()`；
- 分别报告词法、解析、语义、优化、求值和生成阶段耗时；
- 在 CI 中只记录趋势，不设置硬性性能门禁，避免环境噪声导致误报。
