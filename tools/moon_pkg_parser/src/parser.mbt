///|
/// Parse a manifest and return the JSON shape consumed by the Vite integration.
#export_name("parse")
pub fn parse(source : String, filename : String) -> String {
  let result = match filename {
    "moon.mod" => @config.parse_moon_mod(source, validate=false)
    "moon.work" => @config.parse_moon_work(source, validate=false)
    _ => @config.parse_moon_pkg(source, validate=false)
  }
  if !result.diagnostics.errors.is_empty() {
    let messages = result.diagnostics.errors.map(report => {
      @debug.to_string(report)
    })
    return Json::object({ "error": ToJson::to_json(messages) }).stringify()
  }
  let values : Map[String, Json] = Map([])
  let assignments : Map[String, Json] = Map([])
  let imports : Map[String, Array[Json]] = Map([])
  for statement in result.ast.0 {
    match statement {
      @config.Statement::Assign(field) =>
        assignments[canonical_key(field.key)] = to_json(field.value)
      @config.Statement::Expr(@config.Expr::Apply(name="options", args~, ..)) =>
        for field in args {
          values[canonical_key(field.key)] = to_json(field.value)
        }
      @config.Statement::Expr(@config.Expr::Apply(name="pkgtype", args~, ..)) =>
        for field in args {
          if field.key == "kind" &&
            field.value is @config.Expr::String(str="executable", ..) {
            values["is-main"] = Json::boolean(true)
          }
        }
      @config.Statement::Import(items~, kind~, ..) => {
        let key = match kind {
          Normal => "import"
          Test => "test-import"
          Wbtest => "wbtest-import"
        }
        let entries = match imports.get(key) {
          Some(entries) => entries
          None => {
            let entries = []
            imports[key] = entries
            entries
          }
        }
        for item in items {
          entries.push(
            match item.alias_ {
              Some((alias, _)) => { "path": item.path, "alias": alias }
              None => Json::string(item.path)
            },
          )
        }
      }
      _ => ()
    }
  }
  for key, items in imports {
    values[key] = Json::array(items)
  }
  for key, value in assignments {
    values[key] = value
  }
  Json::object(values).stringify()
}

///|
fn canonical_key(key : String) -> String {
  match key {
    "supported_targets" => "supported-targets"
    "is_main" => "is-main"
    "native_stub" => "native-stub"
    "max_concurrent_tests" => "max-concurrent-tests"
    "regex_backend" => "regex-backend"
    "pre_build" => "pre-build"
    _ => key
  }
}

///|
fn to_json(expr : @config.Expr) -> Json {
  match expr {
    @config.Expr::Bool(value~, ..) => Json::boolean(value)
    @config.Expr::String(str~, ..) => Json::string(str)
    @config.Expr::Int(repr~, ..) =>
      @json.parse(repr) catch {
        _ => Json::null()
      }
    @config.Expr::Array(items~, ..) => Json::array(items.map(to_json))
    @config.Expr::Map(fields~, ..) => {
      let map = Map([])
      for field in fields {
        map[field.key] = to_json(field.value)
      }
      Json::object(map)
    }
    _ => Json::null()
  }
}
