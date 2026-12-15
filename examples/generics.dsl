fn identity[T](x : T) -> T = x

fn pick[T, U](first : T, second : U) -> T = first

fn head[T](xs : Array[T]) -> T = first(xs)

let number = identity(42)

let text = identity("hello")

let chosen = pick(true, 99)

head([1, 2, 3])
