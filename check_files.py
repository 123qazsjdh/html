# -*- coding: utf-8 -*-
"""校验 html 工程文件：XML/JSON 合法性 + pbxproj/Swift 括号配平（跳过字符串与注释）"""
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ok = True

def check_xml(path):
    global ok
    try:
        ET.parse(path)
        print(f"XML OK    {path.relative_to(ROOT)}")
    except Exception as e:
        ok = False
        print(f"XML FAIL  {path.relative_to(ROOT)}: {e}")

def check_json(path):
    global ok
    try:
        json.loads(path.read_text(encoding="utf-8"))
        print(f"JSON OK   {path.relative_to(ROOT)}")
    except Exception as e:
        ok = False
        print(f"JSON FAIL {path.relative_to(ROOT)}: {e}")

def skip_ws(text, i):
    while i < len(text) and text[i] in " \t\r\n":
        i += 1
    return i

def balanced(path):
    """跳过字符串字面量和 /* */ 注释后检查 () {} [] 配平"""
    global ok
    text = path.read_text(encoding="utf-8")
    stack = []
    pairs = {')': '(', '}': '{', ']': '['}
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == '/' and i + 1 < n and text[i+1] == '*':
            j = text.find('*/', i + 2)
            i = n if j == -1 else j + 2
            continue
        if c == '//' :
            if i + 1 < n and text[i+1] == '/':
                j = text.find('\n', i + 2)
                i = n if j == -1 else j + 1
                continue
        if c == '"' or c == "'":
            q = c
            i += 1
            while i < n:
                if text[i] == '\\':
                    i += 2
                    continue
                if text[i] == q:
                    break
                i += 1
            i += 1
            continue
        if c in '({[':
            stack.append(c)
        elif c in ')}]':
            if not stack or stack[-1] != pairs[c]:
                ok = False
                line = text.count('\n', 0, i) + 1
                print(f"BAL FAIL  {path.relative_to(ROOT)}: 第 {line} 行附近括号不匹配 (期望 {pairs[c]}, 栈顶 {stack[-1] if stack else None})")
                return
            stack.pop()
        i += 1
    if stack:
        ok = False
        print(f"BAL FAIL  {path.relative_to(ROOT)}: 未闭合括号 {len(stack)} 个")
    else:
        print(f"BAL OK    {path.relative_to(ROOT)}")

xmls = [ROOT / "HTMLRunner/Info.plist",
        ROOT / "HTMLRunner.xcodeproj/xcshareddata/xcschemes/HTMLRunner.xcscheme"]
jsons = [ROOT / "HTMLRunner/Assets.xcassets/Contents.json",
         ROOT / "HTMLRunner/Assets.xcassets/AppIcon.appiconset/Contents.json"]
for p in xmls: check_xml(p)
for p in jsons: check_json(p)

for p in sorted((ROOT / "HTMLRunner").glob("*.swift")):
    balanced(p)
balanced(ROOT / "HTMLRunner.xcodeproj/project.pbxproj")

print("\n结果:", "全部通过" if ok else "存在错误")
sys.exit(0 if ok else 1)
