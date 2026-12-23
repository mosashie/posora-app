#!/usr/bin/env python3
"""
fix_const_widgets.py — run from your project root: python3 fix_const_widgets.py

Finds every widget class with a const constructor that also reads C.xxx in
its own body, then removes the `const` keyword from:
  - the constructor declaration itself
  - every call site

Private classes (leading underscore, e.g. _SettingsNav) are only fixed
within their own declaring file — Dart's privacy rules mean they can never
be instantiated anywhere else, so that's provably sufficient.

Public classes (e.g. DashboardScreen) are swept across the WHOLE project,
since they can be instantiated from any file that imports them.

Safe to run more than once — already-fixed spots are simply left alone.
"""
import os
import re
import sys

CLASS_RE = re.compile(r'^class\s+(\w+)\s+extends\s+\w+', re.MULTILINE)

def find_classes_with_const_ctor_and_C_usage(text):
    findings = []
    classes = [(m.group(1), m.start()) for m in CLASS_RE.finditer(text)]
    classes.append((None, len(text)))
    for i in range(len(classes) - 1):
        name, start = classes[i]
        _, next_start = classes[i + 1]
        body = text[start:next_start]
        has_const_ctor = bool(re.search(rf'\bconst\s+{re.escape(name)}\s*\(', body))
        if not has_const_ctor:
            continue
        if re.search(r'\bC\.[a-zA-Z]+', body):
            findings.append(name)
    return findings

def strip_const_for(text, name):
    pattern = re.compile(rf'\bconst\s+{re.escape(name)}\(')
    return pattern.subn(f'{name}(', text)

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

    # Pass 1: detect every (file, class_name) needing a fix
    per_file_classes = {}
    public_classes = set()
    for path in dart_files:
        with open(path, 'r', encoding='utf-8') as fh:
            text = fh.read()
        names = find_classes_with_const_ctor_and_C_usage(text)
        if names:
            per_file_classes[path] = names
            for n in names:
                if not n.startswith('_'):
                    public_classes.add(n)

    if not per_file_classes:
        print("Nothing to fix — no matching widgets found.")
        return

    total_classes = sum(len(v) for v in per_file_classes.values())
    print(f"Found {total_classes} widget(s) across {len(per_file_classes)} file(s).\n")

    total_removed = 0

    # Pass 2a: within each declaring file, strip const from its own flagged
    # classes — covers the constructor decl + any same-file usage.
    for path, names in per_file_classes.items():
        with open(path, 'r', encoding='utf-8') as fh:
            text = fh.read()
        original = text
        for name in names:
            text, n = strip_const_for(text, name)
            total_removed += n
        if text != original:
            with open(path, 'w', encoding='utf-8') as fh:
                fh.write(text)
            rel = os.path.relpath(path, cwd)
            print(f"  {rel}: fixed {', '.join(names)}")

    # Pass 2b: public classes could be instantiated from ANY file — sweep
    # everywhere else too (idempotent — already-fixed spots just won't match).
    if public_classes:
        print(f"\nSweeping project-wide for {len(public_classes)} public class call site(s)...")
        for path in dart_files:
            with open(path, 'r', encoding='utf-8') as fh:
                text = fh.read()
            original = text
            for name in public_classes:
                text, n = strip_const_for(text, name)
                total_removed += n
            if text != original:
                with open(path, 'w', encoding='utf-8') as fh:
                    fh.write(text)
                rel = os.path.relpath(path, cwd)
                print(f"  {rel}: removed additional const call site(s)")

    print(f"\nDone. Removed {total_removed} 'const' keyword(s) total.")
    print("Run `flutter analyze` now — paste the result and I'll check it.")

if __name__ == "__main__":
    main()