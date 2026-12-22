"""Build the signature textiles in rest-space metres. Run only to reauthor the pack."""
from pathlib import Path
import json
import numpy as np
from PIL import Image
out = Path(__file__).resolve().parents[1]/'mod'/'fabric'
out.mkdir(exist_ok=True)
N=512
y,x=np.mgrid[0:N,0:N]/N*1.8
y=1.8-y
x=x-.9
a=abs(x)
swatches={}
def rgb(s): return np.array(list(bytes.fromhex(s)))
def tile(name,colors,*layers):
    palette=[rgb(c) for c in colors.split()]
    tex=np.full((N,N,3),palette[0],dtype=np.uint8)
    for i,mask in enumerate(layers): tex[mask]=palette[1+i]
    Image.fromarray(tex).save(out/(name+'.png'), optimize=True)
    swatches[name]=colors.split()[0]
def band(z,center,width): return abs(z-center)<width/2
def pulse(z,period,width): return z%period<width
def check(name,cols,scale):
    A=pulse(x,scale,scale*.5)
    B=pulse(y,scale,scale*.5)
    tile(name,cols,A^B,A&B,pulse(x+.02,scale,.005)|pulse(y+.02,scale,.005))
def herring(name,cols):
    t=np.where((x%.052)<.026,y+x,y-x)
    tile(name,cols,pulse(t,.013,.005),pulse(x,.052,.004))
def jazz(name,cols,t,cy):
    tile(name,cols,band(t,cy,.13),band(t,cy+.038,.036),band(t,cy-.095,.012))
def safety(name,cols):
    line=band(y,1.4,.085)|band(y,1.17,.055)|band(y,.34,.085)|band(y,.45,.035)
    tile(name,cols,(y<1.14)&(y>.50),line,band(y,1.4,.032)|band(y,.34,.026))
