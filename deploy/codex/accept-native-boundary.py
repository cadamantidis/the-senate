#!/usr/bin/env python3
"""Native boundary qualification is unavailable in this source distribution."""
import sys


if __name__ == '__main__':
    print('Native boundary qualification is unavailable in this distribution. '
          'Build an owner-reviewed package with the native verifier. No qualification report was created.', file=sys.stderr)
    sys.exit(78)
