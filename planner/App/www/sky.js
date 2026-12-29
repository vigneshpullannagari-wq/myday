// Photo scenery with live weather. The 4K photo is a normal image, so it stays sharp;
// a WebGL layer on top draws rain on the glass, falling rain, snow, mist, twinkling lights and lightning.
const SCENES = {
  rain: { n: 'Rainy city', by: 'Linda Xu', sky: 'night', wx: 'rain', e: .16, ox: .5, fog: 1 },
  dusk: { n: 'Dusk skyline', by: 'Marcelo Cidrack', sky: 'sunset', wx: 'rain', e: .30, ox: .5, fog: .5 },
  bridge: { n: 'Bridge at sunset', by: 'Matteo Catanese', sky: 'sunset', wx: 'rain', e: .12, ox: .5, fog: .4 },
  storm: { n: 'Storm skyline', by: 'Juliana Malta', sky: 'night', wx: 'rain', e: .66, ox: .6, fog: .8 },
  stars: { n: 'Mountain and stars', by: 'Arto Marttinen', sky: 'mountain', wx: 'snow', e: .66, ox: .5, fog: .35 },
  glow: { n: 'Lit peak', by: 'Patrick Hendry', sky: 'mountain', wx: 'snow', e: .30, ox: .62, fog: .3 }
};
const Scene = (() => {
  const box = document.getElementById('photo'), cv = document.getElementById('sky'), root = document.documentElement;
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  const S = { key: '', cur: null, amt: 1, rain: 0, snow: 0, flash: 0, lit: .4, l: .4, tx: 0, ty: 0, px: 0, py: 0, pg: 0, page: 0, W: 0, H: 0, k: 1, iw: 3, ih: 2, on: null };
  const g = cv.getContext('webgl2', { alpha: true, premultipliedAlpha: true, antialias: false, powerPreference: 'high-performance' });
  const VS = '#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0.,1.);}';
  const FS = `#version 300 es
precision highp float;uniform sampler2D X;uniform vec2 R,I,M;uniform vec4 C;uniform float T,W,N,F,L,G,Z;out vec4 o;
float h1(float p){p=fract(p*.1031);p*=p+33.33;p*=p+p;return fract(p);}
float h2(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
vec2 h22(vec2 p){vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.xx+q.yz)*q.zy);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*vn(p);p=p*2.03+17.;a*=.5;}return s;}
// screen pixel to photo coordinate, matching the page's own crop, zoom and drift
vec2 ph(vec2 p){vec2 c=M*.5;p=(p-C.xy-c)/C.z+c;float eH=C.w*M.y,H=M.y+eH;vec2 u=vec2(p.x/M.x,(p.y+eH)/H);float ra=M.x/H,ia=I.x/I.y;if(ra>ia)u.y=.5+(u.y-.5)*ia/ra;else u.x=Z+(u.x-Z)*ra/ia;return u;}
// drops that sit on the glass and slowly dry
vec3 still(vec2 p,float s,float dens){vec2 id=floor(p/s);vec2 q=h22(id);float k=h2(id+9.7);if(k>dens)return vec3(0.);float life=fract(T*.035*(1.+q.x)+k*7.);float sz=s*(.10+.20*q.y*q.y)*smoothstep(0.,.04,life)*(1.-smoothstep(.75,1.,life));vec2 d=p-(id+.28+.44*q)*s;d.y*=.86;d.x+=sin(d.y/s*9.+q.x*20.)*s*.018;float m=smoothstep(1.,.84,length(d)/max(sz,.01));return vec3(d/max(sz,.01)*m,m);}
// drops that gather, then run down leaving a wet track with beads
vec3 run(vec2 p,float w,float seed,out float tr){float c=floor(p.x/w);float a=h1(c+seed),b=h1(c*1.7+seed+4.),per=5.+9.*b;float t=T/per+a*9.;float cyc=floor(t),f=fract(t);float on=step(h1(c*3.1+cyc*7.7+seed),.62);
float y=f+.055*sin(f*21.+a*40.)+.02*sin(f*53.);y=(y*1.36-.18)*M.y;float r=w*(.13+.09*b);float wob=sin(p.y*.017+a*30.)*.22+sin(p.y*.041+b*20.)*.09;float x=(c+.5+wob*.8)*w;vec2 d=vec2(p.x-x,p.y-y);
vec2 e=d/vec2(r,r*(d.y<0.?1.75:1.05));float m=smoothstep(1.,.80,length(e))*on;float up=y-p.y;float tw=r*.58*(1.-smoothstep(0.,M.y*.42,up)*.55);tr=smoothstep(tw,tw*.55,abs(d.x))*smoothstep(0.,r*2.,up)*(1.-smoothstep(M.y*.10,M.y*.44,up))*on;
float by=floor(p.y/(r*2.7));vec2 bd=vec2(d.x+(h1(by+a*99.)-.5)*r*.7,p.y-(by+.5)*r*2.7);float br=r*(.20+.24*h1(by*3.3+a));float bm=smoothstep(1.,.7,length(bd)/br)*tr*step(.35,h1(by*1.9+b*50.));return bm>m?vec3(bd/br*bm,bm):vec3(e*m,m);}
float streak(vec2 p,float w,float sp,float len,float s){p.x+=p.y*.085;float c=floor(p.x/w),r=h1(c+s);float y=p.y/len-T*sp*(.8+.5*r)+r*31.;float k=h2(vec2(c,floor(y))+s);float f=fract(y);return step(.55,k)*smoothstep(.0,.55,f)*smoothstep(1.,.86,f)*smoothstep(.5,.12,abs(fract(p.x/w)-.5));}
void main(){vec2 p=vec2(gl_FragCoord.x,R.y-gl_FragCoord.y)/R*M;vec2 u=ph(p);vec3 add=vec3(0.),col=vec3(0.);float al=0.;
vec3 pic=textureLod(X,u,0.).rgb;float lum=max(pic.r,max(pic.g,pic.b));vec3 av=textureLod(X,u,4.5).rgb;float pt=smoothstep(.10,.42,lum-max(av.r,max(av.g,av.b)));float fl=vn(vec2(u*I/9.)+vec2(0.,T*.9))*.6+.4*vn(vec2(u*I/5.)-T*1.7);add+=pic*pt*smoothstep(.35,.75,fl)*(.30+.65*L);
float fg=fb(vec2(p.x/M.y*2.1-T*.022,p.y/M.y*2.8+T*.006));vec3 hz=textureLod(X,vec2(u.x,.52),7.).rgb;float fa=G*smoothstep(.40,.85,fg)*.26*smoothstep(-.1,.45,p.y/M.y);col=mix(col,hz*1.35,fa);al=fa;
add+=F*vec3(.62,.72,1.)*(.30+.45*fb(p/M.y*3.+T*.1))*smoothstep(1.05,.0,p.y/M.y);
if(W>.01){float st=streak(p,3.2,3.4,230.,1.)*.10+streak(p*1.35+40.,3.4,2.7,170.,7.)*.075+streak(p*1.9+90.,3.1,2.2,120.,13.)*.05;add+=st*W*(vec3(.50,.56,.66)+hz*.9)*(1.+F*3.);
float t1,t2,t3;vec3 a=still(p,46.,.30*W);vec3 a2=still(p+11.,27.,.20*W),a3=still(p+5.,84.,.26*W);vec3 b=run(p,84.,1.,t1),c=run(p+vec2(31.,0.),58.,8.,t2),d=run(p+vec2(12.,0.),132.,21.,t3);float q=min(W,1.);b*=q;c*=q;d*=q;
vec3 n=a;if(a2.z>n.z)n=a2;if(a3.z>n.z)n=a3;if(b.z>n.z)n=b;if(c.z>n.z)n=c;if(d.z>n.z)n=d;float m=clamp(n.z,0.,1.);float tr=clamp(max(t1,max(t2,t3)),0.,1.)*q;
vec3 wet=textureLod(X,ph(p+vec2(sin(p.y*.09)*5.,0.)),3.).rgb*1.18;col=mix(col,wet,tr*.34*(1.-al));al=max(al,tr*.34);
vec3 rf=textureLod(X,ph(p-n.xy*M.y*.115),1.6).rgb;float ed=clamp(dot(n.xy,n.xy),0.,1.);rf=rf*(1.22-.55*ed*smoothstep(-.6,.8,-n.y))+vec3(.75,.83,.95)*pow(max(0.,1.-length(n.xy-vec2(-.36,-.46))*2.7),2.)*.62+vec3(.16,.19,.25)*smoothstep(.45,1.,ed)*max(0.,n.y);
col=mix(col,rf,m*.94);al=mix(al,1.,m*.94);add*=1.-m*.8;}
if(N>.01){float sn=0.;for(int i=0;i<5;i++){float fi=float(i),s=34.+fi*26.;vec2 q=p+vec2(sin(T*.35+p.y*.006+fi)*26.+T*(9.+fi*4.),-T*(26.+fi*17.));vec2 id=floor(q/s);vec2 r=h22(id+fi*31.);float d=length(q-(id+.2+.6*r)*s);sn+=smoothstep(1.1+fi*.62,.0,d)*step(.60,h2(id+fi*5.))*(.34+.13*fi);}add+=sn*N*vec3(.86,.90,1.)*.75;}
o=vec4(col*al+add,al);}`;
  let U = null;
  if (g) {
    const sh = (t, s) => { const x = g.createShader(t); g.shaderSource(x, s); g.compileShader(x); if (!g.getShaderParameter(x, g.COMPILE_STATUS)) console.warn(g.getShaderInfoLog(x)); return x; };
    const prog = g.createProgram(); g.attachShader(prog, sh(g.VERTEX_SHADER, VS)); g.attachShader(prog, sh(g.FRAGMENT_SHADER, FS)); g.bindAttribLocation(prog, 0, 'a'); g.linkProgram(prog); g.useProgram(prog);
    U = {}; for (const k of ['X', 'R', 'I', 'M', 'C', 'T', 'W', 'N', 'F', 'L', 'G', 'Z']) U[k] = g.getUniformLocation(prog, k);
    g.bindBuffer(g.ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), g.STATIC_DRAW); g.enableVertexAttribArray(0); g.vertexAttribPointer(0, 2, g.FLOAT, false, 0, 0);
    g.bindTexture(g.TEXTURE_2D, g.createTexture()); g.texImage2D(g.TEXTURE_2D, 0, g.RGBA, 1, 1, 0, g.RGBA, g.UNSIGNED_BYTE, new Uint8Array([10, 12, 18, 255]));
    cv.addEventListener('webglcontextlost', () => cv.remove());
  }
  const load = src => new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = no; i.src = src; });
  const show = async k => {
    S.key = k; const sc = SCENES[k]; S.cur = sc; root.dataset.sky = sc.sky;
    try {
      const hd = await load(`photos/${k}-hd.jpg`); if (S.key !== k) return;
      if (g) { g.texImage2D(g.TEXTURE_2D, 0, g.RGBA, g.RGBA, g.UNSIGNED_BYTE, hd); g.generateMipmap(g.TEXTURE_2D); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.LINEAR_MIPMAP_LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_S, g.MIRRORED_REPEAT); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_T, g.MIRRORED_REPEAT); }
      S.iw = hd.naturalWidth; S.ih = hd.naturalHeight; hd.alt = ''; hd.style.cssText = `top:${-sc.e * 100}%;height:${100 + sc.e * 100}%;object-position:${sc.ox * 100}% 50%`; const old = S.on; S.on = hd; box.append(hd); requestAnimationFrame(() => requestAnimationFrame(() => hd.classList.add('on'))); setTimeout(() => old && old.remove(), 1600);
      if (Math.max(innerWidth * devicePixelRatio, innerHeight * devicePixelRatio * 1.2) > 1700) { const hi = await load(`photos/${k}-4k.jpg`); try { await hi.decode(); } catch { } if (S.key === k) hd.src = hi.src; }
    } catch { }
  };
  const size = () => { S.W = innerWidth; S.H = innerHeight; const d = Math.min(devicePixelRatio || 1, 1.5), w = Math.min(S.W * d, 2200) * S.k; cv.width = Math.round(w); cv.height = Math.round(w * S.H / S.W); };
  let last = 0, slow = 0, t0 = performance.now(), next = 16 + Math.random() * 20;
  const draw = now => {
    requestAnimationFrame(draw); if (document.hidden || now - last < 30) return; const dt = now - last; last = now; const still = calm.matches, T = still ? 40 : (now - t0) / 1000 + 40;
    if (dt > 60 && dt < 400) { if (++slow > 40 && S.k > .55) { S.k *= .8; slow = 0; size(); } } else slow = Math.max(0, slow - 1);
    const e = still ? 1 : .05; S.px += (S.tx - S.px) * e; S.py += (S.ty - S.py) * e; S.pg += (S.page - S.pg) * e; S.l += (S.lit - S.l) * .03;
    const wr = S.cur?.wx === 'rain' ? S.amt : 0, ws = S.cur?.wx === 'snow' ? S.amt : 0; S.rain += (wr - S.rain) * .03; S.snow += (ws - S.snow) * .03;
    if (!still && S.cur?.wx === 'rain' && S.amt > .9 && !S.off && T - 40 > next) { next = T - 40 + 22 + Math.random() * 34; bolt(); }
    const z = 1.06 + (still ? 0 : .022 * Math.sin(T * .045)), x = S.px * -13 + (S.pg - 3.5) * -7, y = S.py * -8; box.style.transform = `translate3d(${x}px,${y}px,0) scale(${z})`;
    if (!g || !U || !S.on) return; g.viewport(0, 0, cv.width, cv.height); g.uniform2f(U.R, cv.width, cv.height); g.uniform2f(U.I, S.iw, S.ih); g.uniform2f(U.M, S.W, S.H); g.uniform4f(U.C, x, y, z, S.cur.e); g.uniform1f(U.T, T); g.uniform1f(U.W, S.rain); g.uniform1f(U.N, S.snow); g.uniform1f(U.F, S.flash); g.uniform1f(U.L, S.l); g.uniform1f(U.G, S.cur.fog); g.uniform1f(U.Z, S.cur.ox); g.drawArrays(g.TRIANGLES, 0, 3);
  };
  const bolt = () => { for (const [t, v] of [[0, 1], [70, .15], [130, .8], [210, .35], [330, .12], [520, 0]]) setTimeout(() => S.flash = v, t); window.Sound?.thunder(900 + Math.random() * 1800); };
  addEventListener('pointermove', e => { if (e.pointerType === 'mouse' && !calm.matches) { S.tx = e.clientX / S.W * 2 - 1; S.ty = e.clientY / S.H * 2 - 1; } }, { passive: true });
  addEventListener('resize', size); size(); requestAnimationFrame(draw);
  const auto = h => h >= 5.5 && h < 8 ? 'bridge' : h >= 8 && h < 16.75 ? 'storm' : h >= 16.75 && h < 19.5 ? 'dusk' : 'rain';
  return {
    set(theme, amt) { const d = new Date(), k = SCENES[theme] ? theme : theme === 'mountain' ? 'stars' : auto(d.getHours() + d.getMinutes() / 60); S.amt = amt ?? 1; if (k !== S.key) show(k); return k; },
    lit(v) { S.lit = v; }, dark(v) { S.off = v; box.parentElement.classList.toggle('off', v); }, page(i) { S.page = i; }, zero() { S.l = 0; }, bolt, state: S
  };
})();
