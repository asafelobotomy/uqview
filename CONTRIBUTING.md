# Contributing to uQview

1. Fork the repository and create a branch from `main`.
2. Make your change and add or update tests. `AGENTS.md` describes the layout and the rules (pure `uqview-core`, files within 400 lines of code).
3. Run the checks: `cargo fmt --all --check && cargo clippy --all-targets -- -D warnings && cargo test` and `node --test tests/*/*.test.mjs`. On Arch, also `cargo clippy -p uqview -- -D warnings` (needs `poppler-qt6`).
4. Note user-facing changes in `CHANGELOG.md`.
5. Open a pull request describing what changed and why.
