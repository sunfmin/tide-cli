## In MoonBit

- The checks, on the gate's moon (`. scripts/moon-path`): `moon fmt --check`; `moon check --deny-warn --target native`; `moon prove` where a pure package changed; for each package touched, `moon test --target native <its directory>`; `docfit check`.
- moon writes no lock file: `moon.mod` pins each module's version, and is what the change carries.
