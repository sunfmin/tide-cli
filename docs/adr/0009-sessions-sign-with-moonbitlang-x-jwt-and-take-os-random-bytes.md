# Sessions sign with moonbitlang/x's jwt and take the OS's random bytes

Sessions, operators and support need four things on native: a signed short-lived access token, random bytes for refresh tokens and operator credentials, a hash the store keeps instead of a token, and a constant-time comparison. Each was checked with `moon view` and linked in a native probe on this Mac.

| need | library | algorithm | held or missing |
|---|---|---|---|
| sign and verify | `moonbitlang/x@0.5.10`, `jwt` (`encode`, `decode`) | HS256, keys of at least 32 bytes | held |
| random bytes | `moonbitlang/core`, `env.rand` | the OS: `getentropy` on macOS, `None` when it fails | held |
| hash of a token | `moonbitlang/x@0.5.10`, `crypto.sha256` | SHA-256 | held |
| constant-time comparison | `moonbitstack/mooncrypt@0.5.3`, `spec.eq` | every byte XORed and ORed, no early exit | held; missing from `moonbitlang/x` |

What is missing, built by tide-cli's runtime over these:

- **Several keys.** `jwt.decode` takes one key. The runtime tries each of `<NAME>_SESSION_KEYS` in turn, going on only past `InvalidToken("JWT signature verification failed")`; the first key signs. The signature is checked before `exp`, so an expired token is `Expired` only under a key that verifies, and a forged one fails every key.
- **Matching on a message.** Telling "wrong key" from "malformed" reads `InvalidToken`'s text, and `JwtError` has no `Show`.
- **Constant time.** `moonbitlang/x` keeps its comparison private, and says generated code "is not guaranteed constant-time on every backend"; `spec.eq` carries the same caveat.

## The probe

A scratch module, not in the tree, whose `cmd/main` verifies tokens signed by each key, one expired, one by an unlisted key and one with its payload replaced; fills, hashes and compares random bytes. `nm -u` on its binary lists `_getentropy`. Lines of the signed token are left out:

```
$ PROBE_SESSION_KEYS="first-key-0123456789abcdef0123456789,second-key-0123456789abcdef012345678" \
    moon run --target native cmd/main
verify live: valid {"sub":"op1","exp":1796558227.585}
verify signed by last key: valid {"sub":"op2","exp":1796558227.585}
verify expired: rejected Expired
verify forged: rejected forged: no key verifies
verify tampered payload: rejected forged: no key verifies
core @env.rand(32): 27ad82c3d6fcf07d05973a2c2114e5aa7b6e1e80373a0cfdb4f01d1a374e907d
moonseed system fill(32): 207fa01d0c7367fc0ac632989dad2a0a59e94f7e28bff2f4a5de6c1732a06f46
sha256(refresh): ffd005c6404a1664a674165f4d4ffbccb2ca09976729a3a6ad9187f64243662f
sha256("abc"): ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
spec.eq(same): true
spec.eq(different): false
```

## Considered Options

- **`moonbitlang/x@0.5.7`**, ADR 0005's: `0.5.10` is the latest.
- **`moonbitlang/core`'s `random`**: it falls back to a fixed seed when the OS has none.
- **`moonbitstack/moonseed@0.2.2`**, `system`: it wraps the same `env.rand`; a module more, no source more.
- **`mooncrypt` for the hash too**: `moonbitlang/x` is needed for the JWT anyway.
