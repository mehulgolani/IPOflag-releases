#!/usr/bin/env python3
"""Starts a refresh every 15 minutes, day and night and on weekends, because allotments can come out at any time.

GitHub's own timer often starts late or not at all, so one run stays up for five hours, keeps the
time, and then starts the next run. If that chain ever breaks, the timer in clock.yml starts it again."""
import os, subprocess, sys, time
from datetime import datetime, timedelta, timezone

IST = timezone(timedelta(hours=5, minutes=30))
LONGEST = 5 * 3600  # GitHub stops a job at 6 hours


def after(t):
    """Next :02, :17, :32 or :47"""
    t = t.replace(second=0, microsecond=0) + timedelta(minutes=1)
    while t.minute % 15 != 2:
        t += timedelta(minutes=1)
    return t


def run(now, sleep, refresh, book, booked=False):
    """now, sleep, refresh and book are passed in so a whole week can be tried in a moment"""
    start = now()
    if not booked:
        refresh()  # nobody knows how long ago the last one was
    while (now() - start).total_seconds() < LONGEST:
        sleep((after(now()) - now()).total_seconds())
        refresh()
    book()


def gh(*args):
    for turn in range(5):
        if subprocess.run(['gh', 'workflow', 'run', *args, '--ref', 'main']).returncode == 0:
            print(datetime.now(IST).strftime('%d %b %H:%M'), 'started', *args, flush=True)
            return
        time.sleep(20 * (turn + 1))
    print('::warning::Could not start', *args, flush=True)


def main():
    if os.environ.get('TRIAL') == 'true':
        for turn in range(2):
            gh('update.yml')
            time.sleep(0 if turn else 120)
        return
    run(lambda: datetime.now(IST), time.sleep, lambda: gh('update.yml'),
        lambda: gh('clock.yml', '-f', f'booked={int(time.time())}'), bool(os.environ.get('BOOKED')))


if __name__ == '__main__':
    sys.exit(main())
