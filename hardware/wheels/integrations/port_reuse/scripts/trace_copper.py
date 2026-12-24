"""Inspect this EasyEDA Gerber export. Geometric evidence, not a PCB netlist.

Supports the observed positive/clear C/R apertures and linear regions only.
Rejects arcs, macros and unrecognized plotting commands to avoid silent guesses.
Coordinates are millimetres, from the original Gerber origin, top view.
"""
from pathlib import Path
import csv
import json
import re
import math
from shapely.geometry import Point, LineString, Polygon, box, GeometryCollection
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parents[1] / 'evidence'
OUT.mkdir(parents=True, exist_ok=True)


def gerber(path):
    text = path.read_text()
    assert '%FSLAX36Y36*%' in text and '%MOIN*%' in text
    assert not re.search(r'G0[23]\*|%AM|%SR|%IPNEG', text)
    apertures = {}
    batches = []
    pending = []
    dark = True
    region = False
    rings = []
    ring = []
    flashes = []
    x = y = 0.0
    aperture = None
    def flush():
        if pending:
            batches.append((dark, unary_union(pending)))
            pending.clear()
    for command in text.split('*'):
        c = command.replace('%', '').strip()
        if not c or c.startswith(('G04', 'FSL', 'MOIN')) or c in ['G01', 'G75', 'M02']:
            continue
        m = re.fullmatch(r'ADD(\d+)([CR]),([\d.]+)(?:X([\d.]+))?', c)
        if m:
            apertures[int(m[1])] = (m[2], float(m[3])*25.4, float(m[4] or m[3])*25.4)
            continue
        if c in ['LPD', 'LPC']:
            flush()
            dark = c == 'LPD'
            continue
        if c == 'G36':
            region = True
            rings = []
            ring = []
            continue
        if c == 'G37':
            if ring:
                rings.append(ring)
            shape = GeometryCollection()
            for r in rings:
                if len(r) >= 3:
                    shape = shape.symmetric_difference(Polygon(r).buffer(0))
            pending.append(shape)
            region = False
            continue
        m = re.fullmatch(r'D(\d+)', c)
        if m:
            aperture = apertures[int(m[1])]
            continue
        m = re.fullmatch(r'(?:X(-?\d+))?(?:Y(-?\d+))?D0([123])', c)
        if not m:
            raise ValueError((path.name, c[:80]))
        nx = float(m[1])*25.4e-6 if m[1] else x
        ny = float(m[2])*25.4e-6 if m[2] else y
        d = int(m[3])
        if region:
            if d == 2 and ring:
                rings.append(ring)
                ring = []
            ring.append((nx, ny))
        elif d == 3:
            kind, w, h = aperture
            shape = Point(nx, ny).buffer(w/2, resolution=24) if kind == 'C' else box(nx-w/2, ny-h/2, nx+w/2, ny+h/2)
            pending.append(shape)
            flashes.append({'x': nx, 'y': ny, 'aperture': aperture, 'dark': dark})
        elif d == 1:
            kind, w, h = aperture
            if kind == 'C':
                shape = LineString([(x, y), (nx, ny)]).buffer(w/2, resolution=16)
            else:
                shape = unary_union([box(x-w/2,y-h/2,x+w/2,y+h/2), box(nx-w/2,ny-h/2,nx+w/2,ny+h/2)]).convex_hull
            pending.append(shape)
        x, y = nx, ny
    flush()
    copper = GeometryCollection()
    for dark, shapes in batches:
        copper = copper.union(shapes) if dark else copper.difference(shapes)
    return copper, flashes


def drill(path):
    text = path.read_text()
    assert 'INCH,LZ' in text and ';FILE_FORMAT=2:4' in text
    return [(int(x)*.00254, int(y)*.00254) for x,y in re.findall(r'^X(-?\d+)Y(-?\d+)$',text,re.M)]


class Copper:
    def __init__(self, directory, names):
        self.layers = []
        self.flashes = []
        self.parent = []
        self.polygons = []
        for name in names:
            shape, flashes = gerber(directory/name)
            polygons = list(shape.geoms) if hasattr(shape,'geoms') else [shape]
            polygons = [p for p in polygons if p.area > 1e-8]
            ids = []
            for polygon in polygons:
                i = len(self.polygons)
                ids.append(i)
                self.polygons.append(polygon)
                self.parent.append(i)
            self.layers.append(ids)
            self.flashes.append(flashes)
        self.holes = drill(directory/'Drill_PTH_Through.DRL')
        for x,y in self.holes:
            ids = self.at(x,y)
            for i in ids[1:]:
                self.parent[self.find(i)] = self.find(ids[0])

    def find(self, i):
        while self.parent[i] != i:
            self.parent[i] = self.parent[self.parent[i]]
            i = self.parent[i]
        return i

    def at(self,x,y,layer=None):
        p = Point(x,y)
        ids = range(len(self.polygons)) if layer is None else self.layers[layer]
        return [i for i in ids if self.polygons[i].distance(p) < .002]

    def net(self,x,y,layer=None):
        return sorted({self.find(i) for i in self.at(x,y,layer)})


