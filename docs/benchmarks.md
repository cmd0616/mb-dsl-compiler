# 基准说明

本项目提供两层性能观测：**库内原生微基准**（`bench.mbt`）与 **CLI 级粗粒度基线**（进程启动到输出的端到端耗时）。前者用于跟踪算法级回归，后者用于观察用户感知延迟。

## 原生微基准

`bench.mbt` 使用 MoonBit 的 `@bench.T` 测试块，在 release 模式下由框架自动确定迭代次数并统计均值、标准差与区间：

```bash
moon bench --no-parallelize
```

当前包含 5 个用例：

| 用例 | 观测对象 | 本地参考（native/release） |
|---|---|---|
| `bench: tokenize + parse small program` | 词法与递归下降解析 | 约 3.88 µs |
| `bench: full compile small program` | 解析 → 检查 → 求值 → 代码生成 | 约 14.16 µs |
| `bench: lint generic function` | 泛型函数语义检查 | 约 14.22 µs |
| `bench: semantic tokens generation` | 全量语义 token 编码 | 约 17.18 µs |
| `bench: json rpc round trip` | JSON-RPC 请求解析与响应构造 | 约 2.24 µs |

数据来自本地 Windows / native release 环境，仅作趋势基线；CI 在不同 runner 上运行，数值会有波动，因此不设置硬性性能门禁。

## CLI 粗粒度基线

在 Windows / PowerShell 环境中，对同一表达式连续运行 20 次 `moon run cmd/main -- eval ... --json`：

```powershell
$sw = [Diagnostics.Stopwatch]::StartNew()
1..20 | ForEach-Object {
  moon run cmd/main -- eval "1 + 2 * 3" --json | Out-Null
}
$sw.Stop()
$sw.Elapsed.TotalMilliseconds
```

| 场景 | 20 次耗时 | 单次平均 | 说明 |
|---|---:|---:|---|
| `1 + 2 * 3` | 约 2232 ms | 约 112 ms | 简单算术表达式 |
| `sum_array([1, 2, 3])` | 约 2140 ms | 约 107 ms | 数组字面量与内置函数 |

该结果包含进程启动、运行时初始化、CLI 参数解析、完整编译管线与 JSON 输出，反映的是用户感知延迟而非纯算法性能。

## 解读

- 原生基准把编译核心路径稳定在微秒级，适合作为回归基线与优化验证手段。
- CLI 基线的主要成本来自进程启动与 `moon run` 包装层。
- 微基准使用 `b.keep(...)` 防止结果被优化掉。

## 后续工作

- 增加编译各阶段（词法 / 解析 / 语义 / 优化 / 求值 / 生成）的分项 microbenchmark。
- 在 CI 中归档基准输出以观察长期趋势，仍不设硬性门禁。
