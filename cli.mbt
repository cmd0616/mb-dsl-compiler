// 产品化 CLI 契约：命令、参数解析与结果渲染（纯函数，不依赖平台 IO）。

/// CLI 命令。
#derive(Eq)
pub enum CliCommand {
  Eval
  Check
  Codegen
  Format
  Build
  Repl
  Help
  Version
}

/// 构造求值命令。
pub fn CliCommand::eval() -> CliCommand {
  Eval
}

/// 构造检查命令。
pub fn CliCommand::check() -> CliCommand {
  Check
}

/// 构造代码生成命令。
pub fn CliCommand::codegen() -> CliCommand {
  Codegen
}

/// 构造格式化命令。
pub fn CliCommand::format() -> CliCommand {
  Format
}

/// 构造多文件构建命令。
pub fn CliCommand::build() -> CliCommand {
  Build
}

/// 构造 REPL 命令。
pub fn CliCommand::repl() -> CliCommand {
  Repl
}

/// 构造帮助命令。
pub fn CliCommand::help() -> CliCommand {
  Help
}

/// 构造版本命令。
pub fn CliCommand::version() -> CliCommand {
  Version
}

/// 命令名。
pub fn CliCommand::name(self : CliCommand) -> String {
  match self {
    Eval => "eval"
    Check => "check"
    Codegen => "codegen"
    Format => "format"
    Build => "build"
    Repl => "repl"
    Help => "help"
    Version => "version"
  }
}

/// 输出格式。
#derive(Eq)
pub enum OutputFormat {
  Text
  Json
}

/// 构造文本输出。
pub fn OutputFormat::text() -> OutputFormat {
  Text
}

/// 构造 JSON 风格输出。
pub fn OutputFormat::json() -> OutputFormat {
  Json
}

/// 输出格式名。
pub fn OutputFormat::name(self : OutputFormat) -> String {
  match self {
    Text => "text"
    Json => "json"
  }
}

/// CLI 请求。
#derive(Eq)
pub struct CliRequest {
  command : CliCommand
  expression : String
  no_check : Bool
  no_optimize : Bool
  output : OutputFormat
  entry : String
}

/// 创建 CLI 请求。
pub fn CliRequest::new(
  command : CliCommand,
  expression : String,
  no_check : Bool,
  no_optimize : Bool,
  output : OutputFormat,
) -> CliRequest {
  {
    command: command,
    expression: expression,
    no_check: no_check,
    no_optimize: no_optimize,
    output: output,
    entry: "",
  }
}

/// 创建多文件构建请求：expression 为源码目录，entry 为入口模块名。
pub fn CliRequest::for_build(
  path : String,
  entry : String,
  output : OutputFormat,
) -> CliRequest {
  {
    command: Build,
    expression: path,
    no_check: false,
    no_optimize: false,
    output: output,
    entry: entry,
  }
}

/// 默认表达式。
pub fn default_expression() -> String {
  "let x = 2 + 3; x * 2"
}

fn command_from_text(text : String) -> CliCommand? {
  match text {
    "eval" => Some(Eval)
    "check" => Some(Check)
    "codegen" => Some(Codegen)
    "format" => Some(Format)
    "build" => Some(Build)
    "repl" => Some(Repl)
    "help" => Some(Help)
    "--help" => Some(Help)
    "-h" => Some(Help)
    "version" => Some(Version)
    "--version" => Some(Version)
    "-V" => Some(Version)
    "diagnostics" => Some(Help)
    _ => None
  }
}

