#!/usr/bin/env bash
# Resume from the last reconciled phase. A second run keeps Green in service.
source scripts/context.sh
phase=$(cat .state/phase 2>/dev/null || echo initial)
if [[ $phase == green && -f .state/completed ]]; then
  rune verify
  exit 0
fi
case "$phase" in
  initial)
    rune image-v1
    rune sync blue
    ;&
  blue)
    rune measure
    rune kuma blue
    rune kuma capture-blue
    rune image-v2
    rune sync prepare
    ;&
  prepare)
    rune measure
    rune sync canary
    ;&
  canary)
    rune measure
    # Let the five-second Keyword probe observe at least one full 3:1 cycle.
    sleep 25
    rune sync green
    ;&
  green)
    rune measure
    rune kuma green
    rune kuma capture-green
    rune report
    touch .state/completed
    ;;
  *) echo "Unknown phase $phase" >&2; exit 2 ;;
esac
