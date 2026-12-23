import re,glob,sys,os
# separa "if A: x; if B: y" seguido de else/elif, porque o else grudaria no if de dentro
fix='--fix' in sys.argv; tot=0
def primeiro(body):
    d=0;q=None
    for n,ch in enumerate(body):
        if q:
            if ch==q: q=None
            continue
        if ch in '"\'': q=ch; continue
        if ch in '([{': d+=1
        elif ch in ')]}': d-=1
        elif ch==':' and d==0 and body[n+1:n+2]!='=': return n
    return -1
def aninha(rest):
    d=0;q=None;ini=True;n=0
    while n<len(rest):
        ch=rest[n]
        if q:
            if ch==q: q=None
            n+=1; continue
        if ch in '"\'': q=ch; ini=False; n+=1; continue
        if ch in '([{': d+=1
        elif ch in ')]}': d-=1
        if d==0 and ch==';': ini=True; n+=1; continue
        if ini and ch==' ': n+=1; continue
        if ini and d==0:
            if re.match(r'(if|for|while)\b',rest[n:]): return True
            ini=False
        n+=1
    return False
for f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','scripts','*.gd'))):
    L=open(f).read().split('\n'); out=L[:]; off=0; mud=False
    for i,l in enumerate(L):
        b=l.strip(); k=primeiro(b) if re.match(r'(if|elif|else)\b',b) else -1; r=b[k+1:].strip() if k>=0 else ''
        if re.match(r'if\b',r):
            k2=primeiro(r)
            if k2>=0 and ';' in re.sub(r'"[^"]*"','',r[k2+1:]): tot+=1; print(f.split('/')[-1],i+1,'depois do ; fica preso no se de dentro:',b[:110])
    for i in range(1,len(L)):
        m=re.match(r'^(\t*)(elif|else)\b',L[i])
        if not m: continue
        j=i-1
        while j>=0 and not L[j].strip(): j-=1
        a=L[j]; ia=len(a)-len(a.lstrip('\t'))
        if ia!=len(m.group(1)): continue
        body=a.strip()
        if not re.match(r'(if|elif|for|while)\b',body): continue
        k=primeiro(body)
        if k<0 or not body[k+1:].strip() or not aninha(body[k+1:]): continue
        tot+=1; print(f.split('/')[-1],j+1,body[:110])
        if fix: out[j+off:j+off+1]=['\t'*ia+body[:k+1],'\t'*(ia+1)+body[k+1:].strip()]; off+=1; mud=True
    if mud: open(f,'w').write('\n'.join(out))
print('total',tot)
