// 模块系统：多源文件解析、模块图、依赖解析与代码合并

/// 单个源文件输入。
pub struct SourceFile {
  path : String
  source : String
}

/// 创建源文件输入。
pub fn SourceFile::new(path : String, source : String) -> SourceFile {
  { path: path, source: source }
}

/// 编译单元：一个源文件对应的模块。
pub struct ModuleUnit {
  name : String
  file : String
  source : String
  program : Program
}

/// 创建编译单元（无源码文本，兼容旧 API）。
pub fn ModuleUnit::new(name : String, file : String, program : Program) -> ModuleUnit {
  ModuleUnit::with_source(name, file, "", program)
}

/// 创建带源码文本的编译单元。
pub fn ModuleUnit::with_source(
  name : String,
  file : String,
  source : String,
  program : Program,
) -> ModuleUnit {
  { name: name, file: file, source: source, program: program }
}

/// 模块图：按依赖优先顺序排列的编译单元与构建诊断。
pub struct ModuleGraph {
  units : Array[ModuleUnit]
  diagnostics : DiagnosticBag
}

/// 创建模块图。
pub fn ModuleGraph::new(
  units : Array[ModuleUnit],
  diagnostics : DiagnosticBag,
) -> ModuleGraph {
  { units: units, diagnostics: diagnostics }
}

/// 编译单元数量。
pub fn ModuleGraph::len(self : ModuleGraph) -> Int {
  self.units.length()
}

/// 取第 index 个编译单元（依赖优先）。
pub fn ModuleGraph::unit_at(self : ModuleGraph, index : Int) -> ModuleUnit {
  if index >= 0 && index < self.units.length() {
    self.units[index]
  } else {
    let empty : Array[Stmt] = []
    ModuleUnit::new("", "", Program::new(empty))
  }
}

/// 模块图构建是否成功。
pub fn ModuleGraph::success(self : ModuleGraph) -> Bool {
  !self.diagnostics.has_errors()
}

/// 按模块名查找编译单元。
pub fn ModuleGraph::find(self : ModuleGraph, name : String) -> ModuleUnit? {
  for unit in self.units {
    if unit.name == name {
      return Some(unit)
    }
  }
  None
}

fn basename(path : String) -> String {
  let chars = path.to_array()
  let n = chars.length()
  let mut last = 0
  let mut i = 0
  while i < n {
    if chars[i] == '/' || chars[i] == '\\' {
      last = i + 1
    }
    i += 1
  }
  String::from_array(chars[last:n])
}

fn module_name_from_path(path : String) -> String {
  let base = basename(path)
  let chars = base.to_array()
  let mut end = chars.length()
  let mut i = chars.length() - 1
  while i > 0 {
    if chars[i] == '.' {
      end = i
      break
    }
    i -= 1
  }
  String::from_array(chars[0:end])
}

fn contains_string(items : Array[String], value : String) -> Bool {
  for item in items {
    if item == value {
      return true
    }
  }
  false
}

fn find_unit_index(units : Array[ModuleUnit], name : String) -> Int {
  let mut i = 0
  while i < units.length() {
    if units[i].name == name {
      return i
    }
    i += 1
  }
  -1
}

fn dfs_visit(
  index : Int,
  units : Array[ModuleUnit],
  states : Array[Int],
  order : Array[ModuleUnit],
  diagnostics : DiagnosticBag,
) -> Unit {
  states[index] = 1
  let imports = units[index].program.imports
  for import_name in imports {
    let dep = find_unit_index(units, import_name)
    if dep >= 0 {
      if states[dep] == 0 {
        dfs_visit(dep, units, states, order, diagnostics)
      } else if states[dep] == 1 {
        diagnostics.error_at(
          DiagnosticCode::circular_import().text(),
          "circular module dependency: " + units[index].name + " -> " + import_name,
          0,
          units[index].file,
        )
      }
    }
  }
  states[index] = 2
  order.push(units[index])
}

