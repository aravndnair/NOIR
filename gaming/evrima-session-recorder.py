#!/usr/bin/python3
"""Temporary passive Evrima recorder. Waits for AppID 376210 and exits."""
import datetime as dt
import json
import os
from pathlib import Path
import re
import subprocess
import time

APPID = "376210"
HOME = Path.home()
LOG = HOME / ".steam/root/steamapps/compatdata/376210/pfx/drive_c/users/steamuser/AppData/Local/TheIsle/Saved/Logs/TheIsle.log"
OUT = HOME / ".local/state/evrima-profile/sessions"
TIMEOUT = 3600
POLL = 1
PAT = re.compile(r"TheIsleClient|steam_app_376210|\b376210\b", re.I)
EVENTS = re.compile(r"LogLoad: LoadMap:|Very long time between ticks|LogExit:|Engine exit requested|Creating +NGX DLSS Feature|Destroying NGX DLSS Feature|EOS|LogNet:.*(connect|Connected|Join|Welcome)", re.I)
ERRORS = re.compile(r"NVRM:|NV_ERR_NO_MEMORY|NV_ERR_INSERT_DUPLICATE_NAME|NVKMS|Xid \(PCI:|GSP.*(fail|error)|alloc.*fail", re.I)

def call(args):
    try:
        return subprocess.run(args, text=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""

def game_pids():
    result = set()
    for d in Path('/proc').iterdir():
        if not d.name.isdigit():
            continue
        try:
            cmd = (d / 'cmdline').read_bytes().replace(b'\0', b' ').decode(errors='ignore')
            if PAT.search(cmd) and not any(x in cmd.lower() for x in ('recorder.py', 'rg ', 'grep ')):
                result.add(int(d.name))
        except (OSError, ProcessLookupError):
            pass
    return result

def main():
    OUT.mkdir(parents=True, exist_ok=True, mode=0o700)
    os.chmod(OUT, 0o700)
    deadline = time.monotonic() + TIMEOUT
    print(f"Waiting up to one hour for Evrima AppID {APPID}", flush=True)
    while time.monotonic() < deadline:
        pids = game_pids()
        if pids:
            break
        time.sleep(POLL)
    else:
        print("Expired without game launch", flush=True)
        return
    stamp = dt.datetime.now().strftime('%Y%m%d-%H%M%S')
    dest = OUT / f"{stamp}-proton-11.0-3"
    dest.mkdir(mode=0o700)
    start_wall = time.time()
    start_iso = dt.datetime.now().astimezone().isoformat()
    (dest/'session.txt').write_text(f"start={start_iso}\ninitial_pids={sorted(pids)}\n")
    print(f"Recording {dest}", flush=True)
    # Snapshot existing kernel journal position, then continuously retain only
    # relevant new NVIDIA records with journalctl's finite follow process.
    j = subprocess.Popen(['journalctl','-k','-f','-n','0','-o','short-iso-precise'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    def kernel_reader():
        with (dest/'nvidia-kernel.log').open('a') as f:
            for line in j.stdout:
                if ERRORS.search(line):
                    f.write(line); f.flush()
    import threading
    th=threading.Thread(target=kernel_reader,daemon=True); th.start()
    initial_size = LOG.stat().st_size if LOG.exists() else 0
    with (dest/'gpu.csv').open('w') as f:
        f.write('timestamp,util_gpu,util_mem,power_w,temp_c,sm_clock_mhz,mem_clock_mhz,fb_used_mib,pcie_rx_mb_s,pcie_tx_mb_s,process_pids\n'); f.flush()
        quiet=0; last_size=initial_size
        while True:
            now=dt.datetime.now().astimezone().isoformat()
            pids=game_pids()
            if pids: quiet=0
            else: quiet+=1
            raw=call(['nvidia-smi','--query-gpu=utilization.gpu,utilization.memory,power.draw,temperature.gpu,clocks.sm,clocks.mem,memory.used,pcie_rx_throughput,pcie_tx_throughput','--format=csv,noheader,nounits']).strip()
            vals=[x.strip() for x in raw.split(',')]
            if len(vals)==9:
                f.write(now+','+','.join(vals)+',"'+ ' '.join(map(str,sorted(pids)))+'"\n'); f.flush()
            if LOG.exists():
                size=LOG.stat().st_size
                if size<last_size: last_size=0
                if size>last_size:
                    with LOG.open('rb') as lf:
                        lf.seek(last_size); chunk=lf.read()
                    last_size=size
                    with (dest/'game-events.log').open('a') as ev:
                        for line in chunk.decode(errors='replace').splitlines():
                            if EVENTS.search(line): ev.write(line+'\n')
            # Require 15 seconds with no AppID/game process after it has launched.
            if quiet>=15:
                break
            time.sleep(POLL)
    j.terminate()
    end=dt.datetime.now().astimezone().isoformat()
    with (dest/'session.txt').open('a') as f: f.write(f"end={end}\nduration_s={time.time()-start_wall:.1f}\nexit_confirmed_after_15s_without_game_process=true\n")
    print(f"Finished {dest}",flush=True)

if __name__=='__main__': main()
