// 统一编译入口：把各阶段组合成可配置的编译管线

/// 编译阶段枚举。
#derive(Eq)
pub enum CompileStage {
  Lex
  Parse
  Check
  Optimize
  Eval
  Codegen
}

/// 构造 Lex 阶段。
pub fn CompileStage::lex() -> CompileStage {
  Lex
}

/// 构造 Parse 阶段。
pub fn CompileStage::parse_stage() -> CompileStage {
  Parse
}

/// 构造 Check 阶段。
pub fn CompileStage::check_stage() -> CompileStage {
  Check
}

/// 构造 Optimize 阶段。
pub fn CompileStage::optimize_stage() -> CompileStage {
  Optimize
}

/// 构造 Eval 阶段。
pub fn CompileStage::eval_stage() -> CompileStage {
  Eval
}

/// 构造 Codegen 阶段。
pub fn CompileStage::codegen_stage() -> CompileStage {
  Codegen
}

/// 阶段名称。
pub fn CompileStage::name(self : CompileStage) -> String {
  match self {
    Lex => "lex"
    Parse => "parse"
    Check => "check"
    Optimize => "optimize"
    Eval => "eval"
    Codegen => "codegen"
  }
}

/// 编译配置。
pub struct CompileConfig {
  do_optimize : Bool
  do_check : Bool
  passes : Array[OptimizePass]
}

/// 默认编译配置：启用检查与默认优化 pass。
pub fn CompileConfig::default() -> CompileConfig {
  { do_optimize: true, do_check: true, passes: default_passes() }
}

/// 快速配置：跳过检查与优化。
pub fn CompileConfig::fast() -> CompileConfig {
  { do_optimize: false, do_check: false, passes: [] }
}

/// 只检查不优化。
pub fn CompileConfig::check_only() -> CompileConfig {
  { do_optimize: false, do_check: true, passes: [] }
}

/// 只优化不检查。
pub fn CompileConfig::optimize_only() -> CompileConfig {
  { do_optimize: true, do_check: false, passes: default_passes() }
}

/// 使用自定义优化 pass 序列。
pub fn CompileConfig::with_passes(passes : Array[OptimizePass]) -> CompileConfig {
  { do_optimize: true, do_check: true, passes: passes }
}

/// 编译结果。
pub struct CompileResult {
  value : Value
  code : String
  diagnostics : DiagnosticBag
  optimized : Bool
}

/// 创建编译结果。
pub fn CompileResult::new(value : Value, code : String, diagnostics : DiagnosticBag, optimized : Bool) -> CompileResult {
  { value: value, code: code, diagnostics: diagnostics, optimized: optimized }
}

/// 编译是否成功（无错误诊断）。
pub fn CompileResult::success(self : CompileResult) -> Bool {
  !self.diagnostics.has_errors()
}

fn has_meaningful_token(tokens : Array[Token]) -> Bool {
  for token in tokens {
    if token.kind != Eof || token.text != "" {
      return true
    }
  }
  false
}

/// 校验 token 边界：未知字符、括号与方括号配对。
pub fn validate_tokens(tokens : Array[Token], diagnostics : DiagnosticBag) -> Unit {
  let mut depth = 0
  let mut bracket_depth = 0
  let mut i = 0
  while i < tokens.length() {
    let token = tokens[i]
    if token.kind == Eof && token.text != "" {
      diagnostics.error(DiagnosticCode::unknown_character().text(), "unknown character: " + token.text, token.position)
    }
    if token.kind == LParen {
      depth += 1
    } else if token.kind == RParen {
      if depth == 0 {
        diagnostics.error(DiagnosticCode::unmatched_parenthesis().text(), "unmatched parenthesis", token.position)
      } else {
        depth -= 1
      }
    } else if token.kind == LBracket {
      bracket_depth += 1
    } else if token.kind == RBracket {
      if bracket_depth == 0 {
        diagnostics.error(DiagnosticCode::unmatched_bracket().text(), "unmatched bracket", token.position)
      } else {
        bracket_depth -= 1
      }
    }
    i += 1
  }
  if depth > 0 && tokens.length() > 0 {
    diagnostics.error(DiagnosticCode::unmatched_parenthesis().text(), "unclosed parenthesis", tokens[tokens.length() - 1].position)
  }
  if bracket_depth > 0 && tokens.length() > 0 {
    diagnostics.error(DiagnosticCode::unmatched_bracket().text(), "unclosed bracket", tokens[tokens.length() - 1].position)
  }
}

