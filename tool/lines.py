"""Count the code lines in each Dart file: no blank lines, no comments, no
imports. A file over 150 is over the limit for this project."""
import pathlib
import sys


def code_lines(path):
    count = 0
    in_block = False
    for raw in path.read_text().split('\n'):
        line = raw.strip()
        if in_block:
            if '*/' in line:
                in_block = False
                line = line.split('*/', 1)[1].strip()
            else:
                continue
        if line.startswith('/*'):
            if '*/' not in line:
                in_block = True
            continue
        if not line or line.startswith('//') or line.startswith('import '):
            continue
        count += 1
    return count


def main():
    roots = sys.argv[1:] or ['lib']
    rows = []
    for root in roots:
        for path in pathlib.Path(root).rglob('*.dart'):
            text = str(path)
            if '/generated/' in text or text.endswith('.g.dart'):
                continue
            rows.append((code_lines(path), text))
    rows.sort(reverse=True)
    over = [r for r in rows if r[0] > 150]
    for count, text in rows[:25]:
        flag = 'OVER' if count > 150 else '    '
        print('%s %4d %s' % (flag, count, text))
    print('\n%d files over 150 code lines' % len(over))


if __name__ == '__main__':
    main()