/// 解析命令行参数。
pub fn parse_cli(args : Array[String]) -> CliRequest? {
  let mut command : CliCommand = Eval
  let mut expression = ""
  let mut entry = ""
  let mut no_check = false
  let mut no_optimize = false
  let mut output = Text
  let mut explicit_command = false
  let mut i = 0

  if args.length() > 0 {
    match command_from_text(args[0]) {
      Some(parsed) => {
        command = parsed
        explicit_command = true
        i += 1
      }
      None => {
        if args[0].has_prefix("--") {
          return None
        }
        if args[0].contains("/") || args[0].contains("\\") || args[0].has_suffix(".exe") {
          i = 1
        }
      }
    }
  }

  while i < args.length() {
    let arg = args[i]
    if command != Build && command != Repl {
      match command_from_text(arg) {
        Some(parsed) => {
          if expression.length() == 0 || parsed == Help || parsed == Version {
            command = parsed
            explicit_command = true
            i += 1
            continue
          }
        }
        None => ()
      }
    }
    if arg == "--no-check" {
      no_check = true
      i += 1
    } else if arg == "--no-optimize" {
      no_optimize = true
      i += 1
    } else if arg == "--json" {
      output = Json
      i += 1
    } else if arg == "--text" {
      output = Text
      i += 1
    } else if arg.has_prefix("--") {
      return None
    } else if command == Build {
      if expression.length() == 0 {
        expression = arg
        i += 1
      } else if entry.length() == 0 {
        entry = arg
        i += 1
      } else {
        return None
      }
    } else if command == Repl {
      return None
    } else if expression.length() == 0 {
      expression = arg
      i += 1
    } else {
      return None
    }
  }

  if expression.length() == 0 && command != Help && command != Version && command != Build && command != Repl {
    expression = default_expression()
  }

  if !explicit_command && args.length() == 0 {
    command = Eval
  }

  if command == Build {
    if expression.length() == 0 {
      return None
    }
    if entry.length() == 0 {
      entry = "main"
    }
    return Some(CliRequest::for_build(expression, entry, output))
  }

  Some(CliRequest::new(command, expression, no_check, no_optimize, output))
}

/// 帮助文本。
pub fn help_text() -> String {
  "mb-dsl-compiler - small expression DSL compiler\n\n" +
  "Usage:\n" +
  "  moon run cmd/main -- [command] [expression] [options]\n" +
  "  moon run cmd/main -- build <source-dir> [entry-module] [options]\n\n" +
  "Commands:\n" +
  "  eval       evaluate expression (default)\n" +
  "  check      run lexer, parser and static checks\n" +
  "  codegen    emit generated MoonBit source\n" +
  "  format     format source to canonical text\n" +
  "  build      compile a directory of .dsl modules (default entry: main)\n" +
  "  repl       start an interactive session with persistent bindings\n" +
  "  help       show this help\n" +
  "  version    show version\n\n" +
  "Options:\n" +
  "  --no-check      skip static checks\n" +
  "  --no-optimize   skip constant folding\n" +
  "  --json          emit JSON-like report\n" +
  "  --text          emit text report (default)\n"
}

/// 版本文本。
pub fn version_text() -> String {
  "mb-dsl-compiler 0.7.0\n"
}

/// 请求摘要。
pub fn request_summary(request : CliRequest) -> String {
  "command=" + request.command.name() +
  " expression=" + request.expression +
  " check=" + (if request.no_check { "off" } else { "on" }) +
  " optimize=" + (if request.no_optimize { "off" } else { "on" }) +
  " format=" + request.output.name()
}

/// 依据请求生成编译配置。
pub fn config_of(request : CliRequest) -> CompileConfig {
  if request.no_check && request.no_optimize {
    CompileConfig::fast()
  } else if request.no_check {
    CompileConfig::optimize_only()
  } else if request.no_optimize {
    CompileConfig::check_only()
  } else {
    CompileConfig::default()
  }
}

fn escape_json(text : String) -> String {
  let mut out = ""
  for ch in text.to_array() {
    if ch == '"' {
      out = out + "\\\""
    } else if ch == '\n' {
      out = out + "\\n"
    } else {
      out = out + ch.to_string()
    }
  }
  out
}

/// 渲染 JSON 风格编译结果。
pub fn render_result_json(request : CliRequest, result : CompileResult) -> String {
  "{\"command\":\"" + request.command.name() +
  "\",\"success\":" + result.success().to_string() +
  ",\"value\":\"" + escape_json(result.value.to_text()) +
  "\",\"diagnostics\":" + result.diagnostics.len().to_string() +
  ",\"errors\":" + result.diagnostics.error_count().to_string() +
  ",\"optimized\":" + result.optimized.to_string() +
  ",\"code\":\"" + escape_json(result.code) + "\"}"
}

