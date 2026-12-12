///|
/// Where slimfit keeps what it is set up with, and the baseline `slimfit
/// check` holds the tests to.
pub let slimfit_config : String = "slimfit.toml"

///|
/// The baseline `slimfit init` measures and `slimfit check` holds.
pub let slimfit_baseline : String = ".slimfit/baseline.json"

///|
/// What was read of the tool's slimfit beside its files: `slimfit doctor`'s
/// findings, each its `kind`, `what` and `fix`, its judgement of whether
/// slimfit is set up; for each of `slimfit_config` and `slimfit_baseline`
/// that git knows a version of, the command that takes back its last known
/// version; and whether the baseline is there.
#derive(Eq, Debug)
pub(all) struct Slimfit {
  findings : Array[(String, String, String)]
  restore : Map[String, String]
  baseline : Bool
}

///|
/// The kinds of `slimfit doctor`'s findings that concern the repository's
/// setup: the others (`host_busy`, `tool_missing`, `no_target`, …) concern
/// the host it runs on or its remote, which no change to the tool fixes.
let setup_kinds : Array[String] = ["no_config", "bad_config", "no_baseline"]

///|
/// slimfit not set up, as `slimfit doctor` judges it, each finding's fix
/// taking back the file's last known version where git has one; a fresh
/// `slimfit init` only where none was ever recorded, as the skeleton's
/// `slimfit.toml` where there is none. Nothing is rebuilt here: each fix is
/// a command for the tool's owner.
fn slimfit_findings(
  files : Map[String, String],
  slimfit : Slimfit,
) -> Array[Finding] {
  let restore = (path : String) => {
    slimfit.restore
    .get(path)
    .map(command => "take back its last known version: `\{command}`")
  }
  let baseline_fix = (slimfit_fix : String) => {
    restore(slimfit_baseline).unwrap_or(
      "no version of it was ever recorded, so measure it: \{slimfit_fix}",
    )
  }
  slimfit.findings.filter_map(finding => {
    let (kind, what, fix) = finding
    guard setup_kinds.contains(kind) else { None }
    let (path, fix) = match kind {
      "no_config" => {
        let config = restore(slimfit_config).unwrap_or(
          "no version of it was ever recorded: write it as `tide-cli new` does (\{fresh(files, slimfit_config)})",
        )
        let baseline = if slimfit.baseline {
          ""
        } else {
          "; `\{slimfit_baseline}` is missing too: \{baseline_fix("`slimfit init` (it keeps slimfit.toml), then commit the baseline")}"
        }
        (slimfit_config, config + baseline)
      }
      "bad_config" =>
        (
          slimfit_config,
          match restore(slimfit_config) {
            Some(back) => "\{fix}; or \{back}"
            None => fix
          },
        )
      _ if slimfit.baseline =>
        (
          slimfit_baseline,
          match restore(slimfit_baseline) {
            Some(back) => back
            None => fix
          },
        )
      _ => (slimfit_baseline, baseline_fix(fix))
    }
    Some({ rule: Slimfit, finding: "slimfit: \{what}", fix, files: [path], })
  })
}

///|
/// What `upgrade` leaves undone of slimfit's setup, which it never writes
/// (a seed, a measured baseline): each finding as `doctor` answers it, or,
/// where slimfit could not be read, why, as `doctor`'s `unchecked` says it.
pub fn missing(
  files : Map[String, String],
  slimfit : Result[Slimfit, String],
) -> Json {
  let (found, unchecked) = match slimfit {
    Ok(slimfit) => (slimfit_findings(files, slimfit), [])
    Err(why) => ([], ["slimfit: \{why}"])
  }
  {
    "missing": Json::array(found.map(ToJson::to_json)),
    "unchecked": Json::array(unchecked.map(Json::string)),
  }
}