/// 从源文件集合构建模块图：解析、重名检查、导入解析与拓扑排序。
pub fn build_module_graph(sources : Array[SourceFile]) -> ModuleGraph {
  let diagnostics = DiagnosticBag::new()
  let units : Array[ModuleUnit] = []

  for source in sources {
    let result = parse_program_with_diagnostics(source.source)
    let mut j = 0
    while j < result.diagnostics.len() {
      let d = result.diagnostics.at(j)
      diagnostics.add(Diagnostic::at_file(d.severity, d.code, d.message, d.position, source.path))
      j += 1
    }
    if result.diagnostics.has_errors() {
      continue
    }
    let program = result.program
    let name = if program.has_module() {
      program.module_name
    } else {
      module_name_from_path(source.path)
    }
    if find_unit_index(units, name) >= 0 {
      diagnostics.error_at(DiagnosticCode::duplicate_module().text(), "duplicate module name: " + name, 0, source.path)
      continue
    }
    units.push(ModuleUnit::with_source(name, source.path, source.source, program))
  }

  for unit in units {
    for import_name in unit.program.imports {
      if find_unit_index(units, import_name) < 0 {
        diagnostics.error_at(
          DiagnosticCode::unknown_import().text(),
          "unknown module '" + import_name + "' imported by " + unit.name,
          0,
          unit.file,
        )
      }
    }
  }

  let states : Array[Int] = []
  let mut k = 0
  while k < units.length() {
    states.push(0)
    k += 1
  }
  let order : Array[ModuleUnit] = []
  let mut i = 0
  while i < units.length() {
    if states[i] == 0 {
      dfs_visit(i, units, states, order, diagnostics)
    }
    i += 1
  }

  let graph = ModuleGraph::new(order, diagnostics)
  let visibility = check_module_visibility(graph)
  graph.diagnostics.merge(visibility)
  graph
}

fn owners_of(owners : Map[String, Array[String]], name : String) -> Array[String] {
  match owners.get(name) {
    Some(list) => list
    None => []
  }
}

fn add_owner(owners : Map[String, Array[String]], name : String, module_name : String) -> Unit {
  match owners.get(name) {
    Some(list) => {
      if !contains_string(list, module_name) {
        list.push(module_name)
      }
    }
    None => {
      owners[name] = [module_name]
    }
  }
}

/// 判断名字在给定模块中是否可见：本模块定义、内置函数，或通过 import 访问 pub 声明。
fn is_name_visible(
  name : String,
  unit : ModuleUnit,
  definitions : Map[String, Array[String]],
  exports : Map[String, Array[String]],
) -> Bool {
  let owners = owners_of(definitions, name)
  if owners.length() == 0 || contains_string(owners, unit.name) {
    return true
  }
  let mut allowed = false
  for owner in owners {
    if contains_string(unit.program.imports, owner) &&
       contains_string(owners_of(exports, name), owner) {
      allowed = true
    }
  }
  allowed
}

fn check_ref_visibility(
  name : String,
  unit : ModuleUnit,
  locals : Array[String],
  definitions : Map[String, Array[String]],
  exports : Map[String, Array[String]],
  diagnostics : DiagnosticBag,
) -> Unit {
  if name.length() == 0 || contains_string(locals, name) || builtin_arity(name) >= 0 {
    return
  }
  if !is_name_visible(name, unit, definitions, exports) {
    diagnostics.error_at(
      DiagnosticCode::invisible_name().text(),
      "name '" + name + "' is not visible in module '" + unit.name +
      "': import the defining module and mark the declaration pub",
      0,
      unit.file,
    )
  }
}

