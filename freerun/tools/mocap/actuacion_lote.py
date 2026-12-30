#!/usr/bin/env python3
"""Lote de ACTUACIÓN: tomas del CMU (mocap.cs.cmu.edu) -> assets/mocap/cuerpo/act/*.json a 30 cuadros/s.
Cada entrada: nombre, toma, primer y último fotograma (0 = hasta el final). Uso: actuacion_lote.py carpeta [nombres]
(la carpeta lleva fuentes/npz con las tomas pasadas por leefbx.py; deja los clips en carpeta/act/out)."""
import json, os, sys, subprocess, numpy as np
from concurrent.futures import ThreadPoolExecutor
import pathlib; R=str(pathlib.Path(__file__).resolve().parents[2]); S=sys.argv[1]      # carpeta de trabajo: fuentes/npz (de leefbx.py), act/rec, act/out, act/log
ESCALA = 0.012113      # metros del atleta por unidad de la captura (su cadera en pie / la de la toma)
L = """habla_escucha 18_08 30 300|habla_explica 19_08 30 300|discute_a 18_10 30 300|discute_b 19_10 30 300|habla_andando_a 18_09 3 0|habla_andando_b 19_09 3 0
escucha_reproche 22_21 3 0|golpea_y_senala 23_21 3 0|saluda 141_16 3 0|encoge_hombros 141_21 3 0|espera 141_20 3 0|reverencia 111_02 3 0|choca_mano 141_22 3 0
rie 13_14 30 240|bosteza 111_32 3 0|senala_y_avisa 13_27 30 300|da_la_mano 141_23 3 0|mano_anda_a 18_01 3 0|mano_anda_b 19_01 3 0|consolado 22_04 3 0|consuela 23_04 3 0
levanta_a_otro 22_01 3 0|lo_levantan 23_01 3 0|tropieza_con_otro 22_12 3 0|recibe_tropiezo 23_12 3 0|protege 22_10 3 0|protegido 23_10 3 0
miedo 142_16 840 1170|alegria 142_08 30 300|tristeza 142_15 30 330|sorpresa 120_15 150 330|anda_miedo 105_32 60 300|anda_cauto 105_18 60 330|anda_triste 105_13 60 300
agacha 139_09 30 200|pasa_agachado 134_01 3 0|arranca_agacha_para 131_05 60 315|tropieza_andando 104_13 3 0|tropezon 105_59 3 0|bloquea_izq 144_07 30 240|bloquea_der 144_26 30 240
recoge 111_17 3 0|recoge_caja 115_01 3 0|anda_recoge 143_10 3 0|sigilo 139_29 60 330|alcanza 15_06 30 270|anda_carga 111_36 30 360
levanta_suelo 139_16 3 0|levanta_bocabajo 140_01 3 0|levanta_bocarriba 140_08 3 0|tumba_levanta 113_08 3 0|sienta_taburete 13_01 30 300|sienta_silla 113_15 3 0
boxeo 14_01 60 360|puno_patada 113_13 30 336"""
J=[x.split() for l in L.split('\n') for x in l.split('|')]
if len(sys.argv)>2: J=[j for j in J if j[0] in sys.argv[2:]]
def uno(j):
    n,t,a,b=j; a=int(a); b=int(b)
    F=len(np.load(f'{S}/fuentes/npz/{t}.npz',allow_pickle=True)['M'])
    if b==0: b=F-2
    b=min(b,F-2)
    json.dump({"tramos":[{"toma":t,"de":a,"a":b}],"fuente":f"CMU mocap {t}, mocap.cs.cmu.edu"},open(f'{S}/act/rec/{n}.json','w'))
    r=subprocess.run([sys.executable,'-I',f'{R}/tools/mocap/cuerpo_entero.py',f'{S}/fuentes/npz',f'{S}/act/rec/{n}.json',f'{S}/act/out/{n}.json'],capture_output=True,text=True)
    open(f'{S}/act/log/{n}.txt','w').write(r.stdout+r.stderr)
    if r.returncode: return n+' FALLA '+r.stderr[-200:]
    d=json.load(open(f'{S}/act/out/{n}.json'))
    for k in ("q","pelvis","palma","camino","dedos"):
        if k in d: d[k]=d[k][::2]
    z=np.load(f'{S}/fuentes/npz/{t}.npz',allow_pickle=True); ns=[str(x) for x in z['n']]; P=z['M'][:,:,:3,3]      # sitio e izquierda del actor al empezar, en la sala de captura (para colocar al otro en las tomas de dos)
    l=P[a,ns.index('lThigh')]-P[a,ns.index('rThigh')]; l=l[:2]/np.linalg.norm(l[:2]); h=P[a,ns.index('hip')][:2]*ESCALA
    d["ini"]=[round(float(h[0]),4),round(float(h[1]),4),round(float(l[0]),4),round(float(l[1]),4)]
    d["fps"]=30; json.dump(d,open(f'{S}/act/out/{n}.json','w'),separators=(',',':'))
    return "%s %.1fs %dKB"%(n,(len(d['q'])-1)/30,os.path.getsize(f'{S}/act/out/{n}.json')//1024)
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(uno,J): print(r,flush=True)
print("FIN_LOTE")
