#!/usr/bin/env python3
"""Записывает реплики тренера из lines.json в assets/coach_voice/<язык>/.

  OPENROUTER_API_KEY=… python3 tool/coach_voice/make.py <папка для исходных WAV> [--check]

Готовые записи не переписываются: удали WAV, чтобы записать фразу заново.
С --check каждая запись сверяется обратной расшифровкой (это платно).
Итог — report.json в той же папке. Запросы строго по одному: на два сразу
OpenRouter отвечает 402 по лимиту одновременных трат.
Работает на Mac (afconvert). Ключ берётся только из окружения.
"""
import array, base64, concurrent.futures as cf, difflib, json, os, re, subprocess, sys, time
import urllib.error, urllib.request, wave

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, '..', '..', 'assets', 'coach_voice')
RAW = sys.argv[1]
CHECK = '--check' in sys.argv
KEY = os.environ['OPENROUTER_API_KEY']
VOICE = 'Achird'
LANG = {'ru': 'Russian', 'en': 'English'}
STYLE = ('Say exactly the supplied line in {lang}. A friendly coach talking to one person, natural and warm, '
         'conversational pace, a light smile. {mood} Dry close voice, no music or extra sounds.')
RMS, PEAK = 0.10, 0.95


def post(path, body):
    for wait in (3, 8, 20, 40, None):
        req = urllib.request.Request('https://openrouter.ai/api/v1/' + path, json.dumps(body).encode(),
                                     {'Authorization': 'Bearer ' + KEY, 'Content-Type': 'application/json'})
        try:
            return urllib.request.urlopen(req, timeout=60).read()
        except urllib.error.HTTPError as e:
            text = e.read()[:300]
            if wait is None or e.code not in (402, 429, 500, 502, 503):
                raise RuntimeError(f'{path} {e.code} {text!r}')
        except (urllib.error.URLError, TimeoutError):
            if wait is None:
                raise
        time.sleep(wait)


def words(s):
    return re.sub(r'[^\w ]', ' ', s.lower().replace('ё', 'е').replace('-', ' ')).split()


def level(src, dst):
    """Одна громкость у всех и без тишины по краям."""
    with wave.open(src) as w:
        rate, a = w.getframerate(), array.array('h', w.readframes(w.getnframes()))
    loud = [i for i, x in enumerate(a) if abs(x) > 500]
    a = a[max(0, loud[0] - rate // 25):loud[-1] + rate // 6]
    voiced = [x for x in a if abs(x) > 500]
    rms = (sum(x * x for x in voiced) / len(voiced)) ** .5 / 32768
    gain = min(RMS * 1.6 / rms, PEAK * 32767 / max(abs(x) for x in a))
    with wave.open(dst, 'wb') as w:
        w.setparams((1, 2, rate, 0, 'NONE', ''))
        w.writeframes(array.array('h', (int(x * gain) for x in a)).tobytes())
    return len(a) / rate


def one(job):
    lang, name, mood, text = job
    raw = os.path.join(RAW, f'{lang}-{name}.wav')
    out = os.path.join(ASSETS, lang, name + '.m4a')
    row = {'id': f'{lang}/{name}', 'want': text}
    try:
        if not os.path.exists(raw):
            data = post('audio/speech', {'model': 'google/gemini-3.8-flash-lite-tts', 'voice': VOICE, 'input': text,
                        'instructions': STYLE.format(lang=LANG[lang], mood=mood), 'response_format': 'wav'})
            with open(raw, 'wb') as f:
                f.write(data)
        row['seconds'] = round(level(raw, raw + '.tmp'), 2)
        subprocess.run(['afconvert', '-f', 'm4af', '-d', 'aac', '-b', '48000', raw + '.tmp', out], check=True)
        with open(raw + '.tmp', 'rb') as f:
            sound = base64.b64encode(f.read()).decode()
        os.remove(raw + '.tmp')
        if not CHECK:
            return row
        heard = json.loads(post('chat/completions', {'model': 'google/gemini-3.5-flash', 'messages': [{'role': 'user', 'content': [
            {'type': 'text', 'text': f'Transcribe this {LANG[lang]} audio verbatim. Output only the transcript.'},
            {'type': 'input_audio', 'input_audio': {'data': sound, 'format': 'wav'}}]}]}))
        row['heard'] = heard['choices'][0]['message']['content'].strip()
        row['match'] = round(difflib.SequenceMatcher(None, words(text), words(row['heard'])).ratio(), 2)
    except Exception as e:
        row['error'] = f'{type(e).__name__} {e}'
    return row


lines = json.load(open(os.path.join(HERE, 'lines.json'), encoding='utf-8'))
jobs = [(lang, f'{k}-{i + 1}', v['mood'], t) for lang in LANG for k, v in lines.items() for i, t in enumerate(v[lang])]
os.makedirs(RAW, exist_ok=True)
with cf.ThreadPoolExecutor(1) as pool:
    rows = []
    for row in pool.map(one, jobs):
        rows.append(row)
        if 'error' in row or row.get('match', 1) != 1:
            print(json.dumps(row, ensure_ascii=False), flush=True)
json.dump(rows, open(os.path.join(RAW, 'report.json'), 'w'), ensure_ascii=False, indent=1)
print(f'{len(rows)} clips, errors {sum("error" in r for r in rows)}')