jazz('relay','237e78 f2c251 cb5b35 f3e2bd',y-.56*a,np.where(y>1.06,1.35,.34))
tile('varsity','872f39 322639 f2dfb6',y<1.16,band(y,1.13,.01)|band(a,.54,.02))
jazz('turbo','c8392a e7cc83 eeede3 254e6e',y+x*.45,np.where(y>1.06,1.45,.45))
check('lumber','b4332c 722626 28232c c98462',.125)
tile('lanes','733750 edca93 e79d4e',band(a,.122,.065),band(a,.17,.009))
safety('freight','cd8829 484540 dadabb ab7725')
tile('pit','325776 213749 b45132',y<.33,band(y,1.26,.022))
safety('signal','da5629 903523 f5d99c 9b4720')
tile('racer','2a2426 c94836 dfbb8e',band(x,-.134,.096)|band(a,.52,.05),band(x,-.134,.023)|band(a,.52,.012))
q,r=np.floor(x/.017),np.floor(y/.017)
tile('hound','d6c4a6 4b403e', ((q%4<2)&(r%4<2))|(((q%4<2)^(r%4<2))&((q+r)%4<2)))
tile('ledger','302f3b a39f97',pulse(x,.034,.0036))
check('briar','635244 554438 453731 bf9361',.135)
tile('office','b3c9d5 63809b 323542',pulse(x,.026,.006),y<1.16)
tile('claret','922635 791933 481727',pulse(x,.039,.005),y<.68)
tile('ivory','e9d8b6 c9b592 382e32',pulse(x,.036,.004),y<.68)
zig=abs(x%0.115-.0575)
tile('alpine','2d5462 992e33 f5e0b6',band(y,1.465,.171),band(y,1.46,.14)&(band(zig+abs(y-1.46),.048,.020)|band(zig,.008,.01))|band(abs(y-1.46),.071,.008))
tile('patch','375475 597c93 2d405c 9c7662',((x>.04)^(y>1.37))^(y<.67),band(x,-.126,.12)&(band(y,.61,.19)|band(y,1.45,.14)),pulse(y,.135,.004)&band(a,.169,.064))
tile('ink','222329 373844',pulse(x,.056,.004))
tile('chequer','27262c d6d1bd b53028',((np.floor(y/.028)+np.floor(x/.028))%2==0)&(band(a,.197,.065)|band(a,.45,.075)|((y<1.12)&band(a,.265,.085))),band(a,.151,.012)|band(y,1.5,.024)|((y<1.12)&band(a,.32,.012)))
jazz('sunset','562e2d de8440 b6402c f3b556',y,1.41)
tile('cherry','731930 b73c4a 4a1a2a',band(a,.152,.01)|band(y,1.48,.009),a>.35)
tile('glass','578096 96b1bc 3b5b6e',pulse(x+y,.046,.008),pulse(x-y,.046,.006))
check('check','724842 5c3432 4a2829 edc78e',.17)
tile('cigar','cc995f 7d5338 f0cc95',pulse(x,.07,.014),pulse(x+.011,.07,.004))
tile('horizon','263147 347988 e0763c',y<1.4,band(y,1.4,.023))
tile('acid','5980a1 95b5c6 c2cec2',np.sin(27*x+np.cos(y*42))+np.cos(41*y+np.sin(x*23))>.21,pulse(x*3+y+np.sin(x*40)*.04,.39,.012))
tile('rail','48627b b0c2be',pulse(x,.026,.006))
jazz('speed','293f72 d63839 ecd7ae d63539',y-x*.72,np.where(y>1.06,1.39,.5))
tile('arcade','412969 19908a e45589 f0b849',np.sin(28*x+12*y)>0,pulse(x+y,.31,.041),pulse(x-y*.23,.18,.01))
herring('detective','ad885f 95714d bb9764')
tile('velvet','522954 774671 86507d',pulse(x+y,.099,.007),pulse(x-y,.099,.007))
check('pool','254f41 203737 121f27 dcb45b',.108)
tile('cards','802d32 e2bb85',abs(x%.069-.0345)+abs(y%.069-.0345)<.018)
tile('sail','e8dcbe 223752',pulse(y,.083,.034))
jazz('keeper','bdc642 2e3725 dc952d 253a2e',y+.6*a,1.53)
tile('garage','324554 a33329 e5c08e',y>1.47,band(y,1.47,.017)|band(y,.44,.022))
tile('ash','777979 696c71 494953',pulse(x+y,.012,.006),band(a,.219,.035))
tile('harbor','283c5d d4d3bc',pulse(y,.053,.014))
tile('coast','296679 dfb450',band(a,.44,.05)|band(y,1.48,.015))
tile('traffic','404850 bbc44c e9e7d6',band(a,.455,.104),band(a,.455,.035))
safety('rescue','30475b 26333a e7dabb d8682e')
tile('port','dee1d8 396683',pulse(y,.055,.023))
tile('sentry','262f48 dcdcd1 c5483a',band(a,.404,.075),band(a,.404,.023))
camos={
'birch':'4c5335 6f783d bcc08a 373c25','reeds':'565b35 98935a 71663c 32382b',
'snow':'d3d4ce b0bebc 808e96 59616a','dune':'c3a26c e0c89d 987047 724c37',
'forest':'445434 667043 493828 1e2923','granite':'545960 737a82 96968a 343837',
'delta':'314949 455d5b 778579 20282c','ochre':'9c733c c19457 78562b 493d2d',
'pine':'334739 687448 909059 282821','ridge':'726959 9b9277 484736 32342d',
'slate':'273448 314058 505865 1c232a','ice':'465f7f 829eab b7c6cb 273746',
'city':'525159 98958c 6f7269 242631','quarry':'805536 a17756 c9b487 524339',
'night':'242c3c 374251 424655 1c1e26','ember':'713232 9a4e39 483536 302a2a',
'whiteout':'d4d8d8 b3bcc0 818d9b 434657','spruce':'273729 394f30 767748 191f19'}
# Broad contrast outseams keep the pattern clear over the leg folds.
tile('road','29272c e4d7b8 b92b2b 3b393d',((np.floor(y/.036)+np.floor(x/.036))%2==0)&band(a,.169,.072),band(a,.121,.010)|band(a,.217,.010),a>.228)
tile('sidetrack','344e66 b5c5c4 2d384c bd8253',pulse(x,.029,.005)&(a<.165),a>.164,band(a,.171,.006))
tile('bank','2f303c 9a9d9e 222332 727780',pulse(x,.037,.004)&(a<.17),a>.17,band(a,.172,.005))
for idx,(name,cols) in enumerate(camos.items()):
    rng=np.random.default_rng(idx+43)
    kind=idx%4
    def field(i):
        side=[32,21,28,15][kind]*(1+i)
        h=side*(3 if kind==1 else 1)
        p=rng.random((h,side),dtype=np.float32)
        def up(data):return np.asarray(Image.fromarray(data).resize((N,N),[0,3,2,3][kind]))
        return up(p)*.7+up(rng.random((2*h,side*2),dtype=np.float32))*.3
    tile(name,cols, field(0)>.47, field(1)>.579, field(2)>.69)
# Oversize emblems and small, legible repeats for the Silly page.
def oval(cx,cy,rx,ry):
    return ((x-cx)/rx)**2+((y-cy)/ry)**2<1
def bubbles(dx,dy,sz):
    u=(x+np.floor(y/dy)*.077)%dx-dx/2
    v=y%dy-dy/2
    r=np.hypot(u,v)
    return (band(r,sz,.008), band(r,sz-.012,.008)&(v>.006)&(u<.001),np.hypot(u-.043,v+.052)<.011)
