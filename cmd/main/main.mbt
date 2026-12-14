// mb-dsl-compiler 命令行入口
// 运行：moon run cmd/main -- --help
// 示例：moon run cmd/main -- eval "1 + 2 * 3" --json
// 构建：moon run cmd/main -- build ./examples/main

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

async fn main {
  let argv = @env.args()
  match @compiler.parse_cli(argv) {
    None => {
      @stdio.stderr.text.write(@compiler.render_cli_error("invalid command line arguments"))
      exit_usage()
    }
    Some(request) => {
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
