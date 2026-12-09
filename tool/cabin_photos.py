"""Cut the cockpit and seat pictures out of the owner's reference photos."""
import glob,sys,numpy as np,cv2,os
from PIL import Image
U='/sessions/eloquent-inspiring-keller6ea2a2/mnt/uploads/';O='/sessions/eloquent-inspiring-keller6ea2a2/mnt/outputs/'
os.makedirs('out',exist_ok=True)
A=lambda f: np.array(Image.open(glob.glob(U+f+'*')[0]).convert('RGB'))
def poly(shape,ps,s=2):
    m=np.zeros((shape[0]*s,shape[1]*s),'uint8')
    for p in ps: cv2.fillPoly(m,[np.int32(np.array(p)*s)],255)
    return cv2.resize(m,(shape[1],shape[0]),interpolation=cv2.INTER_AREA).astype('f4')/255
def smooth(p,n=8):
    p=np.array(p,float);N=len(p);o=[]
    for i in range(N):
        a,b,c,d=p[i-1],p[i],p[(i+1)%N],p[(i+2)%N]
        for t in np.arange(n)/n: o.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    return np.array(o)
def save(n,rgb,a,q=88):
    Image.fromarray(np.dstack([rgb,(np.clip(a,0,1)*255).round().astype('uint8')]),'RGBA').save(f'out/{n}.webp',quality=q,method=6,alpha_quality=95)
