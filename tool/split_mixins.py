"""Split a big Dart class into mixin parts (same library, `part` files).

usage: python3 tool/split_mixins.py <file> <ClassName> <part>:<member,...> ...
Members not listed stay in the class. Each mixin declares the members it
borrows from other parts or from the class as abstract members, so the class
still exposes the same API.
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
                if seen and depth == 0 and s.rstrip().endswith(('}', ';')): break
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


def signature(lines, b):
    """The declaration without its body, ending in ';'."""
    seg = [l for l in lines[b[0]:b[1] + 1]]
    while seg and (seg[0].strip().startswith('//') or seg[0].strip().startswith('@')):
        seg = seg[1:]
    out = []
    for l in seg:
        s = strip_strings(l)
        depth = 0; cut = len(s)
        for i, c in enumerate(s):
            if c == '(': depth += 1
            elif c == ')': depth -= 1
            elif depth == 0 and c in '{;': cut = i; break
            elif depth == 0 and s[i:i+2] == '=>': cut = i; break
        out.append(l[:cut].rstrip() if cut < len(l) else l)
        if cut < len(s):
            break
    text = ' '.join(x.strip() for x in out if x.strip())
    text = re.sub(r'\s+', ' ', text).rstrip(';').rstrip()
    text = re.sub(r'\s+(async\*?|sync\*)$', '', text)
    if text.startswith('static '):
        text = text[len('static '):]
    return text


def main():
    path = pathlib.Path(sys.argv[1]); cls = sys.argv[2]
    groups = {}
    for spec in sys.argv[3:]:
        part, members = spec.split(':', 1)
        groups[part] = members.split(',')
    lines = path.read_text().split('\n')
    cs = [i for i, l in enumerate(lines) if l.startswith('class %s ' % cls)][0]
    m = re.search(r'\bextends\s+([\w<>]+)', lines[cs])
    base = m.group(1) if m else 'Object'
    end = max(i for i, l in enumerate(lines) if l.strip() == '}')
    blocks = blocks_of(lines, cs + 1, end)
    owner = {}
    for b in blocks:
        owner[name_of(lines, b)] = b
    part_of = {}
    for part, members in groups.items():
        for m in members: part_of[m] = part

    def is_field(b):
        seg = [l for l in lines[b[0]:b[1] + 1] if l.strip() and not l.strip().startswith('//')]
        return len(seg) == 1 and seg[0].rstrip().endswith(';') and '(' not in seg[0]

    texts = {}; borrow = {}
    for b in blocks:
        n = name_of(lines, b)
        if n in part_of:
            seg = lines[b[0]:b[1] + 1]
            while seg and seg[0].strip().startswith('// ---'): seg = seg[1:]
            texts.setdefault(part_of[n], []).append('\n'.join(seg))
    for part, segs in texts.items():
        body = '\n\n'.join(segs)
        mine = set(groups[part])
        need = []
        for n in owner:
            if n in mine or n is None: continue
            if re.search(r'(?<![\w.])%s\b' % re.escape(n), body) and n not in need:
                need.append(n)
        borrow[part] = need

    # order: parts that are borrowed come first
    deps = {p: list(dict.fromkeys(part_of[n] for n in borrow[p] if n in part_of)) for p in groups}
    order = []; temp = set()
    def visit(p):
        if p in order: return
        if p in temp: raise SystemExit('cycle: %s' % p)
        temp.add(p)
        for d in deps[p]: visit(d)
        temp.discard(p); order.append(p)
    for p in groups: visit(p)

    mixname = lambda p: '_' + ''.join(w.capitalize() for w in p.split('_'))
    # class members declared abstract in a part need an @override on the class
    need_override = set()
    for p in groups:
        for n in borrow[p]:
            if n not in part_of:
                need_override.add(n)

    kept = []
    for b in blocks:
        n = name_of(lines, b)
        if n in part_of: continue
        seg = lines[b[0]:b[1] + 1]
        if n in need_override and not any(l.strip() == '@override' for l in seg):
            seg = ['  @override'] + seg
        kept.append(seg)
    decl = lines[cs].rstrip()
    assert decl.endswith('{'), decl
    decl = decl[:-1].rstrip() + ' with %s {' % ', '.join(mixname(p) for p in order)
    head = lines[:cs]
    new = '\n'.join(head) + '\n' + decl + '\n' + '\n\n'.join('\n'.join(k) for k in kept) + '\n' + '\n'.join(lines[end:])
    nl = new.split('\n')
    idxs = [i for i, l in enumerate(nl) if l.startswith('import ')]
    nl[max(idxs) + 1:max(idxs) + 1] = [''] + ["part '%s.dart';" % p for p in order]
    path.write_text('\n'.join(nl))
    for part in order:
        mix = mixname(part)
        on = [base] + [mixname(d) for d in deps[part]]
        avail = set()
        for d in deps[part]:
            avail |= set(groups[d]) | set(borrow[d])
        absents = []
        for n in borrow[part]:
            if n in part_of or n in avail: continue
            b = owner[n]
            if is_field(b):
                t = re.sub(r'\s*=\s*.*$', '', signature(lines, b))
                if ' get ' in t or t.startswith('get '):
                    absents.append('  %s;' % t)
                else:
                    t = re.sub(r'^(final|late|const|static)\s+', '', t)
                    t = t.rsplit(' ', 1)[0]
                    absents.append('  %s get %s;' % (t, n))
            else:
                absents.append('  %s;' % signature(lines, b))
        body = '\n\n'.join(texts.get(part, []))
        (path.parent / (part + '.dart')).write_text(
            "part of '%s';\n\nmixin %s on %s {\n%s\n%s\n}\n" % (
                path.name, mix, ', '.join(on), '\n'.join(absents), body))
    print('order', order)
    for p in order: print(' ', p, 'borrows', borrow[p])


main()
