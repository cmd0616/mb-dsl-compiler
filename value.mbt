// 值类型系统：支持整数、布尔、数组与字符串四种运行时值

/// 运行时值的种类。
#derive(Eq)
pub enum ValueKind {
  IntType
  BoolType
  ArrayType
  StringType
  StructType
}

/// 构造整数类型。
pub fn ValueKind::int_type() -> ValueKind {
  IntType
}

/// 构造布尔类型。
pub fn ValueKind::bool_type() -> ValueKind {
  BoolType
}

/// 构造数组类型。
pub fn ValueKind::array_type() -> ValueKind {
  ArrayType
}

/// 构造字符串类型。
pub fn ValueKind::string_type() -> ValueKind {
  StringType
}

/// 构造结构体类型。
pub fn ValueKind::struct_type() -> ValueKind {
  StructType
}

/// 值的类型名称。
pub fn ValueKind::name(self : ValueKind) -> String {
  match self {
    IntType => "Int"
    BoolType => "Bool"
    ArrayType => "Array"
    StringType => "String"
    StructType => "Struct"
  }
}

/// 运行时值。
#derive(Eq)
pub enum Value {
  IntVal(Int)
  BoolVal(Bool)
  ArrayVal(Array[Value])
  StringVal(String)
  StructVal(String, Array[(String, Value)])
}

/// 构造整数值。
pub fn Value::int(n : Int) -> Value {
  IntVal(n)
}

/// 构造布尔值。
pub fn Value::bool(b : Bool) -> Value {
  BoolVal(b)
}

/// 构造字符串值。
pub fn Value::string(s : String) -> Value {
  StringVal(s)
}

/// 构造数组值。
pub fn Value::array(items : Array[Value]) -> Value {
  ArrayVal(items)
}

/// 构造结构体值。
pub fn Value::struct_val(name : String, fields : Array[(String, Value)]) -> Value {
  StructVal(name, fields)
}

/// 读取结构体字段值，不存在返回 None。
pub fn Value::field(self : Value, name : String) -> Value? {
  match self {
    StructVal(_, fields) => {
      for item in fields {
        if item.0 == name {
          return Some(item.1)
        }
      }
      None
    }
    _ => None
  }
}

/// 结构体类型名，非结构体返回空串。
pub fn Value::struct_name(self : Value) -> String {
  match self {
    StructVal(name, _) => name
    _ => ""
  }
}

/// 值的静态类型名。
pub fn Value::type_name(self : Value) -> String {
  match self {
    IntVal(_) => "Int"
    BoolVal(_) => "Bool"
    StringVal(_) => "String"
    ArrayVal(_) => "Array"
    StructVal(name, _) => name
  }
}

/// 获取值的类型。
pub fn Value::kind(self : Value) -> ValueKind {
  match self {
    IntVal(_) => IntType
    BoolVal(_) => BoolType
    ArrayVal(_) => ArrayType
    StringVal(_) => StringType
    StructVal(_, _) => StructType
  }
}

/// 值的字符串表示。
pub fn Value::to_text(self : Value) -> String {
  match self {
    IntVal(n) => n.to_string()
    BoolVal(b) => b.to_string()
    StringVal(s) => s
    ArrayVal(items) => {
      let mut out = "["
      let mut i = 0
      while i < items.length() {
        if i > 0 {
          out = out + ", "
        }
        out = out + items[i].to_text()
        i += 1
      }
      out = out + "]"
      out
    }
    StructVal(name, fields) => {
      let mut out = name + " { "
      let mut i = 0
      while i < fields.length() {
        if i > 0 {
          out = out + ", "
        }
        out = out + fields[i].0 + ": " + fields[i].1.to_text()
        i += 1
      }
      out = out + " }"
      out
    }
  }
}

/// 取整数值，非整数返回 0。
pub fn Value::as_int(self : Value) -> Int {
  match self {
    IntVal(n) => n
    BoolVal(b) => if b { 1 } else { 0 }
    _ => 0
  }
}

/// 取布尔值：整数非零为真，其余按原值。
pub fn Value::as_bool(self : Value) -> Bool {
  match self {
    BoolVal(b) => b
    IntVal(n) => n != 0
    StringVal(s) => s.length() > 0
    ArrayVal(items) => items.length() > 0
    StructVal(_, _) => true
  }
}

/// 取数组值，非数组返回空数组。
pub fn Value::as_array(self : Value) -> Array[Value] {
  match self {
    ArrayVal(items) => items
    _ => []
  }
}

/// 两值相等比较。
pub fn Value::equal(a : Value, b : Value) -> Bool {
  match (a, b) {
    (IntVal(x), IntVal(y)) => x == y
    (BoolVal(x), BoolVal(y)) => x == y
    (StringVal(x), StringVal(y)) => x == y
    (ArrayVal(xs), ArrayVal(ys)) => {
      if xs.length() != ys.length() {
        return false
      }
      let mut i = 0
      let mut ok = true
      while i < xs.length() {
        if !Value::equal(xs[i], ys[i]) {
          ok = false
        }
        i += 1
      }
      ok
    }
    (StructVal(n1, f1), StructVal(n2, f2)) => {
      if n1 != n2 || f1.length() != f2.length() {
        return false
      }
      let mut ok = true
      let mut i = 0
      while i < f1.length() {
        if f1[i].0 != f2[i].0 || !Value::equal(f1[i].1, f2[i].1) {
          ok = false
        }
        i += 1
      }
      ok
    }
    _ => false
  }
}

/// 值的类型是否匹配。
pub fn Value::matches(self : Value, kind : ValueKind) -> Bool {
  self.kind() == kind
}
