import cv2,numpy as np,sys
D=sys.argv[1]; O=sys.argv[2]
mk=cv2.imread('mascara_uv.png',0).astype(np.float32)/255
def suave(img,mk,sig,keep,amt):
    R=img.shape[0]; m=cv2.resize(mk,(R,R),interpolation=cv2.INTER_AREA)
    w=(cv2.dilate((m>0).astype(np.float32),np.ones((5,5)))); m=cv2.GaussianBlur(m,(0,0),R/4096*10)
    f=img.astype(np.float32); s=sig*R/4096
    def nb(x,sg): return cv2.GaussianBlur(x*w[...,None],(0,0),sg)/np.maximum(cv2.GaussianBlur(w,(0,0),sg),1e-4)[...,None]
    big=nb(f,s); out=big
    if keep>0: out=big+(f-nb(f,6*R/4096))*keep
    a=(m*amt)[...,None]*(w[...,None]>0)
    return f*(1-a)+out*a
a=cv2.imread(D+'/piel_antes.jpg'); r=suave(a,mk,44,0.6,0.85); cv2.imwrite(O+'/piel.jpg',np.clip(r,0,255).astype(np.uint8),[cv2.IMWRITE_JPEG_QUALITY,95])
n=cv2.imread(D+'/piel_n_antes.jpg'); r=suave(n,mk,40,0.0,0.9)
v=r/127.5-1; v/=np.maximum(np.linalg.norm(v,axis=2,keepdims=True),1e-6); cv2.imwrite(O+'/piel_n.jpg',np.clip((v+1)*127.5,0,255).astype(np.uint8),[cv2.IMWRITE_JPEG_QUALITY,95])
m_=cv2.imread(D+'/piel_m_antes.png'); r=suave(m_,mk,44,0.0,0.85); cv2.imwrite(O+'/piel_m.png',np.clip(r,0,255).astype(np.uint8))
ys,xs=np.where(mk>0.3); x0,x1,y0,y1=xs.min(),xs.max(),ys.min(),ys.max(); print('zona',x0,x1,y0,y1)
b=cv2.imread(O+'/piel.jpg'); cv2.imwrite('z_tex.jpg',np.hstack([cv2.resize(a[y0:y1,x0:x1],None,fx=0.5,fy=0.5),cv2.resize(b[y0:y1,x0:x1],None,fx=0.5,fy=0.5),cv2.resize((mk[y0:y1,x0:x1,None]*255).repeat(3,2).astype(np.uint8),None,fx=0.5,fy=0.5)]))