fn check_expr_visibility(
  expr : Expr,
  unit : ModuleUnit,
  locals : Array[String],
  definitions : Map[String, Array[String]],
  exports : Map[String, Array[String]],
  diagnostics : DiagnosticBag,
) -> Unit {
  match expr {
    Num(_) => ()
    BoolLit(_) => ()
    StringLit(_) => ()
    ArrayLit(items) => {
      for item in items {
        check_expr_visibility(item, unit, locals, definitions, exports, diagnostics)
      }
    }
    Var(name) => check_ref_visibility(name, unit, locals, definitions, exports, diagnostics)
    Binary(_, left, right) => {
      check_expr_visibility(left, unit, locals, definitions, exports, diagnostics)
      check_expr_visibility(right, unit, locals, definitions, exports, diagnostics)
    }
    Compare(_, left, right) => {
      check_expr_visibility(left, unit, locals, definitions, exports, diagnostics)
      check_expr_visibility(right, unit, locals, definitions, exports, diagnostics)
    }
    If(cond, then_e, else_e) => {
      check_expr_visibility(cond, unit, locals, definitions, exports, diagnostics)
      check_expr_visibility(then_e, unit, locals, definitions, exports, diagnostics)
      check_expr_visibility(else_e, unit, locals, definitions, exports, diagnostics)
    }
    Call(name, args) => {
      check_ref_visibility(name, unit, locals, definitions, exports, diagnostics)
      for arg in args {
        check_expr_visibility(arg, unit, locals, definitions, exports, diagnostics)
      }
    }
    StructLit(name, fields) => {
      check_ref_visibility(name, unit, locals, definitions, exports, diagnostics)
      for field in fields {
        check_expr_visibility(field.1, unit, locals, definitions, exports, diagnostics)
      }
    }
    FieldAccess(obj, _) => {
      check_expr_visibility(obj, unit, locals, definitions, exports, diagnostics)
    }
  }
}

fn check_stmt_visibility(
  stmt : Stmt,
  unit : ModuleUnit,
  definitions : Map[String, Array[String]],
  exports : Map[String, Array[String]],
  diagnostics : DiagnosticBag,
) -> Unit {
  let locals : Array[String] = []
  match stmt {
    Let(_, _, expr) => {
      check_expr_visibility(expr, unit, locals, definitions, exports, diagnostics)
    }
    ExprStmt(expr) => {
      check_expr_visibility(expr, unit, locals, definitions, exports, diagnostics)
    }
    FunctionDefinition(_, _, params, _, body) => {
      for param in params {
        locals.push(param.name)
      }
      check_expr_visibility(body, unit, locals, definitions, exports, diagnostics)
    }
    StructDefinition(_, _) => ()
  }
}

/// 跨模块可见性检查：引用其它模块的声明时必须 import 该模块且声明为 pub。
/// 返回独立诊断包，由调用方决定是否合并到模块图。
pub fn check_module_visibility(graph : ModuleGraph) -> DiagnosticBag {
  let diagnostics = DiagnosticBag::new()
  let definitions : Map[String, Array[String]] = Map([])
  let exports : Map[String, Array[String]] = Map([])
  for unit in graph.units {
    for stmt in unit.program.stmts {
      let name = declared_name(stmt)
      if name.length() > 0 {
        add_owner(definitions, name, unit.name)
      }
    }
    for name in unit.program.exports {
      add_owner(exports, name, unit.name)
    }
  }
  for unit in graph.units {
    for stmt in unit.program.stmts {
      check_stmt_visibility(stmt, unit, definitions, exports, diagnostics)
    }
  }
  diagnostics
}

/// 源文件在合并虚拟源码中的字符范围。
pub struct SourceFileRange {
  file : String
  start : Int
  end : Int
}

/// 创建源文件范围记录。
pub fn SourceFileRange::new(file : String, start : Int, end : Int) -> SourceFileRange {
  { file: file, start: start, end: end }
}

/// 合并结果：单个 Program、来源模块图与源码位置映射。
pub struct MergeResult {
  program : Program
  graph : ModuleGraph
  source_map : SourceMap
  file_ranges : Array[SourceFileRange]
}

/// 创建合并结果。
pub fn MergeResult::new(
  program : Program,
  graph : ModuleGraph,
  source_map : SourceMap,
  file_ranges : Array[SourceFileRange],
) -> MergeResult {
  { program: program, graph: graph, source_map: source_map, file_ranges: file_ranges }
}

