#!/usr/bin/env python3
"""Swift 版の文言（`Services/LocalizedStrings.swift` と `PrivacyText`）を Dart へ写す。

正は Swift 版。Swift 側を直したら、このスクリプトを流し直す:

    python3 -I tool/import_strings.py

- `t(ja, en, vi)` だけの項目と、`t(...)` だけを返す関数を機械的に写す。
- それ以外（中に処理がある関数）は `lib/l10n/app_strings_manual.dart` に手で写す。
  このスクリプトは、手で写す必要がある名前を最後に一覧で出す。
- Swift 版のどこからも使われていない文言は写さない（指示書: 未使用文言は入れない）。
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]  # Swift 版のリポジトリ
SWIFT_SOURCES = [ROOT / d for d in ("App", "Models", "Services", "Shared", "Views", "Extensions", "osmPodShare")]
STRINGS = ROOT / "Services/LocalizedStrings.swift"
SETTINGS_VIEW = ROOT / "Views/Main/SettingsView.swift"
OUT = pathlib.Path(__file__).resolve().parents[1] / "lib/l10n/app_strings.g.dart"

TYPE_MAP = {"Int": "int", "String": "String", "Double": "double", "Bool": "bool", "Date": "DateTime", "[String]": "List<String>"}


def read_members(text: str, start_marker: str | None, indent: int) -> list[tuple[str, str, str]]:
    """(kind, header, body) を、文字列内の括弧を数えずに取り出す。"""
    lines = text.splitlines()
    begin = 0
    if start_marker:
        begin = next(i for i, l in enumerate(lines) if start_marker in l)
    pad = " " * indent
    head_re = re.compile(rf"^{pad}(?:static )?(var|func) ")
    members = []
    i = begin
    while i < len(lines):
        line = lines[i]
        m = head_re.match(line)
        if not m:
            i += 1
            continue
        chunk = [line]
        depth = brace_delta(line)
        while depth > 0:
            i += 1
            chunk.append(lines[i])
            depth += brace_delta(lines[i])
        src = "\n".join(chunk)
        header, body = split_header_body(src)
        members.append((m.group(1), header.strip(), body.strip()))
        i += 1
    return members


def brace_delta(line: str) -> int:
    depth, in_str, esc = 0, False, False
    for ch in line:
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
    return depth


def split_header_body(src: str) -> tuple[str, str]:
    in_str, esc = False, False
    for idx, ch in enumerate(src):
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch == "{":
            return src[:idx], src[idx + 1 : src.rstrip().rfind("}")]
    raise ValueError(src)


def split_args(s: str) -> list[str]:
    args, depth, in_str, esc, cur = [], 0, False, False, ""
    for ch in s:
        if in_str:
            cur += ch
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif ch == "," and depth == 0:
            args.append(cur.strip())
            cur = ""
            continue
        cur += ch
    if cur.strip():
        args.append(cur.strip())
    return args


def is_single_literal(s: str) -> bool:
    if not (s.startswith('"') and s.endswith('"')) or len(s) < 2:
        return False
    esc = False
    for ch in s[1:-1]:
        if esc:
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == '"':
            return False
    return True


def swift_literal_to_dart(s: str) -> str:
    assert is_single_literal(s), s
    inner, out, i = s[1:-1], "", 0
    while i < len(inner):
        ch = inner[i]
        if ch == "$":
            out += "\\$"
        elif ch == "\\" and inner[i + 1] == "(":
            depth, j = 1, i + 2
            while depth:
                depth += {"(": 1, ")": -1}.get(inner[j], 0)
                j += 1
            out += "${" + inner[i + 2 : j - 1].strip() + "}"
            i = j
            continue
        elif ch == "\\":
            out += inner[i : i + 2]
            i += 2
            continue
        else:
            out += ch
        i += 1
    return '"' + out + '"'


def strip_call(body: str, name: str) -> str | None:
    body = body.strip()
    if body.startswith("return "):
        body = body[len("return ") :].strip()
    if not body.startswith(name + "(") or not body.endswith(")"):
        return None
    inner = body[len(name) + 1 : -1]
    # 呼び出しが1つだけか（途中で閉じていないか）。
    depth, in_str, esc = 0, False, False
    for ch in inner:
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth < 0:
                return None
    return inner


def parse_params(header: str) -> list[tuple[str, str, str]] | None:
    """(外部ラベル or '', 内部名, Dart 型)。名前が食い違う引数は手で写す。"""
    m = re.search(r"\((.*)\)\s*->\s*String", header)
    if not m:
        return None
    params = []
    for p in split_args(m.group(1)):
        names, typ = p.split(":", 1)
        typ = typ.strip()
        if typ not in TYPE_MAP:
            return None
        parts = names.split()
        if len(parts) == 2 and parts[0] == "_":
            params.append(("", parts[1], TYPE_MAP[typ]))
        elif len(parts) == 1:
            params.append((parts[0], parts[0], TYPE_MAP[typ]))
        else:
            return None
    return params


def dart_signature(name: str, params: list[tuple[str, str, str]]) -> str:
    positional = [f"{t} {n}" for label, n, t in params if not label]
    named = [f"required {t} {n}" for label, n, t in params if label]
    inside = ", ".join(positional)
    if named:
        inside += (", " if inside else "") + "{" + ", ".join(named) + "}"
    return f"String {name}({inside})"


def used_names(names: list[str], own_text: str) -> set[str]:
    other = ""
    for d in SWIFT_SOURCES:
        for f in d.rglob("*.swift"):
            if f.resolve() != STRINGS.resolve():
                other += f.read_text(encoding="utf-8") + "\n"
    used = set()
    for n in names:
        if re.search(rf"\.{re.escape(n)}\b", other):
            used.add(n)
        # 文言どうしの参照（例: resolvedEpisodeTitle が untitledEpisode を使う）。
        elif len(re.findall(rf"(?<![\w.]){re.escape(n)}\b", own_text)) > 1:
            used.add(n)
    return used


# PrivacyView の画面に直接書かれた `PrivacyText.text(l, ja, en, vi)`。出てくる順に名前を付ける。
PRIVACY_VIEW_NAMES = [
    "networkTitle", "networkBody", "iCloudTitle", "iCloudBody", "filesTitle", "filesBody",
    "retentionTitle", "retentionBody", "osmPodPolicy", "osmPodPolicyFooter", "applePolicy",
    "appleMediaTerms", "googlePolicy", "relatedPolicies", "relatedPoliciesFooter",
]


def privacy_view_texts(src: str) -> list[str]:
    body = src[src.index("struct PrivacyView"):src.index("struct AutoPlayExcludedShowsView")]
    lit = r'("(?:[^"\\]|\\.)*")'
    pat = re.compile(r"PrivacyText\.text\(\s*l\s*,\s*" + lit + r"\s*,\s*" + lit + r"\s*,\s*" + lit + r"\s*\)", re.S)
    found = [m.groups() for m in pat.finditer(body)]
    if len(found) != len(PRIVACY_VIEW_NAMES):
        raise SystemExit(f"PrivacyView の文言の数が変わった: {len(found)}")
    return [
        f"  String get {name} => _t({swift_literal_to_dart(ja)}, {swift_literal_to_dart(en)}, {swift_literal_to_dart(vi)});"
        for name, (ja, en, vi) in zip(PRIVACY_VIEW_NAMES, found)
    ]


def main() -> int:
    strings_text = STRINGS.read_text(encoding="utf-8")
    members = read_members(strings_text, "// MARK: - General", 4)
    names = [re.match(r"(?:static )?(?:var|func) (\w+)", h).group(1) for _, h, _ in members]
    used = used_names(names, strings_text)

    getters, funcs, manual, unused = [], [], [], []
    for (kind, header, body), name in zip(members, names):
        if name not in used:
            unused.append(name)
            continue
        if kind == "var" and is_single_literal(body):
            getters.append(f"  String get {name} => {swift_literal_to_dart(body)};")
            continue
        inner = strip_call(body, "t")
        args = split_args(inner) if inner is not None else []
        if inner is None or len(args) != 3 or not all(is_single_literal(a) for a in args):
            manual.append(name)
            continue
        dart_args = ",\n    ".join(swift_literal_to_dart(a) for a in args)
        if kind == "var":
            getters.append(f"  String get {name} => _t(\n    {dart_args},\n  );")
        else:
            params = parse_params(header)
            if params is None:
                manual.append(name)
                continue
            funcs.append(f"  {dart_signature(name, params)} => _t(\n    {dart_args},\n  );")

    # PrivacyText（`text(l, ja, en, vi)` だけの関数）。
    settings_text = SETTINGS_VIEW.read_text(encoding="utf-8")
    privacy_src = settings_text[settings_text.index("enum PrivacyText") :]
    privacy_src = privacy_src[: privacy_src.index("\n}\n") + 3]
    privacy_members = read_members(privacy_src, None, 4)
    privacy, privacy_manual = [], []
    for kind, header, body in privacy_members:
        name = re.match(r"static func (\w+)", header).group(1)
        if name == "text":
            continue
        inner = strip_call(body, "text")
        args = split_args(inner) if inner is not None else []
        if inner is None or len(args) != 4 or not all(is_single_literal(a) for a in args[1:]):
            privacy_manual.append(name)
            continue
        dart_args = ",\n    ".join(swift_literal_to_dart(a) for a in args[1:])
        privacy.append(f"  String get {name} => _t(\n    {dart_args},\n  );")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        "// 生成ファイル。手で直さない。`python3 -I tool/import_strings.py` で作り直す。\n"
        "// 正は Swift 版 `Services/LocalizedStrings.swift` と `PrivacyText`（SettingsView.swift）。\n"
        "// ignore_for_file: unnecessary_brace_in_string_interps, non_constant_identifier_names\n\n"
        "part of 'app_strings.dart';\n\n"
        "mixin _GeneratedStrings on _StringsBase {\n"
        + "\n".join(getters + funcs)
        + "\n}\n\n"
        "mixin _GeneratedPrivacyText on _StringsBase {\n"
        + "\n".join(privacy)
        + "\n}\n\n"
        "/// プライバシー画面の本文（Swift は `PrivacyView` の中に直接書いている）。\n"
        "mixin _GeneratedPrivacyViewText on _StringsBase {\n"
        + "\n".join(privacy_view_texts(SETTINGS_VIEW.read_text(encoding="utf-8")))
        + "\n}\n",
        encoding="utf-8",
    )
    print(f"写した文言: {len(getters) + len(funcs)}（関数 {len(funcs)}）、PrivacyText: {len(privacy)}")
    print("手で写す LocalizedStrings:", ", ".join(manual) or "なし")
    print("手で写す PrivacyText:", ", ".join(privacy_manual) or "なし")
    print("未使用のため写さない:", ", ".join(unused) or "なし")
    return 0


if __name__ == "__main__":
    sys.exit(main())
