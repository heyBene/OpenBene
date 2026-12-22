"""Analyze saved ngspice waveforms; never infer a pass from solver exit alone."""
from pathlib import Path
import hashlib
import json
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

BASE = Path(__file__).resolve().parents[1]
RESULTS = BASE / 'results'
CASES = {
    'u1_3v3_resistive_startup': (3.29588, 8e-3, None, None),
    'u1_3v3_fast_step': (3.29588, 1.5e-3, 500e-6, 1e-3),
    'u2_12v_full': (11.9796, 8e-3, 6e-3, 7e-3),
    'u3_servo_full': (6.9732, 8e-3, 6e-3, 7e-3),
}


def time_average(t, y, a, b):
    mask = (t > a) & (t < b)
    tt = np.r_[a, t[mask], b]
    yy = np.interp(tt, t, y)
    return float(np.trapz(yy, tt) / (b-a))


def main():
    summary = {'hardware_tested': False, 'scope': 'subcircuit simulation only',
               'device_model_reference_V': .600, 'datasheet_typical_reference_V': .596,
               'screening_steady_band_percent': 5, 'cases': {}, 'protection': {}}
    missing = []
    for name, (target, stop, up, down) in CASES.items():
        file = RESULTS / (name + '.npz')
        if not file.exists():
            missing.append(name)
            continue
        d = np.load(file)
        t, v = d['time'], d['out']
        assert t[-1] >= stop * .999, f'incomplete run {name}'
        model_target = target * .600 / .596
        final = time_average(t, v, stop-250e-6, stop)
        steady = t > stop-250e-6
        row = {'stop_s': float(t[-1]), 'saved_points': len(t),
               'target_datasheet_V': target, 'target_model_V': model_target,
               'final_average_V': final, 'final_min_V': float(v[steady].min()),
               'final_max_V': float(v[steady].max()), 'startup_peak_V': float(v.max()),
               'inductor_peak_A': float(d['l1#branch'].max()),
               'inductor_min_A': float(d['l1#branch'].min()),
               'steady_mean_within_screening_band': abs(final/target-1) < .05}
        if name == 'u1_3v3_fast_step':
            row['initialization'] = 'STEADY_STATE=1 bypasses soft start; first 400 us excluded from physical startup assessment'
            row['inductor_peak_after_warmup_A'] = float(d['l1#branch'][t >= 400e-6].max())
        else:
            startup_window = t < (up if up else stop)
            row['normal_startup_peak_V'] = float(v[startup_window].max())
            row['startup_peak_within_screening_band'] = bool(v[startup_window].max() <= target * 1.05)
        if up:
            pulse = (t >= up) & (t < down)
            after = (t >= down) & (t < down+250e-6)
            row['load_interval_min_V'] = float(v[pulse].min())
            row['unload_250us_max_V'] = float(v[after].max())
            row['heavy_average_V'] = time_average(t, v, down-200e-6, down-10e-6)
            row['transient_within_screening_band'] = bool(v[pulse].min() >= .95*target and v[after].max() <= 1.05*target)
        summary['cases'][name] = row
        fig, ax = plt.subplots(2, 1, figsize=(10, 5.8), sharex=True)
        ax[0].plot(t*1000, v, lw=.7)
        ax[0].axhline(target, color='black', lw=.8, ls='--', label='datasheet typical target')
        ax[0].axhline(model_target, color='orange', lw=.8, ls=':', label='TI model target')
        ax[0].set_ylabel('Output (V)'); ax[0].legend(fontsize=8,loc='upper left')
        ax[1].plot(t*1000, d['l1#branch'], lw=.5, color='#b75e15')
        ax[1].set_ylabel('Inductor (A)'); ax[1].set_xlabel('Time (ms)')
        for a in ax:
            a.grid(alpha=.25)
            if name == 'u1_3v3_fast_step':
                a.axvspan(0, .4, color='grey', alpha=.15, label='initialization only')
            if up:
                a.axvline(up*1000, color='grey', ls=':'); a.axvline(down*1000, color='grey', ls=':')
        fig.suptitle(name + ' | simulation, 27 C | assumed loads and parasitics')
        fig.tight_layout(); fig.savefig(RESULTS/(name+'.png'), dpi=140); plt.close(fig)

    p = np.load(RESULTS/'q1_reverse_polarity_sweep.npz')
    summary['protection']['q1_generic'] = {'negative_16_8V_output_V': float(p['protected'][0]),
                                         'positive_16_8V_output_V': float(p['protected'][-1]),
                                         'positive_gate_source_V': float(p['gate'][-1]-p['protected'][-1]),
                                         'status': 'generic functional screening, not AO4407A validation'}
    p = np.load(RESULTS/'d7_charge_headroom.npz')
    table = {}
    for v in [12, 15, 16.2, 16.4, 16.6, 16.7, 16.8]:
        j = int(np.argmin(abs(p['battery']-v)))
        table[str(v)] = float(p['vbattery#branch'][j])
    summary['protection']['d7_charge_current_A_generic'] = table
    p2 = np.load(RESULTS/'d7_reverse_leakage.npz')
    summary['protection']['d7_generic_high_impedance_contact_V'] = float(p2['charge'][-1])
    summary['protection']['d7_generic_reverse_leakage_A'] = float(-p2['vbattery#branch'][-1])
    reversed_file = RESULTS/'d7_reversed_pack.npz'
    if reversed_file.exists():
        dr = np.load(reversed_file)
        summary['protection']['reversed_pack_charge_port'] = {
            'battery_V':float(dr['battery'][0]), 'charge_port_V':float(dr['charge'][0]),
            'passive_port_load_ohm':10, 'port_current_magnitude_A':abs(float(dr['charge'][0]))/10,
            'status':'design gap: charge branch bypasses Q1; hypothetical passive load only, no BMS/charger protection model'}
        fig,ax=plt.subplots(figsize=(9,4))
        ax.plot(dr['battery'],dr['charge']);ax.axhline(0,color='grey',lw=.8)
        ax.set(xlabel='Pack connection voltage (V)',ylabel='Charge contact voltage (V)',
            title='Charge branch polarity screening | generic D7 | 10 ohm passive port load')
        ax.grid(alpha=.25);fig.tight_layout();fig.savefig(RESULTS/'charge_port_polarity.png',dpi=140);plt.close(fig)
    fig, ax = plt.subplots(1, 2, figsize=(10, 4))
    ax[0].plot(p['battery'], p['vbattery#branch']); ax[0].set_xlabel('Battery voltage (V)')
    ax[0].set_ylabel('Charge current (A)'); ax[0].set_title('16.8 V / 1 A charger assumption')
    ax[1].plot(p2['v-sweep'], p2['charge']); ax[1].set_xlabel('Battery voltage (V)')
    ax[1].set_ylabel('Contact voltage into 1 Mohm (V)'); ax[1].set_title('Generic leakage assumption only')
    for a in ax: a.grid(alpha=.3)
    fig.suptitle('D7 generic model sensitivity | not a measured SS54 characteristic')
    fig.tight_layout(); fig.savefig(RESULTS/'charge_screening.png', dpi=140); plt.close(fig)
    low_file = RESULTS/'u2_12v_low_input.npz'
    if low_file.exists():
        d = np.load(low_file); t = d['time']
        assert t[-1] >= 3.5e-3 * .999
        values = []
        for a, z in [(1.2e-3,1.45e-3),(2.2e-3,2.45e-3),(3.2e-3,3.45e-3)]:
            values.append({'vin_average_V': time_average(t,d['vin'],a,z),
                           'vout_average_V': time_average(t,d['out'],a,z)})
        summary['cases']['u2_12v_low_input'] = {'window_averages_NOT_steady_state': values,
            'status': 'INCONCLUSIVE: initialization overshoot persists into input steps; rerun with normal soft start',
            'initialization': 'soft start bypassed; startup is not assessed'}
        fig, ax = plt.subplots(figsize=(10,4))
        ax.plot(t*1e3,d['vin'],lw=.8,label='Input'); ax.plot(t*1e3,d['out'],lw=.8,label='Output')
        ax.axvspan(0,1.2,color='grey',alpha=.12,label='warmup')
        ax.set(xlabel='Time (ms)',ylabel='Voltage (V)',title='INCONCLUSIVE | 12 V falling input | initialization interferes with test')
        ax.grid(alpha=.25);ax.legend(loc='upper right');fig.tight_layout();fig.savefig(RESULTS/'u2_12v_low_input.png',dpi=140);plt.close(fig)
    else:missing.append('u2_12v_low_input')
    low_full = RESULTS/'u2_12v_low_input_full.npz'
    if low_full.exists():
        d = np.load(low_full); t = d['time']; assert t[-1] >= 8.5e-3 * .999
        windows = []
        for a,z in [(6.6e-3,6.9e-3),(8.1e-3,8.4e-3)]:
            windows.append({'vin_average_V': time_average(t,d['vin'],a,z),
                'vout_average_V': time_average(t,d['out'],a,z),
                'window_change_V': float(np.interp(z,t,d['out'])-np.interp(a,t,d['out']))})
        summary['cases']['u2_12v_low_input_full'] = {'windows': windows,
            'status': 'initial 16.8 V phase is startup, excluded from steady averages; observe window change before calling the later windows steady'}
        fig,ax=plt.subplots(figsize=(10,4))
        ax.plot(t*1e3,d['vin'],lw=.8,label='Input');ax.plot(t*1e3,d['out'],lw=.8,label='Output')
        ax.axvspan(0,5.5,color='grey',alpha=.10,label='startup, excluded from steady averages')
        ax.set(xlabel='Time (ms)',ylabel='Voltage (V)',title='12 V falling input | normal soft start | approximate 0.3 A load')
        ax.grid(alpha=.25);ax.legend(loc='upper left');fig.tight_layout();fig.savefig(RESULTS/'u2_12v_low_input_full.png',dpi=140);plt.close(fig)
    else:missing.append('u2_12v_low_input_full')
    summary['pending_cases'] = missing
    (RESULTS/'summary.json').write_text(json.dumps(summary, indent=2), encoding='utf8')
    fingerprints = {}
    for root in [BASE/'circuits', BASE/'models']:
        for f in sorted(root.rglob('*')):
            if f.is_file():fingerprints[str(f.relative_to(BASE))] = hashlib.sha256(f.read_bytes()).hexdigest()
    for f in sorted((BASE.parent/'kicad').glob('*.kicad_*')):
        if f.suffix != '.kicad_prl':fingerprints['../kicad/'+f.name] = hashlib.sha256(f.read_bytes()).hexdigest()
    (RESULTS/'source_sha256.json').write_text(json.dumps(fingerprints, indent=2), encoding='utf8')
    print(json.dumps(summary, indent=2))


if __name__ == '__main__':main()
