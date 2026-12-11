"""Split a big Dart class into extension parts in the same library.

usage: python3 tool/split_parts.py <file> <ClassName> <part_name>:<member,member> ...
Members left unlisted stay in the class. emit( is rewritten to _emit( in parts.
"""
import re, sys, pathlib


def strip_strings(s):
    out = []; i = 0; q = None
    while i < len(s):
        c = s[i]
        if q:
            if c == '\\': i += 2; continue
            if c == q: q = None
            i += 1; continue
        if c in '"\'': q = c; i += 1; continue
        if s[i:i+2] == '//': break
        out.append(c); i += 1
    return ''.join(out)


def blocks_of(lines, start, stop, indent=2):
    out = []; i = start
    pat = re.compile(r'^ {%d}\S' % indent)
    while i < stop:
        if pat.match(lines[i]):
            depth = 0; seen = False; k = i
            while k < stop:
                s = strip_strings(lines[k])
                depth += s.count('{') - s.count('}')
                if '{' in s: seen = True
                if seen and depth == 0: break
                if not seen and s.rstrip().endswith(';'): break
                k += 1
            out.append((i, k)); i = k + 1
        else:
            i += 1
    return out


def name_of(lines, b):
    for l in lines[b[0]:b[1] + 1]:
        t = l.strip()
        if not t or t.startswith('//') or t.startswith('@'): continue
        m = re.search(r'\bget (\w+)', t) or re.search(r'(\w+)\s*[(=;]', t)
        return m.group(1) if m else None
    return None


def main():
    path = pathlib.Path(sys.argv[1]); cls = sys.argv[2]
    groups = {}
    for spec in sys.argv[3:]:
        part, members = spec.split(':', 1)
        groups[part] = members.split(',')
    lines = path.read_text().split('\n')
    cs = [i for i, l in enumerate(lines) if l.startswith('class %s ' % cls) or l.startswith('class %s{' % cls)][0]
    end = max(i for i, l in enumerate(lines) if l.strip() == '}')
    blocks = blocks_of(lines, cs + 1, end)
    by_name = {}
    for b in blocks:
        by_name.setdefault(name_of(lines, b), []).append(b)
    part_of = {}
    for part, members in groups.items():
        for m in members:
            part_of[m] = part
    # drop the listed members from the class, keep the rest
    drop = set()
    texts = {}
    for b in blocks:
        n = name_of(lines, b)
        if n in part_of:
            drop.add(id(b))
            seg = lines[b[0]:b[1] + 1]
            while seg and seg[0].strip().startswith('// ---'): seg = seg[1:]
            texts.setdefault(part_of[n], []).append('\n'.join(seg))
    kept = [lines[b[0]:b[1] + 1] for b in blocks if id(b) not in drop]
    head = lines[:cs + 1]
    tail = lines[end:]
    new = '\n'.join(head) + '\n' + '\n\n'.join('\n'.join(k) for k in kept) + '\n' + '\n'.join(tail)
    nl = new.split('\n')
    idxs = [i for i, l in enumerate(nl) if l.startswith('import ')]
    nl[max(idxs) + 1:max(idxs) + 1] = [''] + ["part '%s.dart';" % p for p in groups]
    path.write_text('\n'.join(nl))
    d = path.parent
    for part, segs in texts.items():
        body = '\n\n'.join(segs).replace('emit(', '_emit(')
        (d / (part + '.dart')).write_text(
            "part of '%s';\n\nextension _%s on %s {\n%s\n}\n" % (path.name, ''.join(w.capitalize() for w in part.split('_')), cls, body))
    print('split', path.name, '->', {p: len(s) for p, s in texts.items()}, 'kept', len(kept))


main()
