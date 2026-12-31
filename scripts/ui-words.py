#!/usr/bin/env python3
# ui-words VER 6 · 31.12.2026 · общий гейт приложений ODV999 из комплекта TeamOps app-gates, без своих правок; локальный путь к правилу убран: репозиторий открытый
# Не пускает служебные слова (Beta, пилот, тестовый сервер…) в тексты, которые видит человек.
# Запуск: python3 scripts/ui-words.py [корень] [--ref КОММИТ]. Выход 1, если нашёл.
# Исключения: scripts/ui-words-allow.txt, строка «кусок пути или текста # причина». Без причины не действует.
import json, os, re, subprocess, sys
RX = re.compile(r"""(?<![\w-])(?:beta|bêta|bèta|βeta)(?![\w-])|(?<![а-яё])бет[аыуе](?![а-яё])|бета-верси|베타|ベータ|β版|测试版|測試版|公测|बीटा|เบต้า|تجريبي
|(?<![а-яё])пилот(?:н[а-яё]+|а|е|у|ом)?(?![а-яё])|\bpilot\ (?:version|build|test|server|phase)\b|\b(?:for|start|in|join)\ (?:the\ |this\ )?pilot\b|\bOpenRouter\b
|(?<![а-яё])тестов(?:ая|ый|ое|ые|ой|ую|ого|ому|ым|ых|ыми|ом)(?![а-яё])|\btest[- ](?:server|build|version|mode|copy|access|budget)\b|\bTest(?:version|server|modus)\w*|\bstaging\b|\bMVP\b
|[(（]\s?(?:тест|test|prueba|teste|prova|परीक्षण|测试|測試|テスト|테스트|اختبار|thử nghiệm|deneme|ทดสอบ|tes|uji\ coba|pilot[a-zż]*|पायलट|試験版|시범|試點|试点|ทดลอง)\s?[)）]
|^\s*thử\ nghiệm\s*$|bản\ thử\ nghiệm|сборк[а-яё]+\ (?:для\ )?разработ[а-яё]+|\b(?:development|dev|debug)\ (?:build|version)\b
|(?<![а-яё])заглушк[а-яё]+|\blorem\ ipsum\b|(?-i:\bTODO\b)""", re.I | re.X)
KEYS = 'पायलट 試験 시범 試點 试点 ทดลอง uji openrouter beta bêta bèta бет 베타 ベータ β 测试 測試 公测 बीटा परीक्षण เบต้า ทดสอบ تجريبي اختبار пилот pilot тест test разработ development dev debug staging mvp заглуш lorem todo prueba prova テスト 테스트 thử deneme (tes （tes ( tes'.split(' ')
KEYS = [k for k in KEYS if len(k) > 1 or k == 'β']
def hit(s):  # быстрый отсев до тяжёлого выражения
    l = s.lower()
    return RX.search(s) if any(k in l for k in KEYS) else None
TEXT = re.compile(r"(^|/)(lib|src)/.*\.(dart|tsx?|jsx?|kt|swift)$|(^|/)(l10n|i18n|locales?|translations|lang)/.*\.(json|arb|ts)$|(^|/)assets/.*\.json$|\.arb$|(^|/)[a-z]{2}(-[A-Za-z]+)?\.(json|arb)$|\.lproj/.*\.strings$|res/values[^/]*/strings\.xml$")
SKIP = re.compile(r"(^|/)(build|node_modules|vendor|\.dart_tool|test|tests|__tests__|integration_test|tool|tools|scripts|docs|design[^/]*|fixtures)/|\.g\.dart$|\.(test|spec)\.[tj]sx?$|dictionar|wordlist|words_|/words/|corpus|anagram|/rings/")
# Только предупреждение: в согласии и в настройке своего ключа такие слова законны.
WARN = re.compile(r"\b(?:JSON|Supabase|backend|endpoint|token)\b|\b[A-Z]-\d{2}\b")
STR = re.compile(r"'''(.*?)'''|\"\"\"(.*?)\"\"\"|'((?:\\.|[^'\\\n])*)'|\"((?:\\.|[^\"\\\n])*)\"|`((?:\\.|[^`\\])*)`", re.S)
def human(s):  # похоже на текст для человека, а не на ключ, путь или адрес
    s = s.strip()
    if not s or '://' in s or s.startswith(('package:', 'assets/', './', '../', '/', 'dart:')): return False
    return not re.fullmatch(r"[a-z0-9_.\-/:$]+", s)
