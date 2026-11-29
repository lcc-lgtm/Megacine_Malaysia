import os, re
emoji_re = re.compile(r'[\U0001F300-\U0001FAFF☀-➿]')
for root, _, files in os.walk('mobile-app/lib'):
    for f in files:
        if f.endswith('.dart'):
            p = os.path.join(root, f)
            with open(p, 'r', encoding='utf-8') as fh:
                for i, line in enumerate(fh, 1):
                    m = emoji_re.findall(line)
                    if m:
                        print(f'{p}:{i}')