stars=(abs((x+.046*np.floor(y/.117))%.095-.0475)+abs(y%.117-.0585))<.009
tile('orbs','233945 72c18e caf47b 57afab e4e7b3',*bubbles(.18,.17,.043),stars)
tile('suds','32668b 71bcd0 dff3df fcbe4b 96d9eb',*bubbles(.157,.131,.039),pulse(y+.02*np.sin(x*25),.25,.006))
tile('alien','183643 9de0ab 32716b 92cb54 c7ee7c 172837 0d1c24 f1e8cc',
     stars,band(y,1.424,.291)&band(abs(x)+abs(y-1.423),.198,.01),
     oval(0,1.434,.119,.12)&(a<(y-1.27)*.786),
     oval(0,1.45,.106,.101)&(a<(y-1.29)*.81),
     ((a-.052)/.038)**2+((y-1.42-(a-.05)*.68)/.032)**2<1,
     oval(0,1.372,.024,.009),oval(.041,1.433,.007,.007)|oval(-.061,1.443,.007,.007))
grid=pulse(y,.082,.006)|pulse(x,.082,.006)
pipes=(band(a,.122,.037)&(y<1.47))|(band(y,1.45,.037)&(a<.134))
tile('pipes','4c98a8 246f88 9fd7d2 305560 d08440 efb076 a03f2c f4dba9',
     y<1.18,grid,pipes,
     (band(a,.122,.027)&(y<1.47))|(band(y,1.45,.027)&(a<.134)),band(a,.122,.05)&(band(y,1.35,.018)|band(y,1.22,.018)),
     band(np.hypot(x,y-1.45),.056,.012)|(band(y,1.45,.01)&(a<.05))|oval(0,1.45,.015,.015),oval(0,1.45,.009,.009))
tile('tiles','28516c 46748b e0a853 853d29',grid,band(a,.176,.043),band(a,.176,.008))
u=(x+.081*np.floor(y/.114))%.19-.095
v=(y-.01)%.114-.057
fish=((u/.049)**2+(v/.033)**2<1)|((u>.031)&(u<.068)&(abs(v)<(u-.025)*.68))
tile('koi','174359 307285 f79054 f2d9a1 172a39',pulse(y+.006*np.sin(65*x),.056,.007),fish,fish&((v<-.017)|band(u,.005,.014)),np.hypot(u+.024,v-.005)<.007)
tile('waves','16375b 2b7693 9ed5cf ef8a3c',pulse(y+.025*np.sin(x*34),.135,.043),pulse(y+.025*np.sin(x*34),.135,.01),band(y,.29,.031))
tile('duck','257492 60bfd2 ebbb39 ffdb46 ff8c21 d2932a 182937 fff7d4',
    pulse(y+.012*np.sin(54*x),.065,.012),
    oval(.019,1.315,.128,.086)|oval(-.054,1.415,.073,.071),
    oval(.016,1.326,.114,.067)|oval(-.054,1.425,.064,.064),
    oval(-.125,1.405,.046,.021),oval(.049,1.319,.061,.033),oval(-.078,1.44,.010,.011),oval(-.081,1.445,.004,.004))
chess=(np.floor(x/.044)+np.floor(y/.044))%2==0
tile('motor','23354a e0e3d6 1e2430 e6423c 3588d1 e6ae4c fff4b8 9dabb5',
     band(y,1.363,.188)|(chess&band(y,1.171,.08)),
     band(y,1.333,.068)&(a<.219),
     (x<0)&band(y,1.482,.042)&(a<.132),
     (x>0)&band(y,1.482,.042)&(a<.132),
     oval(.137,1.333,.041,.041)|oval(-.137,1.333,.041,.041),
     oval(.137,1.333,.028,.028)|oval(-.137,1.333,.028,.028),
     (a<.076)&band(y,1.333,.056)&pulse(y,.017,.006))
tile('trafficjam','232c3b d8dbd4 3879b8 c0383d',chess&band(y,.475,.168),band(y,.31,.044),band(y,.649,.044))
nebula=np.sin(17*y+x*21)+np.sin(23*x-y*8)>.8
tile('space','28233f 4b3661 eadaba d17d69',nebula,stars,band(y,.382,.023))
disk=oval(0,1.388,.108,.108)
ring=band(np.sqrt((x/.177)**2+((y-1.388-.416*x)/.041)**2),1.0,.25)
tile('planet','33274f 52346a f0e4ad 82d4c1 5468be 6e9adc f29856 f2cc84',nebula,stars,disk,
     disk&(y<1.414+.4*x),disk&pulse(y-.4*x,.052,.014),
     ring&((~disk)|(y<1.388+.41*x)),oval(.121,1.539,.024,.024))

(out/'colors.json').write_text(json.dumps(swatches,indent=2)+'\n')
print('Textiles',len(swatches))

