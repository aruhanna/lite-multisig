#!/usr/bin/env python3
# Export the LiteMultisig ABI with solc.
import argparse
import json
import pathlib
import subprocess
import sys


def main() -> int:
    parser = argparse.ArgumentParser(description='Export the LiteMultisig ABI.')
    parser.add_argument('--solc', default='solc')
    parser.add_argument('--source', default='contracts/LiteMultisig.sol')
    parser.add_argument('--output', default='build/LiteMultisig.abi.json')
    args = parser.parse_args()

    source = pathlib.Path(args.source)
    if not source.is_file():
        print(f'missing source: {source}', file=sys.stderr)
        return 2

    command = [args.solc, '--combined-json', 'abi', str(source)]
    result = subprocess.run(command, check=False, capture_output=True, text=True)
    if result.returncode != 0:
        sys.stderr.write(result.stderr)
        return result.returncode

    payload = json.loads(result.stdout)
    contracts = payload.get('contracts', {})
    key = next((name for name in contracts if name.endswith(':LiteMultisig')), None)
    if key is None:
        print('LiteMultisig ABI not found', file=sys.stderr)
        return 3

    abi = contracts[key]['abi']
    output = pathlib.Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(abi, indent=2) + '\n', encoding='utf-8')
    print(f'wrote {output}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