def white(a): return np.full(a.shape+(3,),255,'uint8')
# ---------------- cockpit
im=A('9d36');im=cv2.resize(im,None,fx=2,fy=2,interpolation=cv2.INTER_LANCZOS4);im[1680:3320]=np.fromfile('/tmp/npm/c_x2.rgb','u1').reshape(1640,2432,3)
P=lambda l:[(x/1.3*2,(y/1.3+640)*2) for x,y in l]
junk=poly(im.shape,[P([(660,562),(686,562),(686,614),(660,614)]),P([(1350,870),(1430,870),(1440,960),(1380,985),(1330,960)]),P([(672,536),(700,536),(700,556),(672,556)])])
im=cv2.inpaint(im,(junk>.1).astype('uint8')*255,9,cv2.INPAINT_TELEA)
out=poly(im.shape,[P([(165,273),(225,340),(315,426),(345,432),(420,424),(520,428),(690,430),(900,428),(1100,438),(1290,428),(1325,424),(1400,340),(1455,273),(1455,200),(165,200)]),P([(-5,240),(20,262),(70,300),(120,380),(160,452),(172,500),(160,514),(-5,548)]),P([(1590,290),(1540,330),(1490,400),(1455,470),(1458,500),(1590,545)])])
y0,y1=1700,3300
wheel=poly(im.shape,[P([(250,700),(240,600),(260,520),(300,465),(350,432),(430,420),(510,432),(570,475),(605,540),(618,610),(600,690)])])
out=np.maximum(out-wheel,0);out=cv2.GaussianBlur(out,(0,0),2)
scr=poly(im.shape,[P([(708,521),(944,521),(944,610),(708,610)]),P([(974,521),(1214,521),(1214,612),(974,612)]),P([(410,490),(520,486),(580,490),(634,492),(634,570),(600,560),(575,515),(540,478)])]);scr=cv2.GaussianBlur(scr,(0,0),2)
c=im.astype('f4')/255;c=c**2.2
lum=c@np.array([.2126,.7152,.0722],'f4')
H,W=im.shape[:2];yy,xx=np.mgrid[0:H,0:W].astype('f4')
# dusk: light falls off from the dashboard
fall=np.exp(-(((xx-W/2)/(W*.52))**2)**1.2)*np.clip(1.15-((yy-2160)/1240).clip(0)**1.3,.18,1.15)
night=c*(.34*fall)[...,None]*np.array([.93,.97,1.06],'f4')
night=night*(1-scr[...,None])+c*np.array([.5,.58,.72],'f4')*scr[...,None]
film=lambda x:np.clip((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0,1)
g=(film(night*1.25)**(1/2.2)*255).astype('uint8')
g=cv2.addWeighted(g,1.35,cv2.GaussianBlur(g,(0,0),1.8),-.35,0)
al=1-out;al=al*np.clip((yy-y0)/180,0,1);al=al*np.clip(np.minimum(xx,W-xx)/220,0,1)**.8;al=al*np.clip((y1-yy)/380,0,1)
save('cockpit',g[y0:y1],al[y0:y1],90)
day=im;day=cv2.addWeighted(day,1.25,cv2.GaussianBlur(day,(0,0),1.8),-.25,4)
save('cockpit_day',day[y0:y1],al[y0:y1],90)
core=np.zeros((H,W),'f4')
def stroke(l,w,v=1.): 
    m=np.zeros((H,W),'f4');cv2.polylines(m,[np.int32(np.array(P(l))*16)],False,float(v),int(w),cv2.LINE_AA,4);np.maximum(core,m,out=core)
stroke([(662,621),(1000,622),(1388,620)],4);stroke([(226,650),(246,651)],4);stroke([(612,632),(660,634)],4)
stroke([(966,700),(1120,704),(1300,700),(1396,688)],4,.8);stroke([(604,700),(690,712)],4,.8)
stroke([(0,604),(90,580),(180,556),(236,536)],4);stroke([(1582,604),(1490,580),(1420,556),(1376,520)],4)
stroke([(0,742),(60,712),(150,672)],4,.8);stroke([(1582,728),(1520,695),(1450,650)],4,.8)
stroke([(711,694),(707,800),(704,908)],4,.9);stroke([(914,694),(916,800),(917,908)],4,.9)
m8=cv2.GaussianBlur
hal=m8(core,(0,0),10)*3.2+m8(core,(0,0),36)*5.5+m8(core,(0,0),110)*9
foot=np.exp(-(((xx-860)/240)**2+((yy-2470)/120)**2))+np.exp(-(((xx-1700)/280)**2+((yy-2450)/110)**2))
tex=np.clip(.22+1.1*np.sqrt(lum),0,1)
L=np.clip(m8(core,(0,0),2.0)*1.3+hal*.46*tex+foot*.30,0,.96)*(1-out)
L=np.maximum(L-wheel*.75*(1-tex*.6),0) if False else L
L*=np.clip((y1-yy)/380,0,1)*np.clip(np.minimum(xx,W-xx)/220,0,1)**.8
Lh=cv2.resize(L[y0:y1],(1216,800),interpolation=cv2.INTER_AREA);save('cockpit_light',white(Lh),Lh,82)
# ---------------- seats
s=cv2.resize(np.fromfile('/tmp/npm/s_x4.rgb','u1').reshape(2560,1424,3),(1068,1920),interpolation=cv2.INTER_AREA);Q=lambda l:[((x/1.7+190-250)*3,(y/1.7+760-775)*3) for x,y in l]
head=[(337,158),(340,125),(350,98),(372,76),(405,63),(455,58),(500,59),(532,66),(553,86),(567,115),(575,150),(573,180),(563,213),(550,231),(520,241),(470,247),(412,245),(372,237),(353,215),(341,187)]
back=[(283,400),(285,350),(297,312),(320,291),(350,285),(374,289),(396,301),(425,306),(545,306),(566,294),(590,284),(620,289),(645,305),(657,330),(661,380),(659,425),(650,452),(662,475),(666,560),(664,660),(662,708),(640,748),(612,788),(580,793),(340,792),(295,772),(272,752),(252,726),(243,690),(242,620),(250,545),(266,482),(284,448)]
cush=[(330,801),(270,806),(215,829),(168,870),(141,902),(133,940),(135,980),(148,1018),(186,1047),(240,1063),(330,1073),(430,1074),(520,1063),(588,1038),(612,1000),(643,920),(653,872),(650,835),(632,815),(560,797),(440,796)]
a=poly(s.shape,[Q(smooth(head)),Q(smooth(back)),Q(smooth(cush))])
post=poly(s.shape,[Q([(419,246),(428,246),(439,306),(430,306)]),Q([(528,244),(537,244),(539,306),(529,306)])])
gap=poly(s.shape,[Q([(270,750),(340,790),(600,790),(650,735),(656,800),(640,820),(560,800),(330,804),(262,815)])])*(1-a)
c=s.astype('f4');c=c*(1-gap[...,None])+np.array([16,16,18])*gap[...,None]
a=np.maximum(np.maximum(a,post),gap)
x0,x1,yy0,yy1=15,1050,15,1905;K=1
def up(z,i=cv2.INTER_CUBIC): return cv2.resize(z[yy0:yy1,x0:x1],None,fx=K,fy=K,interpolation=i)
cu=up(c.clip(0,255).astype('uint8'));cu=cv2.addWeighted(cu,1.55,cv2.GaussianBlur(cu,(0,0),2.4),-.55,0)
au=cv2.GaussianBlur(up(a),(0,0),1.1);au=cv2.erode(au,np.ones((7,7)));au=cv2.GaussianBlur(au,(0,0),1.2);au=np.clip((au-.2)/.7,0,1)
f=(cu.astype('f4')/255)**2.2;h,w=au.shape;Y,X=np.mgrid[0:h,0:w].astype('f4')
key=np.clip(1.05-.55*((X-w*.55)/(w*.62))**2,.25,1)*np.clip(1.08-.5*np.maximum((Y-h*.55)/h,0)*2,.4,1.1)
f=f*key[...,None]*.24
f=(film(f*1.15)**(1/2.2)*255).astype('uint8')
dist=cv2.distanceTransform((au>.5).astype('uint8'),cv2.DIST_L2,5);edge=np.exp(-dist/40)
f=(f*(1-.38*edge[...,None])).astype('uint8')
save('seat',f,au,90)
fd=(cu.astype('f4')/255)**2.2*key[...,None]*.95;fd=(film(fd)**(1/2.2)*255);fd=(fd*(1-.16*edge[...,None])).clip(0,255).astype('uint8');save('seat_day',fd,au,90)
gl=poly(s.shape,[Q(smooth([(352,778),(346,700),(348,580),(352,490),(372,452),(400,440),(550,440),(580,460),(600,520),(612,600),(606,700),(584,742),(578,780),(470,786)])),Q(smooth([(350,810),(440,806),(556,806),(576,826),(570,920),(548,978),(505,1000),(430,1006),(260,1006),(192,998),(172,982),(190,942),(236,906)]))])
gu=cv2.GaussianBlur(up(gl),(0,0),40);lu=cv2.cvtColor(cu,cv2.COLOR_RGB2GRAY).astype('f4');loc=lu-cv2.GaussianBlur(lu,(0,0),40)
t=np.clip(.55+loc/46,.12,1);G=np.maximum(gu*(.30+.58*t),cv2.GaussianBlur(gu,(0,0),50)*.5*au)
G=G*np.clip(au*1.2,0,1);G=cv2.resize(G,(690,1260),interpolation=cv2.INTER_AREA);save('seat_glow',white(G),G,82)
# preview
def ov(n,bg,size):
    b=np.array(Image.open(f'out/{n}.webp').resize(size,Image.LANCZOS)).astype('f4');a=b[...,3:]/255;return b[...,:3]*a+np.array(bg)*(1-a)
p=np.hstack([ov('cockpit',(14,15,19),(1000,658)),ov('cockpit_day',(245,246,248),(1000,658))]);q=np.hstack([ov('seat',(14,15,19),(480,876)),ov('seat_day',(245,246,248),(480,876))]);q=np.hstack([q,np.full((876,2000-960,3),128)])
Image.fromarray(np.vstack([p,q]).astype('uint8')).save(O+'p1.png');print({f:os.path.getsize('out/'+f)//1024 for f in os.listdir('out') if f.endswith('webp')})
