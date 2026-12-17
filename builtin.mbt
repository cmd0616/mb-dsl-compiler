// 内置函数库：为表达式语言提供常用数学、字符串与数组操作

/// 内置函数注册表。
pub struct BuiltinTable {
  names : Array[String]
}

/// 创建内置函数表并注册所有内置函数。
pub fn BuiltinTable::new() -> BuiltinTable {
  let names : Array[String] = ["abs", "max", "min", "sum", "sum_array", "len", "first", "last"]
  { names: names }
}

/// 查询内置函数是否存在。
pub fn BuiltinTable::has(self : BuiltinTable, name : String) -> Bool {
  let mut found = false
  let mut i = 0
  while i < self.names.length() {
    if self.names[i] == name {
      found = true
    }
    i += 1
  }
  found
}

/// 获取内置函数数量。
pub fn BuiltinTable::count(self : BuiltinTable) -> Int {
  self.names.length()
}

/// 获取第 index 个内置函数名。
pub fn BuiltinTable::at(self : BuiltinTable, index : Int) -> String {
  if index >= 0 && index < self.names.length() {
    self.names[index]
  } else {
    ""
  }
}

/// 内置函数期望参数数量；未知函数返回 -1。
pub fn builtin_arity(name : String) -> Int {
  match name {
    "abs" => 1
    "len" => 1
    "first" => 1
    "last" => 1
    "max" => 2
    "min" => 2
    "sum" => 2
    "sum_array" => 1
    _ => -1
  }
}

/// 内置函数参数类别；各后端负责映射到自身类型表示。
pub fn builtin_param_category(name : String) -> String {
  match name {
    "len" => "unknown"
    "first" => "array"
    "last" => "array"
    "sum_array" => "array"
    _ => "int"
  }
}

/// 内置函数返回值类别；element 表示数组元素类型。
pub fn builtin_result_category(name : String) -> String {
  match name {
    "first" => "element"
    "last" => "element"
    _ => "int"
  }
}

/// 内置函数对应的 codegen helper；空字符串表示直接调用同名函数。
pub fn builtin_helper_name(name : String) -> String {
  match name {
    "abs" => "mb_abs"
    "max" => "mb_max"
    "min" => "mb_min"
    "sum" => "mb_sum"
    "sum_array" => "mb_sum_array"
    "len" => "mb_len_generic"
    "first" => "mb_first_generic"
    "last" => "mb_last_generic"
    _ => ""
  }
}

/// 内置函数在参数为 String 时专用的 codegen helper；空字符串表示沿用通用 helper。
pub fn builtin_string_helper_name(name : String) -> String {
  match name {
    "len" => "mb_len_string"
    _ => ""
  }
}

/// 判断名称是否为内置函数。
pub fn is_builtin(name : String) -> Bool {
  builtin_arity(name) >= 0
}

/// 调用内置函数，参数数量错误返回 Int(0)。
pub fn call_builtin(name : String, args : Array[Value]) -> Value {
  match builtin_arity(name) {
    1 => {
      if args.length() == 1 {
        call_unary(name, args[0])
      } else {
        Value::int(0)
      }
    }
    2 => {
      if args.length() == 2 {
        call_binary(name, args[0], args[1])
      } else {
        Value::int(0)
      }
    }
    _ => Value::int(0)
  }
}

/// 调用单参数内置函数，未知函数返回原值。
pub fn call_unary(name : String, arg : Value) -> Value {
  match name {
    "abs" => Value::int(abs_int(arg.as_int()))
    "sum_array" => Value::int(sum_values(arg.as_array()))
    "len" => {
      let n = match arg {
        ArrayVal(items) => items.length()
        StringVal(s) => s.length()
        _ => 0
      }
      Value::int(n)
    }
    "first" => {
      let items = arg.as_array()
      if items.length() > 0 { items[0] } else { Value::int(0) }
    }
    "last" => {
      let items = arg.as_array()
      if items.length() > 0 { items[items.length() - 1] } else { Value::int(0) }
    }
    _ => arg
  }
}

/// 调用双参数内置函数，未知函数返回第一个参数。
pub fn call_binary(name : String, lhs : Value, rhs : Value) -> Value {
  match name {
    "max" => Value::int(max_int(lhs.as_int(), rhs.as_int()))
    "min" => Value::int(min_int(lhs.as_int(), rhs.as_int()))
    "sum" => Value::int(lhs.as_int() + rhs.as_int())
    _ => lhs
  }
}

/// 整数绝对值。
pub fn abs_int(n : Int) -> Int {
  if n < 0 { -n } else { n }
}

/// 两数较大值。
pub fn max_int(a : Int, b : Int) -> Int {
  if a > b { a } else { b }
}

/// 两数较小值。
pub fn min_int(a : Int, b : Int) -> Int {
  if a < b { a } else { b }
}

/// 数组求和。
pub fn sum_array(items : Array[Int]) -> Int {
  let mut total = 0
  for item in items {
    total += item
  }
  total
}

fn sum_values(values : Array[Value]) -> Int {
  let items : Array[Int] = []
  for value in values {
    items.push(value.as_int())
  }
  sum_array(items)
}

/// 数组求最大值，空数组返回 0。
pub fn max_array(items : Array[Int]) -> Int {
  if items.length() == 0 {
    return 0
  }
  let mut best = items[0]
  let mut i = 1
  while i < items.length() {
    if items[i] > best {
      best = items[i]
    }
    i += 1
  }
  best
}

/// 数组反转，返回新数组。
pub fn reverse_array(items : Array[Int]) -> Array[Int] {
  let result : Array[Int] = []
  let mut i = items.length() - 1
  while i >= 0 {
    result.push(items[i])
    i -= 1
  }
  result
}

/// 判断整数是否为偶数。
pub fn is_even(n : Int) -> Bool {
  n % 2 == 0
}

/// 判断整数是否为奇数。
pub fn is_odd(n : Int) -> Bool {
  n % 2 != 0
}

/// 整数幂（非负指数）。
pub fn pow_int(base : Int, exp : Int) -> Int {
  if exp <= 0 {
    return 1
  }
  let mut result = 1
  let mut i = 0
  while i < exp {
    result *= base
    i += 1
  }
  result
}
