#!/usr/bin/env python3
"""Compare this testing release with the original JSQ project ZIP. Requires Python 3."""
import argparse
from collections import Counter
from pathlib import Path, PurePosixPath
import re
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
CALCULATOR = "JSQMessagesBubblesSizeCalculator"

def code_only(source):
    pattern = r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/'
    return re.sub(pattern, lambda m: '""' if m[0][0] == '"' else '\n' * m[0].count('\n') + ' ', source, flags=re.S)

def objc_methods(source):
    source = code_only(source)
    scopes = re.compile(r'^\s*@(implementation|interface|protocol)\s+(\w+)(\s*\([^)]*\))?[^;\n]*\n(.*?)^\s*@end\b', re.M | re.S)
    signatures = re.compile(r'^[ \t]*([+-])\s*\([^)]*\)\s*(\w+)([^;{]*)[;{]', re.M)
    found = Counter()
    for scope in scopes.finditer(source):
        kind, owner, category, body = scope.groups()
        for sign, name, rest in signatures.findall(body):
            if rest.lstrip().startswith(':'):
                name += ':' + ''.join(label + ':' for label in re.findall(r'\b(\w+)\s*:', rest))
            found[(kind, owner, (category or '').strip(), sign + name)] += 1
    return found

def c_functions(source):
    return Counter(re.findall(r'^(?:static\s+)?(?:[A-Za-z_]\w*[ \t*]+)+?([A-Za-z_]\w*)\s*\([^;{}]*\)\s*\{', code_only(source), re.M))

def swift_functions(source, legacy):
    found = Counter()
    for name, parameters in re.findall(r'\bfunc\s+(\w+)\s*\(([^()]*)\)', code_only(source)):
        labels = []
        for index, parameter in enumerate(filter(str.strip, parameters.split(','))):
            names = parameter.split(':', 1)[0].split()
            labels.append('_' if legacy and index == 0 and len(names) == 1 else names[0])
        found[(name, tuple(labels))] += 1
    return found

def connections(data):
    tree = ET.fromstring(data)
    result = Counter()
    for owner in tree.iter():
        for group in owner.findall('connections'):
            for entry in group:
                result[(owner.get('id'), entry.tag, tuple(sorted(entry.attrib.items())))] += 1
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('original_zip', type=Path)
    args = parser.parse_args()
    totals = Counter()
    issues = []
    with ZipFile(args.original_zip) as original:
        roots = [PurePosixPath(n).parent for n in original.namelist()
                 if PurePosixPath(n).name == 'JSQMessagesViewController.podspec' and '__MACOSX' not in PurePosixPath(n).parts]
        if len(roots) != 1:
            parser.error('Expected the original ZIP containing one JSQMessagesViewController.podspec.')
        for info in original.infolist():
            path = PurePosixPath(info.filename)
            if info.is_dir() or '__MACOSX' in path.parts or path.name == '.DS_Store' or path.name.startswith('._'):
                continue
            try:
                relative = path.relative_to(roots[0])
            except ValueError:
                continue
            if '..' in relative.parts or relative.is_absolute():
                parser.error('Invalid project path in archive.')
            file = ROOT / relative
            totals['Original files'] += 1
            if not file.is_file():
                issues.append(f'Missing {relative}')
                continue
            old, new = original.read(info), file.read_bytes()
            if new == old:
                totals['Byte-identical original files'] += 1
            if path.suffix == '.h':
                totals['Original headers'] += 1
            if path.suffix == '.h' or path.stem == CALCULATOR:
                if new != old:
                    issues.append(f'Byte comparison failed for {relative}')
            comparisons = []
            if path.suffix in {'.h', '.m'}:
                a, b = old.decode(), new.decode()
                comparisons.append(('Objective-C methods' if path.suffix == '.m' else 'Header method declarations',
                                    objc_methods(a), objc_methods(b)))
                if path.suffix == '.m':
                    comparisons.append(('C functions', c_functions(a), c_functions(b)))
            elif path.suffix == '.swift':
                comparisons.append(('Swift functions with argument labels', swift_functions(old.decode(), True),
                                    swift_functions(new.decode(), False)))
            elif path.suffix in {'.xib', '.storyboard'}:
                comparisons.append(('Interface Builder connections', connections(old), connections(new)))
            for label, baseline, candidate in comparisons:
                totals[label] += sum(baseline.values())
                for missing in (baseline - candidate):
                    issues.append(f'{relative}: missing {label} {missing}')
    for label, count in totals.items():
        print(f'{label}: {count}')
    for issue in issues:
        print(issue, file=sys.stderr)
    return int(bool(issues))

if __name__ == '__main__':
    sys.exit(main())
