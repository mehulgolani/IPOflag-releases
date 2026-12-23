#!/usr/bin/env python3
"""Starts a refresh every 30 minutes while IPO bidding matters and every 15 minutes at night, when
allotments come out, then books its own next run.

GitHub's own timer often starts late or not at all, so one run stays up and keeps the time.
If the environment "half-hour" has a 30-minute wait timer, GitHub holds each run instead
and nothing stays up in between: this script notices that and does one refresh per run."""
import os, subprocess, sys, time
from datetime import datetime, timedelta, timezone

IST = timezone(timedelta(hours=5, minutes=30))
LONGEST = 5 * 3600  # GitHub stops a job at 6 hours


def night(t):
    """7 pm to 2 am after a working day: registrars mostly publish allotments then"""
    return t.weekday() < 5 and t.hour >= 19 or 0 < t.weekday() < 6 and t.hour < 2


def busy(t):
    """Monday to Friday, from 8:45 am until the night is over"""
    return t.weekday() < 5 and (8, 45) <= (t.hour, t.minute) or night(t)


def early(t):
    """Up to 3 hours before the day starts: worth waiting for"""
    return t.weekday() < 5 and (5, 45) <= (t.hour, t.minute) < (8, 45)


def daily(t):
    """Morning and evening looks at GMP and new IPOs, every day"""
    return (t.hour, t.minute // 30) in ((7, 1), (21, 1))


def after(t):
    """Next :17 or :47, at night also :02 and :32"""
    t = t.replace(second=0, microsecond=0) + timedelta(minutes=1)
    while t.minute not in ((2, 17, 32, 47) if night(t) else (17, 47)):
        t += timedelta(minutes=1)
    return t


def run(now, sleep, refresh, book, booked=0):
    """now, sleep, refresh and book are passed in so a whole week can be tried in a moment"""
    start = now()
    held = booked and start.timestamp() - booked > 20 * 60
    if held or not booked:
        if busy(start) or daily(start):
            refresh()
        if held or busy(start) or early(start):
            book()
        return
    while busy(now()) or early(now()):
        if (now() - start).total_seconds() > LONGEST:
            return book()
        sleep((after(now()) - now()).total_seconds())
        if busy(now()):
            refresh()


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
        lambda: gh('clock.yml', '-f', f'booked={int(time.time())}'), int(os.environ.get('BOOKED') or 0))


if __name__ == '__main__':
    sys.exit(main())
