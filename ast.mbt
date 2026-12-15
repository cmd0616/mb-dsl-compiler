// 抽象语法树：表达式 Expr 与语句 Stmt

/// 源码中的类型注解，支持 Array[T] 泛型元素类型。
#derive(Eq)
pub enum TypeAnn {
  Unknown
  TInt
  TBool
  TString
  TArray(TypeAnn)
  TNamed(String)
  TVar(String)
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

/// 构造元素类型未知的 Array 注解（兼容旧 API）。
pub fn TypeAnn::array_type() -> TypeAnn {
  TArray(Unknown)
}

/// 构造带元素类型的 Array 注解。
pub fn TypeAnn::array_of(element : TypeAnn) -> TypeAnn {
  TArray(element)
}

/// 构造命名类型注解（struct 名）。
pub fn TypeAnn::named(name : String) -> TypeAnn {
  TNamed(name)
}

/// 构造类型变量注解（泛型函数参数）。
pub fn TypeAnn::var_(name : String) -> TypeAnn {
  TVar(name)
}

/// 是否为类型变量。
pub fn TypeAnn::is_var(self : TypeAnn) -> Bool {
  match self {
    TVar(_) => true
    _ => false
  }
}

/// 是否为无注解类型。
pub fn TypeAnn::is_unknown(self : TypeAnn) -> Bool {
  self == Unknown
}

/// 类型注解名称。
pub fn TypeAnn::name(self : TypeAnn) -> String {
  match self {
    Unknown => "Unknown"
    TInt => "Int"
    TBool => "Bool"
    TString => "String"
    TArray(Unknown) => "Array"
    TArray(element) => "Array[" + element.name() + "]"
    TNamed(name) => name
    TVar(name) => name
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
  StructLit(String, Array[(String, Expr)])
  FieldAccess(Expr, String)
}

/// 语句节点。
pub enum Stmt {
  Let(String, TypeAnn, Expr)
  ExprStmt(Expr)
  FunctionDefinition(String, Array[String], Array[Param], TypeAnn, Expr)
  StructDefinition(String, Array[Param])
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

/// 构造结构体字面量表达式。
pub fn Expr::struct_lit(name : String, fields : Array[(String, Expr)]) -> Expr {
  StructLit(name, fields)
}

/// 构造字段访问表达式。
pub fn Expr::field(obj : Expr, name : String) -> Expr {
  FieldAccess(obj, name)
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

fn untyped_params(params : Array[String]) -> Array[Param] {
  let result : Array[Param] = []
  for param in params {
    result.push(Param::untyped(param))
  }
  result
}

/// 构造函数定义语句（无注解参数与返回值，兼容旧 API）。
pub fn Stmt::function(name : String, params : Array[String], body : Expr) -> Stmt {
  FunctionDefinition(name, [], untyped_params(params), Unknown, body)
}

/// 构造函数定义语句（带参数注解，无返回注解）。
pub fn Stmt::function_typed(name : String, params : Array[Param], body : Expr) -> Stmt {
  FunctionDefinition(name, [], params, Unknown, body)
}

/// 构造函数定义语句（带参数与返回注解）。
pub fn Stmt::function_with_return(
  name : String,
  params : Array[Param],
  return_type : TypeAnn,
  body : Expr,
) -> Stmt {
  FunctionDefinition(name, [], params, return_type, body)
}

/// 构造泛型函数定义语句。
pub fn Stmt::function_generic(
  name : String,
  type_params : Array[String],
  params : Array[Param],
  return_type : TypeAnn,
  body : Expr,
) -> Stmt {
  FunctionDefinition(name, type_params, params, return_type, body)
}

/// 构造结构体声明语句。
pub fn Stmt::struct_def(name : String, fields : Array[Param]) -> Stmt {
  StructDefinition(name, fields)
}

/// 顶层程序：模块名、导入列表、语句与声明为 pub 的名字。
pub struct Program {
  module_name : String
  imports : Array[String]
  stmts : Array[Stmt]
  exports : Array[String]
}

/// 创建未声明模块的 Program（兼容单文件场景）。
pub fn Program::new(stmts : Array[Stmt]) -> Program {
  { module_name: "", imports: [], stmts: stmts, exports: [] }
}

/// 创建带完整模块信息的 Program。
pub fn Program::with_module(
  module_name : String,
  imports : Array[String],
  stmts : Array[Stmt],
  exports : Array[String],
) -> Program {
  { module_name: module_name, imports: imports, stmts: stmts, exports: exports }
}

/// 是否声明了模块名。
pub fn Program::has_module(self : Program) -> Bool {
  self.module_name.length() > 0
}

/// 名称是否声明为 pub。
pub fn Program::is_export(self : Program, name : String) -> Bool {
  for item in self.exports {
    if item == name {
      return true
    }
  }
  false
}
