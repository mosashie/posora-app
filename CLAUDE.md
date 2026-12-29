# Posora — project notes for Claude Code

Posora is a Flutter/Dart **Windows desktop POS app** (package `package:posora/`), built and sold by **Mellitron Tech** (Pakistan; shops sell shoes, grocery etc.). Owner/developer: Junaid. He codes and tests on a Mac (`flutter run -d macos`); the shop PCs run Windows. Windows installers are built by GitHub Actions.

## How to work with the owner
- His English is short and informal. Give short answers and exact terminal commands with real paths, never placeholders.
- He wants things finished the same day. Fix the bug, run `flutter analyze`, then tell him how to test.
- Never ask him to delete `lib`. Edit files directly in the project.
- If he says "just ans" or "just tell, don't code", answer only; do not change files.

## Commands
- Run: `flutter run -d macos`
- Compile check: `flutter analyze 2>&1 | grep -E " error • "` (run after every change)
- Release: push to `main`, then `git tag vX.Y.Z` and `git push origin vX.Y.Z`; the tag triggers the GitHub Actions Windows build (`Posora-Setup` artifact). Last tag planned: v1.0.1.
- Repo: https://github.com/mosashie/posora-app (being made private).

## Stack
Flutter desktop, GetX (`Obx`, `.obs`, `Get.find/put`), sqflite_common_ffi (SQLite), Inno Setup (`posora_setup.iss`), packages: pdf, printing, barcode, file_picker, crypto, shared_preferences, url_launcher. Firebase is NOT used any more. Dart SDK `>=3.5.0 <4.0.0` (records/patterns are fine).

## Licensing and release notes
- The licence secret `POSORA_SECRET` is a GitHub Actions secret (Settings → Secrets and variables → Actions). `_secret` in `lib/file_active/license_key_algo.dart` only has a placeholder default. Never change the real secret after shipping, or old keys stop working. Keys are made with `dart run -DPOSORA_SECRET='<secret>' tool/keygen.dart 3m <StoreID>`.
- Restoring a backup must NOT reset the trial/licence (`license_state` row is carried over).
- The repo is being made private. The in-app update check reads GitHub releases, so with a private repo it needs a separate small public releases repo (or another download URL). Check this before the next release.

## Code conventions and lessons
- Theme getters `C.bg/card/cardBorder/sidebar/text/textSub/textMuted` are dynamic (`lib/src/theme/ai_app_theme.dart`); `AppColors.primary/green/red/orange/purple` are static.
- Read Rx values only inside the `Obx` builder.
- **Never name a GetxController method `refresh()`** (clashes with GetX).
- Keyboard focus: use an ancestor `Focus(onKeyEvent:)` or `HardwareKeyboard`; `TextInputAction.next` + `onSubmitted→nextFocus` double-moves, so use `onEditingComplete`. `LogicalKeyboardKey` cannot be a key in a `const` map.
- macOS `sed` needs `sed -i ''`.
- DB: `DatabaseHelper.instance.database`, `notifyChange(table)`, `onChange` stream. New tables are created with `CREATE TABLE IF NOT EXISTS` in `_onOpen` via ensure-helpers (e.g. `StaffDao.ensureTables(db)`). LAN client PCs use `RemoteDatabase` (`lib/lan/remote_database.dart`); add new table names to its `_refreshEverything` list.
- Settings that are per-PC (touch mode, shortcuts, receipt paper) use `shared_preferences` in small services under `lib/src/services/`.

## Data semantics
- `sales` has `user_id`, `user_name`. Returns are sales with negative total, invoice `RET-<invoice>` (`-2`, `-3`...), negative item quantities. `sale_items.cost_price` exists.
- Payment methods: `Cash`, `Online`, `Kata` (credit), `Split`. `kata_payments.type` is `kata` (credit given) or `payment` (paid back). `customers.kata_balance`, `kata_limit`.
- `suppliers.balance = total_billed − total_paid`. `stock_movements` is written only by receiving.
- Expense categories: `salary`, `bill`, `other`. Staff salary/advance/bill payments also write an expense row.
- Article barcode format: `<8-digit article code>-<2-letter colour code>-<size>`.

## Features already built
Licensing (trial + keys), setup wizard and store types, barcode generation and 13 label designs, full backup/restore, shoe fields (article/colour/size), bulk receiving, users/login/permissions, multi-PC over LAN, receipts (with Settings → Receipt printer: 58/80 mm, side margin, bottom feed, test page), POS speed (price code, Rs/% discount, keyboard sale flow, touch mode with on-screen keyboard, configurable H/D/R shortcuts), Products tabs (Scan, Settings), scan-based Return screen, Expenses (staff/salary/advances, monthly bills with PESCO reference numbers, quick tea/food buttons), dashboard/reports current-month fix.

## Current state / open items
- Sidebar has an **Audit** item (Super Admin only). The old audit engine was removed on purpose. It now shows an info page (`lib/src/views/audit/audit_info_screen.dart`): price Rs 12,000/year and a feature list. The real audit is still to be planned with the owner.
- Shop install date: Mon 2026-12-28. Next release tag: v1.0.1, then v1.0.2.
- PESCO bill auto-fetch: only "open PESCO page + copy reference number" exists. Auto-fetch is not built (no official API; sites may have a captcha — do not bypass captchas).
- Suppliers/Orders: waiting for the client's answers on how suppliers work (buying by article, supplier bill, payments, returns, price changes). Do not redesign yet.
- Known cleanup (later): delete `lib/file_active/keygen.dart`, `license_gate.dart`, `device_id_service.dart`; remove Firebase packages; remove junk files from repo (`lib 2`, `lib 3`, `Archive.zip`, `lib.zip`, `profit_fix_files.zip`, `fix_const_issues_project.py `); fix the "Sold Out" dashboard card; make sure `windows/runner/resources/app_icon.ico` and `posora_setup.iss` are committed; there is a path with `%20` in an import in `dashboard_screen.dart` (`src/views/widget/ expense_revenue_chart.dart`).
- Cash drawer/shift records, void log and activity log do not exist yet (needed for a real audit); not decided.