/// 编译源码：完整管线。
pub fn compile(src : String, config : CompileConfig) -> CompileResult {
  let diagnostics = DiagnosticBag::new()

  let tokens = tokenize(src)
  if !has_meaningful_token(tokens) {
    diagnostics.error(DiagnosticCode::empty_source().text(), "empty source", 0)
    return CompileResult::new(Value::int(0), "", diagnostics, false)
  }
  validate_tokens(tokens, diagnostics)

  let parse_result = parse_tokens_with_diagnostics(tokens)
  let mut i = 0
  while i < parse_result.diagnostics.len() {
    let d = parse_result.diagnostics.at(i)
    diagnostics.add(d)
    i += 1
  }
  let program = Program::new(parse_result.stmts)
  let compiled = compile_program(program, src, config)
  diagnostics.merge(compiled.diagnostics)
  CompileResult::new(compiled.value, compiled.code, diagnostics, compiled.optimized)
}

/// 从已解析的 Program 编译，复用统一管线。
pub fn compile_program(
  program : Program,
  source : String,
  config : CompileConfig,
) -> CompileResult {
  compile_program_with_source_map(program, SourceMap::from_source(source), config)
}

/// 从已解析的 Program 与显式源码映射编译（多模块合并场景）。
pub fn compile_program_with_source_map(
  program : Program,
  source_map : SourceMap,
  config : CompileConfig,
) -> CompileResult {
  let diagnostics = DiagnosticBag::new()
  let stmts = program.stmts
  let function_table = FunctionTable::from_stmts(stmts)
  let semantic_report = semantic_check(stmts)

  if config.do_check {
    diagnostics.merge(diagnostics_from_semantic(semantic_report, source_map))
    diagnostics.merge_non_errors(from_report(check(stmts)))
  }

  let mut final_stmts = stmts
  let mut did_optimize = false
  if config.do_optimize && !diagnostics.has_errors() {
    let (optimized_stmts, stats) = optimize_with_passes(final_stmts, config.passes)
    final_stmts = optimized_stmts
    did_optimize = stats.changed()
  }

  let eval_outcome = eval_value_stmts_with_functions(final_stmts, source_map, function_table)
  diagnostics.merge(eval_outcome.diagnostics)
  let code = generate(final_stmts)
  CompileResult::new(eval_outcome.value, code, diagnostics, did_optimize)
}

/// 快速求值：只做必要的解析与求值。
pub fn quick_eval(src : String) -> Value {
  let config = CompileConfig::fast()
  let result = compile(src, config)
  result.value
}

/// 快速代码生成。
pub fn quick_codegen(src : String) -> String {
  let config = CompileConfig::fast()
  let result = compile(src, config)
  result.code
}

/// 完整检查源码，返回诊断包。
pub fn lint(src : String) -> DiagnosticBag {
  let diagnostics = DiagnosticBag::new()
  let parse_result = parse_with_diagnostics(src)
  diagnostics.merge(parse_result.diagnostics)
  let source_map = SourceMap::from_source(src)
  diagnostics.merge(diagnostics_from_semantic(semantic_check(parse_result.stmts), source_map))
  diagnostics.merge_non_errors(from_report(check(parse_result.stmts)))
  diagnostics
}

/// 统计源码复杂度：token 数 + 语句数。
pub fn source_complexity(src : String) -> Int {
  let tokens = tokenize(src)
  let stmts = parse(src)
  tokens.length() + stmts.length()
}

/// 多文件项目编译结果。
pub struct ProjectResult {
  result : CompileResult
  graph : ModuleGraph
}

/// 创建项目编译结果。
pub fn ProjectResult::new(result : CompileResult, graph : ModuleGraph) -> ProjectResult {
  { result: result, graph: graph }
}

/// 根据合并源码映射为诊断补充来源文件。
fn attribute_diagnostics(bag : DiagnosticBag, merged : MergeResult) -> DiagnosticBag {
  let result = DiagnosticBag::new()
  let mut i = 0
  while i < bag.len() {
    let d = bag.at(i)
    if d.file.length() == 0 && d.position >= 0 {
      let file = merged.file_for_position(d.position)
      if file.length() > 0 {
        result.add(Diagnostic::at_file(d.severity, d.code, d.message, d.position, file))
      } else {
        result.add(d)
      }
    } else {
      result.add(d)
    }
    i += 1
  }
  result
}

/// 编译多文件项目：构建模块图、按依赖顺序合并并编译。
pub fn build_project(
  sources : Array[SourceFile],
  entry : String,
  config : CompileConfig,
) -> ProjectResult {
  let graph = build_module_graph(sources)
  let merged = merge_program(graph, entry)
  let result = compile_program_with_source_map(merged.program, merged.source_map, config)
  let attributed = attribute_diagnostics(result.diagnostics, merged)
  attributed.merge(graph.diagnostics)
  let final_result = CompileResult::new(result.value, result.code, attributed, result.optimized)
  ProjectResult::new(final_result, graph)
}
