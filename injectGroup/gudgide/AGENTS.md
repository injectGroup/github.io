# gudgide agents

This project's Baseline target is Baseline Widely available.

Firebase project: `gudgide` (771833180978). Hosting: https://gudgide.web.app

Follow Yuzu UI-first gate and SDLC 7-phase order for new work.

## Shell UI contract

Profile, Journey, Discover, Workspace, and Admin put **actionable** blocks in titled **`AppSectionCard`** on the page background; non-actionable overview/about copy uses **`AppSectionIntro`** (no card). Workspace **Goals** use a background “Your goals” title + one card per goal + sticky New goal (tap → tall detail sheet). Workspace **Notes** and **Documents** use full-bleed rows (no outer Scratchpad/document card pile). Admin is a segmented console (Overview · Safety · Knowledge · Partners · Insights · Team). Do not flatten actionable sections back to an unsectioned stream. Canonical doc: [`docs/design/shell-section-cards.md`](docs/design/shell-section-cards.md). Cursor rule: `.cursor/rules/gudgide-shell-section-cards.mdc`. Workspace design: [`docs/design/workspace.md`](docs/design/workspace.md). Foldables / iPhone Duo: [`docs/design/foldables-and-duo.md`](docs/design/foldables-and-duo.md).

## Password / onboarding keyboard (do not regress)

On phones (native **and** Flutter web), password / register / sign-in fields must **soft-obscure**: `preferSoftPasswordObscure()` + `ObscuringTextController` in [`lib/widgets/obscuring_text_controller.dart`](lib/widgets/obscuring_text_controller.dart) — bullets painted in the controller, Flutter `obscureText: false`, `keyboardType: TextInputType.text`. Never “fix” this with `obscureText: true`, `TextInputType.visiblePassword`, or `if (kIsWeb) return false` on soft-obscure (that restores a letters-and-numbers-only keyboard and blocks `#` `@` `!`). Desktop web may keep platform obscure for password managers.

Also: **never** `TextInputType.name` on the onboarding composer — on iOS it is NamePhonePad (dialer with letters under digits) and sticks into the email step unless the field remounts. Use `TextInputType.text` for names, `emailAddress` for email, and remount via `_applyGateStage` whenever the keyboard family changes. Hard rule: [`.cursor/rules/gudgide-password-keyboard.mdc`](.cursor/rules/gudgide-password-keyboard.mdc).

## SDLC documentation

- Index: [`docs/sdlc/README.md`](docs/sdlc/README.md)
- Phases: `docs/sdlc/01-planning.md` … `07-maintenance.md`
- Design HLD: [`docs/architecture.md`](docs/architecture.md)
- Ops: [`docs/operations.md`](docs/operations.md)
- Yuzu phases: `sdlc-1-planning` … `sdlc-7-maintenance` (filter by phase in the board UI)
