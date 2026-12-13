// 进程退出码封装：native 目标调用 C exit，其他目标记录为无操作。

#cfg(target="native")
extern "c" fn exit_with(code : Int32) = "exit"

#cfg(not(target="native"))
fn exit_with(code : Int32) -> Unit {
  let _ = code
  ()
}

/// 成功退出。
pub fn exit_ok() -> Unit {
  exit_with(0)
}

/// 用法或参数错误。
pub fn exit_usage() -> Unit {
  exit_with(2)
}

/// 编译或诊断错误。
pub fn exit_compile_error() -> Unit {
  exit_with(1)
}
