// 函数定义与调用：为表达式语言增加自定义函数支持

/// 函数定义：名称 + 参数列表 + 函数体。
pub struct FunctionDef {
  name : String
  type_params : Array[String]
  params : Array[Param]
  return_type : TypeAnn
  body : Expr
}

/// 创建函数定义（无注解参数，兼容旧 API）。
pub fn FunctionDef::new(name : String, params : Array[String], body : Expr) -> FunctionDef {
  let typed : Array[Param] = []
  for param in params {
    typed.push(Param::untyped(param))
  }
  { name: name, type_params: [], params: typed, return_type: TypeAnn::unknown(), body: body }
}

/// 创建带注解参数的函数定义。
pub fn FunctionDef::typed(name : String, params : Array[Param], body : Expr) -> FunctionDef {
  { name: name, type_params: [], params: params, return_type: TypeAnn::unknown(), body: body }
}

/// 创建带参数与返回注解的函数定义。
pub fn FunctionDef::with_return(
  name : String,
  params : Array[Param],
  return_type : TypeAnn,
  body : Expr,
) -> FunctionDef {
  { name: name, type_params: [], params: params, return_type: return_type, body: body }
}

/// 创建泛型函数定义。
pub fn FunctionDef::generic(
  name : String,
  type_params : Array[String],
  params : Array[Param],
  return_type : TypeAnn,
  body : Expr,
) -> FunctionDef {
  { name: name, type_params: type_params, params: params, return_type: return_type, body: body }
}

/// 是否为泛型函数。
pub fn FunctionDef::is_generic(self : FunctionDef) -> Bool {
  self.type_params.length() > 0
}

/// 参数数量。
pub fn FunctionDef::arity(self : FunctionDef) -> Int {
  self.params.length()
}

/// 函数表：按名称注册与查找函数。
pub struct FunctionTable {
  mut functions : Map[String, FunctionDef]
  mut names : Array[String]
}

/// 创建空函数表。
pub fn FunctionTable::new() -> FunctionTable {
  { functions: Map([]), names: [] }
}

/// 已注册函数名（按定义顺序）。
pub fn FunctionTable::binding_names(self : FunctionTable) -> Array[String] {
  self.names.copy()
}

/// 从语句数组构建函数表。
pub fn FunctionTable::from_stmts(stmts : Array[Stmt]) -> FunctionTable {
  let table = FunctionTable::new()
  for stmt in stmts {
    match stmt {
      FunctionDefinition(name, type_params, params, return_type, body) => {
        table.register(FunctionDef::generic(name, type_params, params, return_type, body))
      }
      _ => ()
    }
  }
  table
}

/// 注册函数。
pub fn FunctionTable::register(self : FunctionTable, func : FunctionDef) -> Unit {
  if !self.functions.contains(func.name) {
    self.names.push(func.name)
  }
  self.functions[func.name] = func
}

/// 查找函数。
pub fn FunctionTable::lookup(self : FunctionTable, name : String) -> FunctionDef? {
  self.functions.get(name)
}

/// 函数是否存在。
pub fn FunctionTable::has(self : FunctionTable, name : String) -> Bool {
  match self.functions.get(name) {
    Some(_) => true
    None => false
  }
}

/// 函数数量。
pub fn FunctionTable::count(self : FunctionTable) -> Int {
  self.functions.length()
}

/// 复制函数表，用于原子事务测试。
pub fn FunctionTable::snapshot(self : FunctionTable) -> FunctionTable {
  { functions: self.functions.copy(), names: self.names.copy() }
}

/// 用快照恢复函数表。
pub fn FunctionTable::restore(self : FunctionTable, snapshot : FunctionTable) -> Unit {
  self.functions = snapshot.functions
  self.names = snapshot.names.copy()
}

/// 校验调用参数数量是否匹配。
pub fn FunctionTable::validate_call(self : FunctionTable, name : String, arg_count : Int) -> Bool {
  let func = self.lookup(name)
  match func {
    Some(f) => f.arity() == arg_count
    None => false
  }
}

/// 调用记录：函数名与实参列表。
pub struct CallSite {
  name : String
  args : Array[Expr]
}

/// 创建调用记录。
pub fn CallSite::new(name : String, args : Array[Expr]) -> CallSite {
  { name: name, args: args }
}

/// 调用实参数量。
pub fn CallSite::arg_count(self : CallSite) -> Int {
  self.args.length()
}

/// 递归收集表达式中的所有函数调用名。
pub fn collect_calls(expr : Expr, result : Array[String]) -> Unit {
  match expr {
    Num(_) | BoolLit(_) | StringLit(_) | Var(_) => ()
    ArrayLit(items) => {
      for item in items {
        collect_calls(item, result)
      }
    }
    Binary(_, lhs, rhs) => {
      collect_calls(lhs, result)
      collect_calls(rhs, result)
    }
    Compare(_, lhs, rhs) => {
      collect_calls(lhs, result)
      collect_calls(rhs, result)
    }
    If(cond, then_e, else_e) => {
      collect_calls(cond, result)
      collect_calls(then_e, result)
      collect_calls(else_e, result)
    }
    Call(name, args) => {
      result.push(name)
      for arg in args {
        collect_calls(arg, result)
      }
    }
    StructLit(_, fields) => {
      for field in fields {
        collect_calls(field.1, result)
      }
    }
    FieldAccess(obj, _) => collect_calls(obj, result)
  }
}

/// 从语句数组中收集所有函数调用名（去重）。
pub fn calls_in(stmts : Array[Stmt]) -> Array[String] {
  let result : Array[String] = []
  for stmt in stmts {
    match stmt {
      Let(_, _, value) => collect_calls(value, result)
      ExprStmt(expr) => collect_calls(expr, result)
      FunctionDefinition(_, _, _, _, body) => collect_calls(body, result)
      StructDefinition(_, _) => ()
    }
  }
  let unique : Array[String] = []
  for name in result {
    let mut exists = false
    for u in unique {
      if u == name {
        exists = true
      }
    }
    if !exists {
      unique.push(name)
    }
  }
  unique
}

/// 函数依赖检查：所有调用是否都有定义或属于内置函数。
pub fn all_defined(stmts : Array[Stmt], table : FunctionTable) -> Bool {
  let calls = calls_in(stmts)
  for name in calls {
    if !is_builtin(name) && !table.has(name) {
      return false
    }
  }
  true
}