/// 合并虚拟源码中某个偏移对应的来源文件与文件内相对偏移。
pub struct SourceLocationRef {
  file : String
  offset : Int
}

/// 将合并虚拟源码偏移定位到具体源文件与文件内偏移；未找到时文件为空。
pub fn MergeResult::locate(self : MergeResult, position : Int) -> SourceLocationRef {
  for range in self.file_ranges {
    if position >= range.start && position <= range.end {
      return SourceLocationRef::new(range.file, position - range.start)
    }
  }
  SourceLocationRef::new("", position)
}

/// 创建源码位置引用。
pub fn SourceLocationRef::new(file : String, offset : Int) -> SourceLocationRef {
  { file: file, offset: offset }
}

/// 从入口模块出发收集可达编译单元，保持依赖优先顺序。
fn reachable_units(graph : ModuleGraph, entry : String) -> Array[ModuleUnit] {
  let reachable : Map[String, Bool] = Map([])
  let worklist : Array[String] = [entry]
  let mut i = 0
  while i < worklist.length() {
    let name = worklist[i]
    i += 1
    if reachable.get(name) == Some(true) {
      continue
    }
    reachable[name] = true
    match graph.find(name) {
      Some(unit) => {
        for import_name in unit.program.imports {
          worklist.push(import_name)
        }
      }
      None => ()
    }
  }
  let result : Array[ModuleUnit] = []
  for unit in graph.units {
    if reachable.get(unit.name) == Some(true) {
      result.push(unit)
    }
  }
  result
}

/// 检测跨模块重复符号定义。
fn check_duplicate_symbols(units : Array[ModuleUnit], diagnostics : DiagnosticBag) -> Unit {
  let owners : Map[String, (String, String)] = Map([])
  for unit in units {
    for stmt in unit.program.stmts {
      let name = declared_name(stmt)
      if name.length() == 0 {
        continue
      }
      match owners.get(name) {
        Some(previous) => {
          diagnostics.error_at(
            DiagnosticCode::duplicate_symbol().text(),
            "symbol '" + name + "' is defined in both module '" + previous.0 +
            "' and module '" + unit.name + "'",
            0,
            unit.file,
          )
        }
        None => {
          owners[name] = (unit.name, unit.file)
        }
      }
    }
  }
}

/// 为合并后的语句构建源码位置映射与文件范围。
fn build_source_map(units : Array[ModuleUnit]) -> (SourceMap, Array[SourceFileRange]) {
  let all_starts : Array[Int] = []
  let file_ranges : Array[SourceFileRange] = []
  let mut cumulative = 0
  for unit in units {
    let starts = statement_starts(unit.source, false)
    for pos in starts {
      all_starts.push(cumulative + pos)
    }
    let source_len = unit.source.length()
    file_ranges.push(SourceFileRange::new(unit.file, cumulative, cumulative + source_len))
    cumulative += source_len + 1
  }
  (SourceMap::from_offsets(all_starts), file_ranges)
}

/// 按依赖优先顺序合并入口模块可达的编译单元。
pub fn merge_program(graph : ModuleGraph, entry : String) -> MergeResult {
  let units = reachable_units(graph, entry)
  let stmts : Array[Stmt] = []
  let exports : Array[String] = []
  let imports : Array[String] = []
  let mut found_entry = false
  for unit in units {
    if unit.name == entry {
      found_entry = true
    }
    for stmt in unit.program.stmts {
      stmts.push(stmt)
    }
    for name in unit.program.exports {
      if !contains_string(exports, name) {
        exports.push(name)
      }
    }
    for name in unit.program.imports {
      if !contains_string(imports, name) {
        imports.push(name)
      }
    }
  }
  if !found_entry {
    graph.diagnostics.error(DiagnosticCode::entry_not_found().text(), "entry module not found: " + entry, 0)
  }
  check_duplicate_symbols(units, graph.diagnostics)
  let (source_map, file_ranges) = build_source_map(units)
  let program = Program::with_module(entry, imports, stmts, exports)
  MergeResult::new(program, graph, source_map, file_ranges)
}
