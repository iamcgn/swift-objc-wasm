for f in types-ninja pre-ninja; do echo "=== $f"; grep -nE -B14 -A14 "signal 6" /w/logs/$f.txt | cut -c1-500 | head -90; done
