// 内置函数库：为表达式语言提供常用数学与数组操作

/// 内置函数注册表。
pub struct BuiltinTable {
  names : Array[String]
}

/// 创建内置函数表并注册所有内置函数。
pub fn BuiltinTable::new() -> BuiltinTable {
  let names : Array[String] = ["abs", "max", "min", "sum", "len", "first", "last"]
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

/// 调用单参数内置函数，未知函数返回原值。
pub fn call_unary(name : String, arg : Value) -> Value {
  match name {
    "abs" => Value::int(abs_int(arg.as_int()))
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
