///|
/// The one value an argument was given; empty when it was given none: as
/// every tool's `cmd/main/main.mbt` has it, so the example leaves it out.
fn value(args : @argparse.Matches, name : String) -> String {
  match args.values.get(name) {
    Some([value, ..]) => value
    _ => ""
  }
}
