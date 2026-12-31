grep -vE "^ +[0-9]* \||^ *\||^$" /w/logs/apps.txt | cut -c1-900 | head -120; echo ======; tail -40 /w/logs/apps.txt | cut -c1-700
