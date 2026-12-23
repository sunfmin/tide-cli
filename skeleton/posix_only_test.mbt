///|
/// The skeleton's gate.sh's line that runs `scripts/posix-only.sh`.
fn posix_only_step() -> String raise {
  let gate = @skeleton.files("demo")
    .iter()
    .find_first(f => f.0 == "gate.sh")
    .map(f => f.1)
    .unwrap_or("")
  guard gate
    .split("\n")
    .find_first(line => line.has_prefix("scripts/posix-only.sh"))
    is Some(line) else {
    fail("no posix-only step:\n\{gate}")
  }
  line.to_owned()
}

///|
async test "a new tool's gate fails naming the file and line of a C stub's POSIX-only header or call Windows' build would meet, and passes it guarded" {
  // The step is a shell script's, which Windows' runs do not hold.
  if @env.get_env_var("OS") is Some("Windows_NT") {
    return
  }
  with_tool_tree(async fn(dir) {
    let step = posix_only_step()
    // What npm put there for the tool's tests, at any depth, is not the tool's.
    for
      npm in [
        "node_modules/fs/binding.c", "acceptance/node_modules/fs/binding.c",
      ] {
      write(dir, npm, "#include <unistd.h>\n")
    }
    let (code, out, err) = sh(dir, step)
    assert_eq(code, 0, msg="\{out}\{err}")
    write(
      dir,
      "service/wait.c",
      (
        #|#include <stdint.h>
        #|#include <sys/wait.h>
        #|
        #|int32_t demo_wait(int32_t pid) {
        #|  int status = 0;
        #|  waitpid(pid, &status, 0); // reaps the child
        #|  return status;
        #|}
        #|
      ),
    )
    let (code, out, err) = sh(dir, step)
    assert_eq(code, 1, msg="\{out}\{err}")
    let named = out
      .split("\n")
      .filter(line => line != "")
      .map(line => line.split(": ").next().unwrap_or("").to_owned())
      .collect()
    assert_eq(named, ["./service/wait.c:2", "./service/wait.c:6"], msg=out)
    assert_true(out.contains("<sys/wait.h>"), msg=out)
    assert_true(out.contains("#ifndef _WIN32"), msg=out)
    // Guarded as trot-cli's service/group.c is, or by `#if !defined(_WIN32)`: green.
    for
      guard_ in [
        ("#ifdef _WIN32\n#include <windows.h>\n#else", "#endif"),
        ("#if !defined(_WIN32)", "#endif"),
      ] {
      write(
        dir,
        "service/wait.c",
        (
          $|#include <stdint.h>
          $|\{guard_.0}
          $|#include <sys/wait.h>
          $|#ifdef WNOHANG
          $|#define DEMO_FLAGS WNOHANG
          $|#endif
          $|int32_t demo_wait(int32_t pid) {
          $|  int status = 0;
          $|  waitpid(pid, &status, 0);
          $|  return status;
          $|}
          $|\{guard_.1}
          $|
        ),
      )
      let (code, out, err) = sh(dir, step)
      assert_eq(code, 0, msg="\{guard_.0}\n\{out}\{err}")
    }
    // What `#else` of a guarded block holds is Windows' own.
    write(
      dir, "service/wait.c", "#ifndef _WIN32\n#include <unistd.h>\n#else\n#include <unistd.h>\n#endif\n",
    )
    let (code, out, err) = sh(dir, step)
    assert_eq(code, 1, msg="\{out}\{err}")
    assert_true(out.has_prefix("./service/wait.c:4: <unistd.h>"), msg=out)
  })
}
