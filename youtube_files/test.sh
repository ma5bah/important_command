#!/bin/bash
# Strip the "NN-" playlist index prefix that download_youtube.py adds (is_id_needed=1).
# Only touches names that start with digits + "-"; never overwrites an existing file.
for file in *; do
        if [[ -f $file && $file =~ ^[0-9]+-(.+)$ ]]; then
                mv -n -- "$file" "${BASH_REMATCH[1]}";
        fi
done
