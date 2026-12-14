// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "sunfmin/tide-cli"

version = "0.1.0"

readme = "README.md"

repository = "https://github.com/sunfmin/tide-cli"

keywords = [ ]

preferred_target = "native"

import {
  "moonbitstack/moonsqlite@0.4.3",
  "moonbitstack/moondb@0.3.3",
  "moonbit-community/postgres@0.1.4",
  "moonbitlang/async@0.22.11",
  "moonbitlang/x@0.5.10",
}

description = "Rules and generator for MoonBit CLIs whose help is the manual agents read first"
