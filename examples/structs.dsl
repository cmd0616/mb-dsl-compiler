struct Point { x: Int, y: Int }

struct Rect { origin: Point, width: Int, height: Int }

fn make_rect(x: Int, y: Int) -> Rect = Rect { origin: Point { x: x, y: y }, width: 10, height: 20 }

let r = make_rect(3, 4)

r.origin.y + r.width
