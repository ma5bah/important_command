#!/usr/bin/env python3
"""Dry run of test.sh: show how files would be renamed."""

import os
import re


def main():
    list_of_files = os.listdir()
    for file in list_of_files:
        if os.path.isfile(file):
            name_of_file = file
            match = re.match(r"^[0-9]+-(.+)$", name_of_file)
            if not match:
                continue
            print(name_of_file)
            print(match.group(1))
            # os.rename(name_of_file, match.group(1))

if __name__ == "__main__":
    main()
