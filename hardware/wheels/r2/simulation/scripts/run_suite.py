"""Re-run the selected first-round circuits, then regenerate analysis and report."""
from pathlib import Path
import argparse
import subprocess
import sys

b = Path(__file__).resolve().parents[1]
cases = ['engine_rc_smoke', 'u1_3v3_resistive_startup', 'u1_3v3_fast_step',
         'u2_12v_full', 'u3_servo_full', 'u2_12v_low_input_full',
         'q1_reverse_polarity_sweep', 'd7_charge_headroom', 'd7_reverse_leakage', 'd7_reversed_pack']
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--case', action='append', choices=cases, help='Run only selected circuit(s). Default runs all.')
p.add_argument('--analyze-only', action='store_true', help='Analyze existing complete waveforms without rerunning.')
args = p.parse_args()
subprocess.run([sys.executable, str(b/'scripts/check_inputs.py')], check=True)
if not args.analyze_only:
    for case in args.case or cases:
        print('Running', case, flush=True)
        subprocess.run([sys.executable, str(b/'scripts/ngrun.py'), str(b/'circuits'/(case+'.cir')),
                        str(b/'results'/(case+'.npz'))], check=True)
subprocess.run([sys.executable, str(b/'scripts/analyze.py')], check=True)
subprocess.run([sys.executable, str(b/'scripts/report.py')], check=True)
