// REPL：持久化会话状态的交互式求值后端。
// 复用词法、解析、求值与环境接口；每条输入独立诊断，成功结果累积到会话中。

/// REPL 会话：持有跨行持久的变量环境与函数表。
pub struct ReplSession {
  mut env : ValueEnv
  mut funcs : FunctionTable
  mut names : Array[String]
}

/// 创建空会话。
pub fn ReplSession::new() -> ReplSession {
  { env: ValueEnv::new(), funcs: FunctionTable::new(), names: [] }
}

/// 清空当前会话的变量与函数。
pub fn ReplSession::clear(self : ReplSession) -> Unit {
  self.env = ValueEnv::new()
  self.funcs = FunctionTable::new()
  self.names = []
}

/// 当前变量名列表（按定义顺序）。
pub fn ReplSession::binding_names(self : ReplSession) -> Array[String] {
  self.names
}

/// 当前变量数量。
pub fn ReplSession::binding_count(self : ReplSession) -> Int {
  self.env.len()
}

/// 当前函数数量。
pub fn ReplSession::function_count(self : ReplSession) -> Int {
  self.funcs.count()
}

/// 变量是否存在。
pub fn ReplSession::has_binding(self : ReplSession, name : String) -> Bool {
  self.env.has(name)
}

/// 函数是否存在。
pub fn ReplSession::has_function(self : ReplSession, name : String) -> Bool {
  self.funcs.has(name)
}

/// 变量值的文本表示，不存在时返回空串。
pub fn ReplSession::binding_text(self : ReplSession, name : String) -> String {
  match self.env.get(name) {
    Some(value) => value.to_text()
    None => ""
  }
}

/// REPL 单条输入的求值结果。
pub struct ReplOutcome {
  value : Value
  diagnostics : DiagnosticBag
  statement_count : Int
  binding_name : String
  function_name : String
}

/// 构造 REPL 求值结果。
pub fn ReplOutcome::new(
  value : Value,
  diagnostics : DiagnosticBag,
  statement_count : Int,
  binding_name : String,
  function_name : String,
) -> ReplOutcome {
  {
    value: value,
    diagnostics: diagnostics,
    statement_count: statement_count,
    binding_name: binding_name,
    function_name: function_name,
  }
}

/// 本条输入是否成功。
pub fn ReplOutcome::success(self : ReplOutcome) -> Bool {
  !self.diagnostics.has_errors()
}

/// 结果值文本。
pub fn ReplOutcome::value_text(self : ReplOutcome) -> String {
  self.value.to_text()
}

/// 诊断数量。
pub fn ReplOutcome::diagnostic_count(self : ReplOutcome) -> Int {
  self.diagnostics.len()
}

/// 诊断文本。
pub fn ReplOutcome::diagnostics_text(self : ReplOutcome) -> String {
  self.diagnostics.format_all()
}

/// 执行一行输入：成功结果写入会话，失败不改变会话状态。
pub fn ReplSession::eval(self : ReplSession, source : String) -> ReplOutcome {
  let diagnostics = DiagnosticBag::new()
  let tokens = tokenize(source.replace(old="\u{feff}", new=""))
  validate_tokens(tokens, diagnostics)
  let parsed = parse_tokens_with_diagnostics(tokens)
  diagnostics.merge(parsed.diagnostics)

  let mut value = Value::int(0)
  let mut binding_name = ""
  let mut function_name = ""
  let stmts = parsed.stmts
  let statement_count = stmts.length()

  if !diagnostics.has_errors() {
    let env_snapshot = self.env.snapshot()
    let funcs_snapshot = self.funcs.snapshot()
    let names_snapshot = self.names.copy()
    let source_map = SourceMap::from_source(source)
    let mut index = 0
    for stmt in stmts {
      let position = source_map.position_of(index)
      match stmt {
        FunctionDefinition(name, type_params, params, return_type, body) => {
          self.funcs.register(FunctionDef::generic(name, type_params, params, return_type, body))
          function_name = name
          binding_name = ""
        }
        Let(name, _, expr) => {
          let outcome = eval_value_with_functions(expr, self.env, self.funcs, position)
          value = outcome.value
          diagnostics.merge(outcome.diagnostics)
          if !self.env.has(name) {
            self.names.push(name)
          }
          self.env.set(name, value)
          binding_name = name
          function_name = ""
        }
        ExprStmt(expr) => {
          let outcome = eval_value_with_functions(expr, self.env, self.funcs, position)
          value = outcome.value
          diagnostics.merge(outcome.diagnostics)
          binding_name = ""
          function_name = ""
        }
        StructDefinition(_, _) => ()
      }
      index += 1
    }
    if diagnostics.has_errors() {
      self.env.restore(env_snapshot)
      self.funcs.restore(funcs_snapshot)
      self.names = names_snapshot
    }
  }

  ReplOutcome::new(value, diagnostics, statement_count, binding_name, function_name)
}

