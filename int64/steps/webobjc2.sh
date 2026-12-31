WEB="easycrypto counterobjc32"; for b in /w/web/easycrypto/.build/wasm-*; do [ ! -e "$b" ] || { mkdir -p /w/old; mv "$b" "/w/old/$(date +%s%N)"; }; done; source "$HERE/steps/web.sh"
