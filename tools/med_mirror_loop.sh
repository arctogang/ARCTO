#!/bin/sh
# Ждёт, пока Wayback снова пустит, и докачивает статьи (1 поток, ~10 запросов в минуту).
cd "$(dirname "$0")"
while :; do
  until curl -s -o /dev/null -m 20 http://web.archive.org/; do sleep 120; done
  python3 med_mirror.py 1 >> med_mirror.log 2>&1
  tail -1 med_mirror.log | grep -q "^done" && ! tail -1 med_mirror.log | grep -q "'fail'" && break
  sleep 300
done