/// REPL 输入命令。
pub enum ReplCommand {
  Input(String)
  Help
  Quit
  Clear
  Env
  Type(String)
  Unknown(String)
}

/// 解析 REPL 输入，识别 `:` 前缀命令。
pub fn parse_repl_command(line : String) -> ReplCommand {
  let text = line.trim().replace(old="\u{feff}", new="").trim().to_owned()
  if text == ":help" || text == ":?" {
    Help
  } else if text == ":quit" || text == ":exit" {
    Quit
  } else if text == ":clear" {
    Clear
  } else if text == ":env" {
    Env
  } else if text.has_prefix(":type ") {
    Type(text[6:].trim().to_owned())
  } else if text.has_prefix(":") {
    Unknown(text)
  } else {
    Input(text)
  }
}

/// REPL 启动横幅。
pub fn repl_banner() -> String {
  product_name() + " REPL " + product_version() + " - type :help for commands\n"
}

/// REPL 帮助文本。
pub fn repl_help_text() -> String {
  "REPL commands:\n" +
  "  :help          show this help\n" +
  "  :quit          exit the REPL\n" +
  "  :clear         clear variables and functions\n" +
  "  :env           show current bindings\n" +
  "  :type <expr>   infer expression type\n" +
  "Enter a DSL expression or statement to evaluate it.\n"
}

/// 推断输入表达式的类型，非表达式输入返回 "Statement"。
pub fn ReplSession::type_of_source(self : ReplSession, source : String) -> String {
  let tokens = tokenize(source)
  let parsed = parse_tokens_with_diagnostics(tokens)
  if parsed.stmts.length() == 0 {
    return "Unknown"
  }
  match parsed.stmts[0] {
    ExprStmt(expr) => {
      let bindings : Array[(String, String)] = []
      for name in self.env.binding_names() {
        match self.env.get(name) {
          Some(value) => bindings.push((name, value.type_name()))
          None => ()
        }
      }
      semantic_type_of_expr(expr, bindings, self.funcs)
    }
    _ => "Statement"
  }
}

/// 渲染 REPL 求值结果。
pub fn render_repl_outcome(outcome : ReplOutcome) -> String {
  if !outcome.success() {
    outcome.diagnostics_text()
  } else if outcome.function_name.length() > 0 {
    "defined function " + outcome.function_name + "\n"
  } else if outcome.binding_name.length() > 0 {
    outcome.binding_name + " = " + outcome.value_text() + "\n"
  } else if outcome.statement_count > 0 {
    "=> " + outcome.value_text() + "\n"
  } else {
    ""
  }
}

/// 渲染当前会话绑定。
pub fn render_repl_env(session : ReplSession) -> String {
  let names = session.binding_names()
  if names.length() == 0 {
    return "(no bindings)\n"
  }
  let mut out = ""
  for name in names {
    out = out + name + " = " + session.binding_text(name) + "\n"
  }
  out
}
