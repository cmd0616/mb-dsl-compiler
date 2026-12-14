// mb-dsl-compiler 命令行入口
// 运行：moon run cmd/main -- --help
// 示例：moon run cmd/main -- eval "1 + 2 * 3" --json
// 构建：moon run cmd/main -- build ./examples/modules main
// 交互：moon run cmd/main -- repl

async fn build_from_dir(request : @compiler.CliRequest) -> @compiler.CliOutcome raise {
  let dir = request.expression
  let sources : Array[@compiler.SourceFile] = []
  let files = @fs.readdir(dir)
  for file in files {
    if file.has_suffix(".dsl") || file.has_suffix(".mbt") {
      let source = @fs.read_text(dir + "/" + file)
      sources.push(@compiler.SourceFile::new(file, source))
    }
  }
  @compiler.execute_build(request, sources)
}

async fn run_repl() -> Unit raise {
  let session = @compiler.ReplSession::new()
  @stdio.stdout.text.write(@compiler.repl_banner())
  while @stdio.stdin.text.read_line() is Some(raw_line) {
    let line = raw_line.to_string()
    match @compiler.parse_repl_command(line) {
      Quit => break
      Help => @stdio.stdout.text.write(@compiler.repl_help_text())
      Clear => {
        session.clear()
        @stdio.stdout.text.write("session cleared\n")
      }
      Env => @stdio.stdout.text.write(@compiler.render_repl_env(session))
      Type(source) => @stdio.stdout.text.write(session.type_of_source(source) + "\n")
      Unknown(command) => @stdio.stdout.text.write("unknown command: " + command + "\n")
      Input(source) => {
        if source.length() > 0 {
          let outcome = session.eval(source)
          @stdio.stdout.text.write(@compiler.render_repl_outcome(outcome))
        }
      }
    }
  }
  @stdio.stdout.text.write("bye\n")
}

async fn main {
  let argv = @env.args()
  match @compiler.parse_cli(argv) {
    None => {
      @stdio.stderr.text.write(@compiler.render_cli_error("invalid command line arguments"))
      exit_usage()
    }
    Some(request) => {
      if request.command == @compiler.CliCommand::repl() {
        try run_repl() catch {
          _ => @stdio.stderr.text.write("repl failed to read input\n")
        }
      } else {
        let outcome = if request.command == @compiler.CliCommand::build() {
          try build_from_dir(request) catch {
            _ => @compiler.CliOutcome::new(
              "failed to read source directory: " + request.expression,
              @compiler.CliStatus::compile_error(),
            )
          }
        } else {
          @compiler.execute_request_detailed(request)
        }
        @stdio.stdout.text.write(outcome.output)
        if outcome.status == @compiler.CliStatus::compile_error() {
          exit_compile_error()
        }
      }
    }
  }
}