def strings(path, t):
    if path.endswith(('.json', '.arb')):
        def walk(o, k=''):
            if isinstance(o, dict):
                for a, b in o.items():
                    if not str(a).startswith('@'): yield from walk(b, f'{k}.{a}')
            elif isinstance(o, list):
                for i, b in enumerate(o): yield from walk(b, f'{k}[{i}]')
            elif isinstance(o, str): yield k, o
        try: yield from walk(json.loads(t))
        except ValueError: pass
        return
    if path.endswith('.xml'):
        for m in re.finditer(r'<string name="([^"]+)"[^>]*>(.*?)</string>', t, re.S): yield m[1], m[2]
        return
    t = re.sub(r"(?m)^\s*(//|\*|/\*).*$", lambda m: ' ' * len(m[0]), t)  # комментарии, номера строк целы
    for m in STR.finditer(t):
        yield m.start(), next(g for g in m.groups() if g is not None)
def main():
    a = sys.argv[1:]; ref = None
    if '--ref' in a: i = a.index('--ref'); ref = a[i + 1]; del a[i:i + 2]
    root = a[0] if a else '.'
    git = lambda *c: subprocess.run(['git', '-C', root, *c], capture_output=True, check=True).stdout.decode('utf-8', 'replace')
    files = [f for f in (git('ls-tree', '-r', '-z', '--name-only', '--full-tree', ref) if ref else git('ls-files', '-z')).split('\0') if TEXT.search(f) and not SKIP.search(f)]
    big = []  # данные игр больше 2 МБ (корпуса, уровни) — не тексты экрана
    if ref: sizes = {l.split('\t', 1)[1]: int(l.split()[3]) for l in git('ls-tree', '-r', '-l', '-z', '--full-tree', ref).split('\0') if l and l.split()[3].isdigit()}
    else: sizes = {f: os.path.getsize(os.path.join(root, f)) for f in files if os.path.exists(os.path.join(root, f))}
    big = [f for f in files if '/assets/' in '/' + f and 'l10n' not in f and sizes.get(f, 0) > 2_000_000]
    big = set(big); skipped = []
    if not files: print('⛔ ui-words: не нашёл ни одного файла с текстами, проверка ничего не проверила'); return 2
    allow = []
    p = os.path.join(root, 'scripts/ui-words-allow.txt')
    if os.path.exists(p):
        for l in open(p, encoding='utf-8'):
            k, _, why = l.partition('#')
            if k.strip() and why.strip(): allow.append(k.strip())
    def texts():
        if not ref:
            for f in files:
                try: yield f, open(os.path.join(root, f), encoding='utf-8', errors='replace').read()
                except OSError: pass
            return
        out = subprocess.run(['git', '-C', root, 'cat-file', '--batch'], input='\n'.join(f'{ref}:{f}' for f in files).encode() + b'\n', capture_output=True, check=True).stdout
        i = 0
        for f in files:
            j = out.index(b'\n', i); size = int(out[i:j].split()[-1]); yield f, out[j + 1:j + 1 + size].decode('utf-8', 'replace'); i = j + size + 2
    n = bad = 0; warn = {}
    for f, t in texts():
        if f in big and not (re.search(r'"en"\s*:', t) and re.search(r'"(?:ru|de|fr)"\s*:', t)): skipped.append(f); continue  # не переводы
        n += 1
        if not hit(t) and not WARN.search(t): continue
        for where, s in strings(f, t):
            w = WARN.search(s)
            if w and human(s): warn.setdefault(f, []).append(w[0])
            m = hit(s)
            if m and '/assets/' in '/' + f and ' ' not in s.strip() and len(s.strip()) <= 14: continue  # слово из игрового словаря
            if m and human(s) and not any(k in f or k in s for k in allow):
                bad += 1
                if isinstance(where, int): where = f"строка {t.count(chr(10), 0, where) + 1}"
                print(f"⛔ {f} · {where} · «{m[0]}» · {' '.join(s.split())[:110]}")
    if skipped: print(f"ℹ️ Пропущены данные больше 2 МБ без переводов: {len(skipped)} (например {skipped[0]})")
    if warn: print(f"⚠️ Технических слов: {sum(map(len, warn.values()))} (JSON, коды сцен…), выпуск не держат. Проверь глазами: " + ', '.join(sorted(warn, key=lambda f: -len(warn[f]))[:4]))
    if bad: print(f'\n⛔ Служебных слов на экране: {bad} (файлов {n}). Убрать. Законное слово — в scripts/ui-words-allow.txt с причиной.'); return 1
    print(f'✅ ui-words: файлов {n}, служебных слов нет'); return 0
sys.exit(main())
