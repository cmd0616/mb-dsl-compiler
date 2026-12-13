// mb-dsl-compiler 命令行入口
// 运行：moon run cmd/main -- --help
// 示例：moon run cmd/main -- eval "1 + 2 * 3" --json

async fn main {
  let argv = @env.args()
  match @compiler.parse_cli(argv) {
    None => {
      @stdio.stderr.text.write(@compiler.render_cli_error("invalid command line arguments"))
      exit_usage()
    }
    Some(request) => {
      let outcome = @compiler.execute_request_detailed(request)
      @stdio.stdout.text.write(outcome.output)
      if outcome.status == @compiler.CliStatus::compile_error() {
        exit_compile_error()
      }
    }
  }
}
