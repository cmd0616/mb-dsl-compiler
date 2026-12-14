// 抽象语法树：表达式 Expr 与语句 Stmt

/// 源码中的类型注解。
#derive(Eq)
pub enum TypeAnn {
  Unknown
  TInt
  TBool
  TString
  TArray
}

/// 构造无注解类型。
pub fn TypeAnn::unknown() -> TypeAnn {
  Unknown
}

/// 构造 Int 注解。
pub fn TypeAnn::int_type() -> TypeAnn {
  TInt
}

/// 构造 Bool 注解。
pub fn TypeAnn::bool_type() -> TypeAnn {
  TBool
}

/// 构造 String 注解。
pub fn TypeAnn::string_type() -> TypeAnn {
  TString
}

/// 构造 Array 注解。
pub fn TypeAnn::array_type() -> TypeAnn {
  TArray
}

/// 类型注解名称。
pub fn TypeAnn::name(self : TypeAnn) -> String {
  match self {
    Unknown => "Unknown"
    TInt => "Int"
    TBool => "Bool"
    TString => "String"
    TArray => "Array"
  }
}

/// 函数参数：名称与可选类型注解。
#derive(Eq)
pub struct Param {
  name : String
  ty : TypeAnn
}

/// 创建带注解的参数。
pub fn Param::new(name : String, ty : TypeAnn) -> Param {
  { name: name, ty: ty }
}

/// 创建无注解参数（兼容旧 API）。
pub fn Param::untyped(name : String) -> Param {
  { name: name, ty: Unknown }
}

/// 表达式节点。
pub enum Expr {
  Num(Int)
  BoolLit(Bool)
  StringLit(String)
  ArrayLit(Array[Expr])
  Var(String)
  Binary(String, Expr, Expr)
  Compare(String, Expr, Expr)
  If(Expr, Expr, Expr)
  Call(String, Array[Expr])
}

/// 语句节点。
pub enum Stmt {
  Let(String, TypeAnn, Expr)
  ExprStmt(Expr)
  FunctionDefinition(String, Array[Param], Expr)
}

/// 构造整数字面量表达式。
pub fn Expr::num(n : Int) -> Expr {
  Num(n)
}

/// 构造布尔字面量表达式。
pub fn Expr::bool(b : Bool) -> Expr {
  BoolLit(b)
}

/// 构造字符串字面量表达式。
pub fn Expr::string(text : String) -> Expr {
  StringLit(text)
}

/// 构造数组字面量表达式。
pub fn Expr::array(items : Array[Expr]) -> Expr {
  ArrayLit(items)
}

/// 构造变量表达式。
pub fn Expr::variable(name : String) -> Expr {
  Var(name)
}

/// 构造二元运算表达式。
pub fn Expr::binary(op : String, lhs : Expr, rhs : Expr) -> Expr {
  Binary(op, lhs, rhs)
}

/// 构造比较表达式。
pub fn Expr::if_expr(cond : Expr, then_e : Expr, else_e : Expr) -> Expr {
  If(cond, then_e, else_e)
}

/// 构造调用表达式。
pub fn Expr::call(name : String, args : Array[Expr]) -> Expr {
  Call(name, args)
}

/// 构造 let 语句（无注解）。
pub fn Stmt::let_(name : String, value : Expr) -> Stmt {
  Let(name, Unknown, value)
}

/// 构造带类型注解的 let 语句。
pub fn Stmt::let_typed(name : String, ty : TypeAnn, value : Expr) -> Stmt {
  Let(name, ty, value)
}

/// 构造表达式语句。
pub fn Stmt::expr_stmt(expr : Expr) -> Stmt {
  ExprStmt(expr)
}

/// 构造函数定义语句（无注解参数，兼容旧 API）。
pub fn Stmt::function(name : String, params : Array[String], body : Expr) -> Stmt {
  let typed : Array[Param] = []
  for param in params {
    typed.push(Param::untyped(param))
  }
  FunctionDefinition(name, typed, body)
}

/// 构造函数定义语句（带类型注解参数）。
pub fn Stmt::function_typed(name : String, params : Array[Param], body : Expr) -> Stmt {
  FunctionDefinition(name, params, body)
}
