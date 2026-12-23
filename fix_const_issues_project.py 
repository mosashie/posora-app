#!/usr/bin/env python3
"""
fix_const_issues.py — run from your project root: python3 fix_const_issues.py

Scans every .dart file under lib/ for `const` keywords whose scope contains
a `C.` reference (broken by the AppColors -> C rename, since C.xxx are
runtime getters, not compile-time constants) and removes exactly those
`const` keywords — nothing else.

This is the same algorithm used to fix activation_screen.dart, key_screen.dart,
clock_error_screen.dart, supplier_order_tab.dart, and product_screen.dart by
hand earlier — it uses a real bracket stack (not a naive depth count), so it
correctly leaves sibling `const` expressions alone and only touches the ones
that actually wrap a C. reference.

IMPORTANT — what this does NOT catch (fix these ~3-4 by hand, flutter analyze
will point at them specifically):
  - `static const someName = Foo(color: C.x);`  (const on a variable
    declaration, not a constructor call) — change `const` to `final`, or
    better, make it a `static Color get someName => ...` if it should update
    when the theme toggles.
  - `{Color color = C.x}` as a default parameter value — change the param to
    nullable (`Color? color`) and use `color ?? C.x` inside the function body.
"""
import os
import sys

def find_issues(text):
    stack = []
    issues = []
    i = 0
    n = len(text)
    line_idx = 0
    col_idx = 0
    in_string = None
    pending_const = None

    while i < n:
        ch = text[i]
        if ch == '\n':
            line_idx += 1; col_idx = 0; i += 1; continue
        if in_string:
            if ch == '\\':
                i += 2; col_idx += 2; continue
            if ch == in_string:
                in_string = None
            i += 1; col_idx += 1; continue
        else:
            if ch in ("'", '"'):
                in_string = ch
                i += 1; col_idx += 1; continue
        if ch in '([{':
            stack.append({
                'is_const': pending_const is not None,
                'offset': pending_const[0] if pending_const else None,
            })
            pending_const = None
            i += 1; col_idx += 1; continue
        if ch in ')]}':
            if stack:
                stack.pop()
            i += 1; col_idx += 1; continue
        if text[i:i+5] == 'const' and (i+5 >= n or not (text[i+5].isalnum() or text[i+5] == '_')) and (i == 0 or not (text[i-1].isalnum() or text[i-1] == '_')):
            pending_const = (i, line_idx, col_idx)
            i += 5; col_idx += 5; continue
        if ch == '=' and pending_const is not None:
            # An '=' before any bracket means this was a variable
            # declaration ("const labelStyle = TextStyle(...)"), not a
            # direct constructor call ("const TextStyle(...)"). The const
            # belongs to the declaration, not whatever bracket comes next —
            # don't attach it.
            pending_const = None
            i += 1; col_idx += 1; continue
        if text[i] == 'C' and text[i+1:i+2] == '.':
            for frame in stack:
                if frame['is_const']:
                    issues.append(frame['offset'])
            i += 1; col_idx += 1; continue
        i += 1; col_idx += 1

    return sorted(set(issues))

def apply_fixes(path):
    with open(path, 'r', encoding='utf-8') as fh:
        text = fh.read()
    issues = find_issues(text)
    for offset in sorted(issues, key=lambda x: -x):
        assert text[offset:offset+5] == 'const', f"{path}: mismatch at offset {offset}"
        end = offset + 5
        if end < len(text) and text[end] == ' ':
            end += 1
        text = text[:offset] + text[end:]
    if issues:
        with open(path, 'w', encoding='utf-8') as fh:
            fh.write(text)
    return len(issues)

def main():
    cwd = os.getcwd()
    lib_dir = os.path.join(cwd, "lib")
    if not os.path.isdir(lib_dir):
        print("❌ No 'lib' folder here. Run this from your project root.")
        sys.exit(1)

    dart_files = []
    for root, _, files in os.walk(lib_dir):
        for f in files:
            if f.endswith(".dart"):
                dart_files.append(os.path.join(root, f))

    print(f"Scanning {len(dart_files)} .dart file(s) under lib/...\n")

    total = 0
    touched = 0
    for path in dart_files:
        count = apply_fixes(path)
        if count:
            rel = os.path.relpath(path, cwd)
            print(f"  {rel}: removed {count} const keyword(s)")
            total += count
            touched += 1

    print(f"\nDone. {total} const keyword(s) removed across {touched} file(s).")
    print("\nRun `flutter analyze` again now. Any remaining 'Invalid constant")
    print("value' or 'const_initialized_with_non_constant_value' errors are")
    print("the manual cases described at the top of this script — paste them")
    print("here and I'll give you the exact fix for each.")

if __name__ == "__main__":
    main()