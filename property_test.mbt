// 确定性属性测试：用固定种子的线性同余生成器覆盖随机输入。

struct Rng {
  mut state : Int
}

fn Rng::new(seed : Int) -> Rng {
  { state: seed }
}

fn Rng::next(self : Rng) -> Int {
  self.state = (self.state * 1103 + 12345) % 10007
  self.state
}

fn random_arith(rng : Rng) -> (String, Int) {
  let mut text = ""
  let mut expected = rng.next() % 10
  text = expected.to_string()
  let mut i = 0
  while i < 6 {
    let n = rng.next() % 10
    let op = rng.next() % 2
    if op == 0 {
      text = text + " + "
      expected = expected + n
    } else {
      text = text + " - "
      expected = expected - n
    }
    text = text + n.to_string()
    i += 1
  }
  (text, expected)
}

fn random_array(rng : Rng) -> (String, Int, Int) {
  let count = rng.next() % 6 + 1
  let mut text = "["
  let mut total = 0
  let mut i = 0
  while i < count {
    let n = rng.next() % 20
    if i > 0 {
      text = text + ", "
    }
    text = text + n.to_string()
    total += n
    i += 1
  }
  text = text + "]"
  (text, count, total)
}

test "属性测试：随机算术表达式求值一致" {
  let rng = Rng::new(7)
  let mut i = 0
  while i < 50 {
    let (source, expected) = random_arith(rng)
    let result = @mb-dsl-compiler.compile(source, @mb-dsl-compiler.CompileConfig::default())
    assert_eq(result.success(), true)
    assert_eq(result.value.as_int(), expected)
    i += 1
  }
}

test "属性测试：随机数组长度与求和" {
  let rng = Rng::new(23)
  let mut i = 0
  while i < 30 {
    let (array_text, count, total) = random_array(rng)
    let config = @mb-dsl-compiler.CompileConfig::default()

    let length = @mb-dsl-compiler.compile("len(" + array_text + ")", config)
    assert_eq(length.success(), true)
    assert_eq(length.value.as_int(), count)

    let sum = @mb-dsl-compiler.compile("sum_array(" + array_text + ")", config)
    assert_eq(sum.success(), true)
    assert_eq(sum.value.as_int(), total)
    i += 1
  }
}

test "属性测试：随机 let 绑定保持值" {
  let rng = Rng::new(101)
  let mut i = 0
  while i < 40 {
    let n = rng.next() % 100
    let source = "let v = " + n.to_string() + "; v"
    let result = @mb-dsl-compiler.compile(source, @mb-dsl-compiler.CompileConfig::default())
    assert_eq(result.success(), true)
    assert_eq(result.value.as_int(), n)
    i += 1
  }
}
