# Genera plano_origins.png (python3 docs/origins/plano_origins.py)
import os, matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
R={"Ciudadela\ndel Origen":(0,0,100,"#4aa8ff","−30 a +95"),"Cumbres\nEternas":(-90,-290,100,"#bfe6ff","0 a +130"),
"Bosque\nAncestral":(-210,-90,90,"#4fc26b","−45 a +40"),"Islas\nCelestiales":(330,-190,120,"#a78bff","+60 a +150"),
"Ruinas\nOlvidadas":(-230,150,90,"#e0a458","−40 a +30"),"Laboratorio\nM.I.A.S.M.A.":(230,170,85,"#d43cff","−55 a +35"),
"Portal\nSupremo":(110,-180,55,"#ffd21f","+10 a +70")}
k=list(R); L=[(0,4,1),(0,2,1),(2,4,0),(2,1,0),(0,1,0),(1,3,0),(0,5,0),(0,6,0),(6,3,0)]
f,a=plt.subplots(figsize=(11,8.2)); f.patch.set_facecolor("#0b1430"); a.set_facecolor("#0b1430")
for i,j,o in L:
    p,q=R[k[i]],R[k[j]]; d=((p[0]-q[0])**2+(p[1]-q[1])**2)**.5
    u=((q[0]-p[0])/d,(q[1]-p[1])/d)
    a.plot([p[0]+u[0]*p[2],q[0]-u[0]*q[2]],[p[1]+u[1]*p[2],q[1]-u[1]*q[2]],color="#fff" if o else "#8fa3d0",lw=3,ls="-" if o else (0,(2,2)))
for n,(x,z,r,c,h) in R.items():
    if n.startswith("Islas"):
        a.add_patch(plt.Circle((x,z),r,fill=False,ec=c,ls=":",lw=1.5))
        for dx,dz,s in [(-85,20,20),(-70,-55,14),(-55,75,16),(0,-85,22),(65,-60,16),(88,15,18),(55,75,22),(0,92,13)]: a.add_patch(plt.Circle((x+dx,z+dz),s,color=c,alpha=.55))
    else: a.add_patch(plt.Circle((x,z),r,color=c,alpha=.38)); a.add_patch(plt.Circle((x,z),r,fill=False,ec=c,lw=2.5))
    a.text(x,z-4,n,color="w",ha="center",va="center",fontsize=12,weight="bold"); a.text(x,z+34,h+" m",color="#dfe8ff",ha="center",va="center",fontsize=10)
a.plot([-330,-230],[300,300],color="w",lw=4); a.text(-280,288,"100 m",color="w",ha="center",fontsize=11)
a.plot([-130,-90],[300,300],color="w",lw=3); a.text(-82,300,"abierta desde el inicio",color="w",va="center",fontsize=11)
a.plot([130,170],[300,300],color="#8fa3d0",lw=3,ls=(0,(2,2))); a.text(178,300,"se desbloquea",color="w",va="center",fontsize=11)
a.set_title("ORIGINS · plano a escala (alturas respecto a la Plaza)",color="w",fontsize=15,weight="bold")
a.set_xlim(-350,470); a.set_ylim(320,-410); a.set_aspect("equal"); a.axis("off")
f.savefig(os.path.join(os.path.dirname(os.path.abspath(__file__)),"plano_origins.png"),dpi=130,bbox_inches="tight",facecolor=f.get_facecolor())