/// 渲染文本编译结果。
pub fn render_result_text(request : CliRequest, result : CompileResult) -> String {
  let mut out = "command: " + request.command.name() + "\n"
  out = out + "source: " + request.expression + "\n"
  out = out + "success: " + result.success().to_string() + "\n"
  out = out + "value: " + result.value.to_text() + "\n"
  out = out + "diagnostics: " + result.diagnostics.len().to_string() +
    " (errors: " + result.diagnostics.error_count().to_string() + ")\n"
  if result.diagnostics.len() > 0 {
    out = out + render_compact_diagnostics(result.diagnostics, request.expression)
  }
  if request.command == Codegen {
    out = out + "code:\n" + result.code
  }
  out
}

/// 渲染编译结果。
pub fn render_result(request : CliRequest, result : CompileResult) -> String {
  match request.output {
    Text => render_result_text(request, result)
    Json => render_result_json(request, result)
  }
}

/// 渲染 CLI 错误。
pub fn render_cli_error(message : String) -> String {
  "error[ECLI]: " + message + "\n"
}

/// CLI 执行状态。
#derive(Eq)
pub enum CliStatus {
  Ok
  CompileError
}

/// 构造成功状态。
pub fn CliStatus::ok() -> CliStatus {
  Ok
}

/// 构造编译错误状态。
pub fn CliStatus::compile_error() -> CliStatus {
  CompileError
}

/// CLI 执行结果。
#derive(Eq)
pub struct CliOutcome {
  output : String
  status : CliStatus
}

/// 创建 CLI 执行结果。
pub fn CliOutcome::new(output : String, status : CliStatus) -> CliOutcome {
  { output: output, status: status }
}

/// 渲染多文件构建结果。
pub fn render_build(request : CliRequest, project : ProjectResult) -> String {
  if request.output == Json {
    "{\"command\":\"build\",\"entry\":\"" + escape_json(request.entry) +
    "\",\"modules\":" + project.graph.len().to_string() +
    ",\"success\":" + project.result.success().to_string() +
    ",\"value\":\"" + escape_json(project.result.value.to_text()) +
    "\",\"diagnostics\":" + project.result.diagnostics.len().to_string() +
    ",\"errors\":" + project.result.diagnostics.error_count().to_string() +
    ",\"code\":\"" + escape_json(project.result.code) + "\"}\n"
  } else {
    let mut out = "build entry: " + request.entry + "\n"
    out = out + "modules: " + project.graph.len().to_string() + "\n"
    out = out + "success: " + project.result.success().to_string() + "\n"
    out = out + "value: " + project.result.value.to_text() + "\n"
    if project.result.diagnostics.len() > 0 {
      out = out + project.result.diagnostics.format_all()
    }
    out = out + project.result.code
    out
  }
}

/// 执行多文件构建请求（源文件由调用方读取）。
pub fn execute_build(request : CliRequest, sources : Array[SourceFile]) -> CliOutcome {
  let project = build_project(sources, request.entry, config_of(request))
  let status = if project.result.success() { Ok } else { CompileError }
  CliOutcome::new(render_build(request, project), status)
}

/// 执行 CLI 请求并返回输出文本。
pub fn execute_request(request : CliRequest) -> String {
  execute_request_detailed(request).output
}

/// 执行 CLI 请求并返回结构化结果。
pub fn execute_request_detailed(request : CliRequest) -> CliOutcome {
  match request.command {
    Help => CliOutcome::new(help_text(), Ok)
    Version => CliOutcome::new(version_text(), Ok)
    Build => CliOutcome::new(
      "build requires source files; call execute_build with loaded sources\n",
      CompileError,
    )
    Repl => CliOutcome::new(repl_help_text(), Ok)
    Format => {
      let result = compile(request.expression, CompileConfig::check_only())
      if result.diagnostics.has_errors() {
        CliOutcome::new(render_diagnostics(result.diagnostics, request.expression), CompileError)
      } else {
        CliOutcome::new(format_source(request.expression, FormatOptions::default()), Ok)
      }
    }
    _ => {
      let result = compile(request.expression, config_of(request))
      let status = if result.success() { Ok } else { CompileError }
      CliOutcome::new(render_result(request, result), status)
    }
  }
}
