"""Run an explicit SPICE deck with KiCad's shared ngspice library.

Usage: python ngrun.py deck.cir output.npz
The deck must supply its own .tran or .dc command and .save vectors.
"""
from pathlib import Path
import argparse
import ctypes as C
import json
import os
import sys
import time
import numpy as np


class Vector(C.Structure):
    _fields_ = [('name', C.c_char_p), ('type', C.c_int), ('flags', C.c_short),
                ('real', C.POINTER(C.c_double)), ('complex', C.c_void_p), ('length', C.c_int)]


def run(deck, output, dll_path):
    deck, output = Path(deck).resolve(), Path(output).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    output.unlink(missing_ok=True)
    os.chdir(deck.parent)
    directory_handle = os.add_dll_directory(str(Path(dll_path).parent))
    dll = C.CDLL(str(dll_path))
    log = []
    last_log = [0.0]
    char_type = C.CFUNCTYPE(C.c_int, C.c_char_p, C.c_int, C.c_void_p)
    exit_type = C.CFUNCTYPE(C.c_int, C.c_int, C.c_bool, C.c_bool, C.c_int, C.c_void_p)
    @char_type
    def message(s, ident, userdata):
        log.append(s.decode('utf8', errors='replace'))
        if time.monotonic() - last_log[0] > 3:
            output.with_suffix('.log').write_text('\n'.join(log), encoding='utf8')
            last_log[0] = time.monotonic()
        return 0
    @exit_type
    def exiting(status, immediate, requested, ident, userdata):
        log.append('CONTROLLED_EXIT ' + str(status))
        return 0
    dll.ngSpice_Init.argtypes = [char_type, char_type, exit_type, C.c_void_p, C.c_void_p, C.c_void_p, C.c_void_p]
    dll.ngSpice_Init(message, message, exiting, None, None, None, None)
    dll.ngSpice_Command.argtypes = [C.c_char_p]
    dll.ngSpice_Circ.argtypes = [C.POINTER(C.c_char_p)]
    dll.ngGet_Vec_Info.argtypes = [C.c_char_p]
    dll.ngGet_Vec_Info.restype = C.POINTER(Vector)
    dll.ngSpice_AllVecs.argtypes = [C.c_char_p]
    dll.ngSpice_AllVecs.restype = C.POINTER(C.c_char_p)
    dll.ngSpice_CurPlot.restype = C.c_char_p
    dll.ngSpice_Command(b'set ngbehavior=ps')
    dll.ngSpice_Command(b'set num_threads=1')
    for cm in sorted((Path(dll_path).parent.parent / 'lib' / 'ngspice').glob('*.cm')):
        dll.ngSpice_Command(('codemodel ' + cm.as_posix()).encode())
    lines = [s.encode() for s in deck.read_text('utf-8-sig').splitlines()]
    data = (C.c_char_p * (len(lines) + 1))(*lines, None)
    rc = dll.ngSpice_Circ(data)
    if rc == 0:
        rc = dll.ngSpice_Command(b'run')
    vectors = {}
    output.with_suffix('.log').write_text('\n'.join(log), encoding='utf8')
    plot = dll.ngSpice_CurPlot()
    names = dll.ngSpice_AllVecs(plot) if plot else None
    if names:
        i = 0
        while names[i]:
            name = names[i].decode()
            info = dll.ngGet_Vec_Info(names[i])
            if info and info.contents.real and info.contents.length:
                vectors[name] = np.ctypeslib.as_array(info.contents.real, shape=(info.contents.length,)).copy()
            i += 1
    output.with_suffix('.log').write_text('\n'.join(log), encoding='utf8')
    failed = rc != 0 or not ('time' in vectors or 'v-sweep' in vectors) or any(
        'CONTROLLED_EXIT' in s or 'simulation(s) aborted' in s.lower()
        or 'circuit not parsed' in s.lower() or 'timestep too small' in s.lower() for s in log)
    failed = failed or any(not np.isfinite(v).all() for v in vectors.values())
    if not vectors or failed:
        print('\n'.join(log[-25:]))
        raise RuntimeError(f'ngspice failed rc={rc}, see {output.with_suffix(".log")}')
    temporary = output.with_name(output.stem + '.partial.npz')
    np.savez_compressed(temporary, **vectors)
    temporary.replace(output)
    print(json.dumps({'deck': deck.name, 'vectors': {n: len(v) for n, v in vectors.items()}}))


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('deck')
    p.add_argument('output')
    p.add_argument('--dll', default=os.environ.get('NGSPICE_DLL', 'D:/KiCad/bin/ngspice.dll'))
    args = p.parse_args()
    run(args.deck, args.output, args.dll)

