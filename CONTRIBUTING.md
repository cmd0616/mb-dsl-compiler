# Contributing

感谢参与 `mb-dsl-compiler`。本项目以“小但可信”的编译器前端为目标：语法规模刻意保持精简，但每个阶段都要有明确契约、结构化诊断和可验证输出。

## 开发环境

- MoonBit CLI（当前 CI 使用 `hustcer/setup-moonbit@v1.27`）
- Bash（用于 `scripts/verify-codegen.sh`）

## 必做验证

每次修改后运行：

```bash
moon check
moon test
bash scripts/verify-codegen.sh
bash scripts/verify-version.sh
bash scripts/verify-lsp.sh
bash scripts/coverage.sh
moon bench --no-parallelize
python scripts/mutation_test.py
```

验收标准：

1. `moon check`：0 errors / 0 warnings。
2. `moon test`：全部通过，无 skipped / flaky 测试。
3. 生成代码验证脚本通过。
4. 版本一致性校验与 LSP 客户端集成会话通过。
5. 覆盖率报告生成成功，变异测试得分不低于 80%。
6. README、架构文档、语言规范和错误码文档与实际实现一致。

## 贡献者协议（DCO）

所有提交必须包含 `Signed-off-by` 行，表示你有权贡献该代码并同意项目许可证。使用 `git commit -s` 自动添加：

```
Signed-off-by: Your Name <you@example.com>
```

未签名的 PR 不会被合并。CI 会检查每个提交的签名。

## 修改约定

### 新增语法

必须同步修改：

1. `token.mbt` / `tokenizer.mbt`
2. `ast.mbt`
3. `parser.mbt`
4. `checker.mbt` 与 `semantic.mbt`
5. `eval.mbt` / `eval_value.mbt`
6. `optimizer.mbt`
7. `formatter.mbt`
8. `codegen.mbt`
9. `visitor.mbt`
10. 对应测试与文档

### 新增诊断码

必须同步更新：

- `error_catalog.mbt`
- `docs/error-codes.md`
- `docs/language-spec-v1.md`
- 相关测试

诊断码是稳定契约，一旦发布不应改变含义。

### 新增内置函数

必须同步更新：

- `BuiltinTable`
- `builtin_arity()` 与派发函数
- `semantic.mbt` 的参数/结果类型
- `codegen.mbt` 的 helper 映射
- 端到端测试

## 测试风格

- 单元测试放在对应主题文件中，例如 `semantic_test.mbt`。
- 端到端测试放在 `compiler_test.mbt`。
- 随机测试必须固定种子，禁止引入 flaky 行为。
- 属性测试生成器必须保持在合法 DSL 子空间内。

## 提交信息

建议使用：

```text
feat: add array literal support
fix: correct branch type diagnostic
docs: synchronize architecture with v0.9.1
test: add deterministic property tests
chore: unify module and CLI version
```

## 版本与发布

- 模块版本在 `moon.mod`。
- CLI 版本在 `cli.mbt::version_text()`。
- 两者必须一致。
- 发布变更必须写入 `CHANGELOG.md`。