def placements(path):
    return {r['Designator']: r for r in csv.DictReader(path.open(encoding='utf-8-sig'), delimiter='\t')}


def coord(row, key):
    return float(row[key].replace('mil',''))*.0254


def component_pads(copper, row, radius=3):
    x,y=coord(row,'Mid X'),coord(row,'Mid Y')
    found=[]
    for pad in copper.flashes[0]:
        px,py=pad['x'],pad['y']
        if pad['dark'] and math.hypot(px-x,py-y)<radius:
            found.append({'x_mm':round(px,5),'y_mm':round(py,5),'net':copper.net(px,py,0),'aperture':pad['aperture']})
    return found


def connector(copper,row,n):
    x,y=coord(row,'Pad X'),coord(row,'Pad Y')
    dx=(coord(row,'Mid X')-x)*2/(n-1)
    dy=(coord(row,'Mid Y')-y)*2/(n-1)
    # Pin-1 coordinates are from the original official placement file.
    return [{'pin':i+1,'x_mm':round(x+dx*i,5),'y_mm':round(y+dy*i,5),'net':copper.net(x+dx*i,y+dy*i,0)} for i in range(n)]


def main():
    for name, directory, place, layers, conns in [
        ('front',ROOT/'openbot_front_sensor/CH340G/gerber',ROOT/'openbot_front_sensor/CH340G/PickAndPlace_SensorBoardFront_CH340G_V1_UTF8.tsv',
         ['Gerber_TopLayer.GTL','Gerber_BottomLayer.GBL'],{'CN1':3,'CN2':3,'CN3':3,'CN4':10}),
        ('base',ROOT/'openbot_baseboard_v1c/gerber',ROOT/'openbot_baseboard_v1c/reference/PickAndPlace_BaseBoard_ESP32_V1C_UTF8.tsv',
         ['Gerber_TopLayer.GTL','Gerber_BottomLayer.GBL','Gerber_InnerLayer1.G1','Gerber_InnerLayer2.G2'],{'CN1':6,'CN2':6,'CN3':6,'CN4':6,'CN5':10,'CN6':2,'CN7':2,'CN8':6,'CN9':3,'CN10':3,'CN12':2,'CN13':2})]:
        c=Copper(directory,layers)
        rows=placements(place)
        results={'caution':'Geometrically reconstructed net groups; confirm against hardware. Net IDs are local to this board only. Connector numbering inferred from official placement pin-1 and pitch.',
                 'layer_count':len(layers),'copper_islands':len(c.polygons),'plated_holes':len(c.holes),'net_groups':len({c.find(i) for i in range(len(c.polygons))}),
                 'connectors':{ref:connector(c,rows[ref],n) for ref,n in conns.items()},
                 'component_pads':{ref:component_pads(c,row,14 if ref=='U2' and name=='base' else 3.2) for ref,row in rows.items() if ref.startswith(('R','C','Q','U'))},
                 'passive_endpoints':{ref:[{'pin':i+1,'x_mm':round(x,5),'y_mm':round(y,5),'net':c.net(x,y,0)} for i,(x,y) in enumerate([(coord(row,'Pad X'),coord(row,'Pad Y')),(2*coord(row,'Mid X')-coord(row,'Pad X'),2*coord(row,'Mid Y')-coord(row,'Pad Y'))])] for ref,row in rows.items() if re.fullmatch(r'[RC]\d+',ref)},
                 'placement_pin1':{ref:{'x_mm':coord(row,'Pad X'),'y_mm':coord(row,'Pad Y'),'net':c.net(coord(row,'Pad X'),coord(row,'Pad Y'),0)} for ref,row in rows.items()}}
        (OUT/f'{name}_original_connectivity.json').write_text(json.dumps(results,indent=2),encoding='utf-8')
        print(name,json.dumps({k:results[k] for k in ['layer_count','copper_islands','plated_holes','net_groups','connectors']},indent=2),flush=True)


if __name__=='__main__':
    main()
