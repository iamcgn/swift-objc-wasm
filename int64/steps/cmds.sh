grep -E "^ *#[0-9]+ " /w/logs/nw-ninja.txt | sed 's/0x[0-9a-f]* //; s#(/w/src[^)]*)##' | cut -c1-260 | head -60
