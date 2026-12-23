# tests_parallel.py [game folder] [parts]: the whole test suite in n parts at once, each with its own save folder
import re,subprocess,sys,os,tempfile,time
g=os.path.abspath(sys.argv[1] if len(sys.argv)>1 else '.'); n=int(sys.argv[2]) if len(sys.argv)>2 else 3
names=re.findall(r'_test\(&?"((?:[^"\\]|\\.)*)"',open(g+'/tools/Tests.gd').read()); t=time.time(); ps=[]
for i in range(n):
    d=tempfile.mkdtemp(prefix='pinetest'); e=dict(os.environ,XDG_DATA_HOME=d,TEST_ONLY='|'.join(names[i::n])); o=open(d+'/out.txt','w+'); ps.append((subprocess.Popen(['godot','--headless','--path',g,'--fixed-fps','60','scenes/tests.tscn'],env=e,stdout=o,stderr=subprocess.STDOUT),o))
bad=0
for i,(p,o) in enumerate(ps):
    p.wait(); o.seek(0); s=o.read(); f=[l for l in s.splitlines() if re.search(r'\bFAIL|SCRIPT ERROR|Parse Error',l)]; bad+=len(f); print(f'part {i+1}: exit {p.returncode}, {o.name}'); print('\n'.join(f[:12])); print('  '+'\n  '.join(s.strip().splitlines()[-3:]))
print(len(names),'tests named,',bad,'failure lines,',round(time.time()-t),'s')
sys.exit(1 if bad or any(p.returncode for p,_ in ps) else 0)
