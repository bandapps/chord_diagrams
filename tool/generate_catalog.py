#!/usr/bin/env python3
"""
Generates chord catalog .inc files from chords-db JSON files.

Usage:
    python3 tool/generate_catalog.py src/chords_db_guitar.json guitar
    python3 tool/generate_catalog.py reference/chords-db/lib/ukulele.json ukulele

The guitar catalog uses the curated src/chords_db_guitar.json (529 entries),
not the raw chords-db guitar.json (828 entries).

The JSON file is the output of the chords-db project. Each chord has a key,
suffix, and an array of positions with frets (int array), fingers (int array),
barres (int array), baseFret (int), and capo (bool).

Output files are written to src/chord_diagrams_catalog_<instrument>.inc.
"""

import json
import os
import sys


def fret_to_char(f: int) -> str:
    if f < 0:
        return 'x'
    return str(f)


def encode_position(label: str, pos: dict) -> str:
    frets = pos['frets']
    fingers = pos.get('fingers', [0] * len(frets))
    barres = pos.get('barres', [])
    base_fret = pos.get('baseFret', 1)
    capo = pos.get('capo', False)

    # The renderer draws the capo as a bar across every string. chords-db
    # marks some voicings with capo although a string is played open; that
    # bar would tell the player to fret the open string, so drop the flag.
    if capo and 0 in frets:
        print(f'warning: {label} {frets} (baseFret {base_fret}): '
              f'capo with open string, writing capo=false', file=sys.stderr)
        capo = False

    frets_str = ''.join(fret_to_char(f) for f in frets)
    fingers_str = ''.join(str(f) for f in fingers)
    barres_str = ','.join(str(b) for b in barres)
    capo_str = 'true' if capo else 'false'

    return f'{{{base_fret}, "{frets_str}", "{fingers_str}", "{barres_str}", {capo_str}}}'


def format_label(key: str, suffix: str) -> str:
    formatted_key = key.replace('sharp', '#')
    if suffix == 'major':
        return formatted_key
    elif suffix == 'minor':
        formatted_suffix = 'm'
    else:
        formatted_suffix = suffix.replace('sharp', '#')
    return formatted_key + formatted_suffix


def main():
    if len(sys.argv) < 3:
        print(f'Usage: {sys.argv[0]} <chords.json> <instrument>', file=sys.stderr)
        print(f'  instrument: guitar | ukulele', file=sys.stderr)
        sys.exit(1)

    json_path = sys.argv[1]
    instrument = sys.argv[2]

    with open(json_path) as f:
        data = json.load(f)

    strings = data.get('main', {}).get('strings', 6)
    all_chords: dict[str, list[dict]] = {}

    for key, chord_list in data['chords'].items():
        for chord in chord_list:
            suffix = chord['suffix']
            positions = chord['positions']

            if positions and len(positions[0]['frets']) != strings:
                continue

            label = format_label(key, suffix)
            all_chords[label] = positions

    # Generate .inc
    var_name = f'kChordPositions_{instrument.capitalize()}'
    lines = []
    lines.append(
        'static const std::unordered_map<std::string, '
        'std::vector<ChordPositionData>>'
    )
    lines.append(f'    {var_name} = {{')

    for label in sorted(all_chords.keys()):
        positions = all_chords[label]
        pos_strs = [encode_position(label, p) for p in positions]
        line = f'        {{"{label}", {{{", ".join(pos_strs)}}}}},'
        lines.append(line)

    # Remove trailing comma from last entry
    lines[-1] = lines[-1].rstrip(',')

    lines.append('};')

    output = '\n'.join(lines) + '\n'

    # Write to src/
    script_dir = os.path.dirname(os.path.abspath(__file__))
    out_path = os.path.join(script_dir, '..', 'src',
                            f'chord_diagrams_catalog_{instrument}.inc')
    out_path = os.path.normpath(out_path)

    with open(out_path, 'w') as f:
        f.write(output)

    print(f'Generated {len(all_chords)} chord entries ({strings} strings) -> {out_path}')


if __name__ == '__main__':
    main()
