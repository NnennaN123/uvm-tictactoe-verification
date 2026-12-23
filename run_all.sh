#!/bin/bash
# Runs every test. A test passes only if it reports 0 UVM errors, 0 fatals,
# and at least one scoreboard check.
fail=0
for t in ttt_directed_test ttt_random_test ttt_all_test; do
  out=$(TOP=ttt_top ./sim.sh "$t" 2>&1 | tr -d '\r')
  errs=$(echo "$out" | grep -E "UVM_ERROR :" | head -1 | awk '{print $NF}')
  fats=$(echo "$out" | grep -E "UVM_FATAL :" | head -1 | awk '{print $NF}')
  chk=$(echo "$out" | grep -oE "[0-9]+ checks" | head -1 | awk '{print $1}')
  if [ "$errs" = "0" ] && [ "$fats" = "0" ] && [ -n "$chk" ] && [ "$chk" -gt 0 ]; then
    echo "PASS  $t  ($chk checks)"
  else
    echo "FAIL  $t  (errors=${errs:-none} fatals=${fats:-none} checks=${chk:-none})"
    fail=1
  fi
done
exit $fail