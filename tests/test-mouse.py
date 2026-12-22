#!/usr/bin/env python3
# Mouse in terminal mode: runs the real tmux.conf and tmux-click in a 60x24
# terminal, sends real mouse codes, and checks what ends up on the screen.
# Usage: test-mouse.py <tmux.conf>. Needs tmux, less and tmux-click installed
# in /usr/local/lib/travisos.
import pty,os,sys,time,subprocess,select,fcntl,termios,struct
CONF=sys.argv[1]; S=['tmux','-L','t']
def t(*a): return subprocess.run(S+list(a),capture_output=True,text=True).stdout.rstrip('\n')
subprocess.run(S+['kill-server'],capture_output=True)
pid,fd=pty.fork()
if pid==0:
    os.environ['TERM']='xterm-256color'; os.environ['PS1']='$ '; os.environ.pop('DISPLAY',None)
    os.execvp('tmux',S+['-f',CONF,'new-session','-s','m','env PS1="$ " bash --norc --noprofile'])
fcntl.ioctl(fd,termios.TIOCSWINSZ,struct.pack('HHHH',24,60,0,0))
def pump(s=.4):
    e=time.time()+s
    while time.time()<e:
        if select.select([fd],[],[],.05)[0]: os.read(fd,65536)
def w(s,d=.5): os.write(fd,s.encode()); pump(d)
def ev(b,x,y,up=False): w(f"\x1b[<{b};{x+1};{y+1}{'m' if up else 'M'}",.15)
def click(x,y,b=0): ev(b,x,y); ev(b,x,y,True); pump(.7)
fails=0
def ok(n,got,want):
    global fails
    g= got==want; fails+=not g; print('ok  ' if g else 'FAIL',n,'' if g else f'got {got!r} want {want!r}')
pos=lambda:(int(t('display','-p','#{cursor_x}')),int(t('display','-p','#{cursor_y}')))
line=lambda y:t('capture-pane','-p','-S',str(y),'-E',str(y))
pump(1); w('clear\r')
w('echo hello brave world'); click(13,0); w('X'); ok('typing after a click lands before the clicked letter',line(0),'$ echo hello Xbrave world')
w('\x1b[D\x1b[D'); ok('arrow keys still work',pos()[0],12)
click(50,0); ok('click past the end goes to the end',pos()[0],len('$ echo hello Xbrave world'))
click(0,0); ok('click on the prompt goes to the start',pos()[0],2)
click(5,10); ok('click on empty area does nothing',pos(),(2,0))
w('\x05\x15clear\r'); w('echo '+'abcdefghij'*12); y=pos()[1]; click(20,1); ok('long command: click on wrapped row',pos(),(20,1)); click(7,0); ok('long command: click on first row',pos(),(7,0)); click(4,2); ok('long command: click on last row',pos()[1],2)
w('\x05\x15clear\r'); w('printf "one two three\\n"\r'); w('echo '); p=pos(); click(4,1); ok('click on old output does nothing',pos(),p)
ev(0,4,1); ev(32,5,1); ev(32,6,1); ev(0,6,1,True); pump(.6)
ok('drag copies the whole word, last letter too',t('show-buffer'),'two'); buf=t('show-buffer'); ok('highlight stays after letting go',t('display','-p','#{pane_in_mode}#{selection_present}'),'11')
click(5,2,2); pump(.5); ok('right click pastes',line(2),'$ echo '+buf)
w('\x05\x15seq 100\r'); 
for _ in range(4): ev(64,5,5)
ok('wheel up scrolls back',t('display','-p','#{pane_in_mode}')!='0' and int(t('display','-p','#{scroll_position}'))>0,True)
for _ in range(6): ev(65,5,5)
ok('wheel down returns',t('display','-p','#{pane_in_mode}'),'0')
for _ in range(2): ev(64,5,5)
click(5,5); ok('click leaves the history',t('display','-p','#{pane_in_mode}'),'0')
w('seq 200 | less\r',1); [ev(65,5,5) for _ in range(2)]; ok('wheel scrolls in less',line(0),'7'); w('q')
drag=lambda a,b,y:(ev(0,a,y),ev(32,a+1,y),ev(32,b,y),ev(0,b,y,True),pump(.5))
mode=lambda:t('display','-p','#{pane_in_mode}')
w('clear\r'); w('echo hello brave world'); drag(7,12,0); w('\x7f'); ok('delete removes the highlighted text',line(0),'$ echo brave world'); ok('delete leaves the highlight mode',mode(),'0')
drag(17,13,0); w('\x7f'); ok('dragging right to left deletes too',line(0),'$ echo brave'); w('new'); ok('typing goes on at that spot',line(0),'$ echo brave new')
drag(0,6,0); w('\x7f'); ok('the prompt cannot be deleted',line(0),'$ brave new')
drag(2,6,0); w('X'); ok('typing drops the highlight and types',(line(0)[:2],'X' in line(0),mode()),('$ ',True,'0'))
w('\x05\x15clear\r'); w('echo '+'abcdefghij'*12); ev(0,50,0); ev(32,55,0); ev(32,3,1); ev(0,3,1,True); pump(.5); w('\x7f'); ok('delete across a wrapped line',len(t('capture-pane','-p','-J','-S','0','-E','2').strip()),127-14)
w('\x05\x15clear\r'); w('echo one two\r'); w('echo keep'); drag(0,2,1); w('\x7f',.8); ok('old output is not deleted',(line(1),line(2)),('one two','$ echo keep'))
w('\x05\x15clear\r'); w('echo one two'); drag(7,10,0); w('\x1b[7771~'); w('\x05'); w('\x1b[7770~'); ok('command+X cuts, command+V pastes',line(0),'$ echo twoone')
drag(7,9,0); w('\x05\x15'); w('echo one two'); t('set-buffer','three'); drag(7,9,0); t('set-buffer','three'); w('\x1b[7770~'); ok('pasting over a highlight replaces it',line(0),'$ echo three two')
w('\x05\x15clear\r'); w('echo one\r'); w('echo '); drag(0,2,1); w('\x1b[7770~'); ok('copy old output, paste into the command',line(2),'$ echo one')
raw=lambda:subprocess.run(S+['show-buffer'],capture_output=True,text=True).stdout
w('\x05\x15clear\r'); w('printf "one two   \\nsecond line\\n%s\\n" '+'abcdefghij'*9+'\r'); y=t('capture-pane','-p').split('\n').index('one two')
drag(0,40,y); ok('drag into empty space adds no line break',raw(),'one two')
drag(6,0,y); ok('right to left copies the same',raw(),'one two')
ev(0,0,y); ev(32,3,y+1); ev(32,5,y+1); ev(0,5,y+1,True); pump(.5); ok('two lines keep the break between them',raw(),'one two\nsecond')
drag(0,30,18); ok('empty space keeps the last copy',raw(),'one two\nsecond')
ev(0,0,y+2); ev(32,9,y+3); ev(32,40,y+3); ev(0,40,y+3,True); pump(.5); ok('a wrapped line stays one line',raw(),'abcdefghij'*9)
w('\x05\x15clear\r'); w('seq 100\r'); w('echo a bb c'); y=pos()[1]; drag(9,10,y); w('\x7f'); ok('delete works with a long history',line(y),'$ echo a  c')
ev(0,2,y); ev(0,2,y,True); ev(0,7,y); ev(0,7,y,True); 
for _ in range(2): ev(64,5,5)
w('z'); ok('typing while scrolled goes to the command',(mode(),'z' in line(y)),('0',True)); w('\x05\x15')
w('sleep 2\r',.3); click(1,3); w('',2.2); ok('click while a program runs types nothing',line(pos()[1]),'$')
t('kill-server'); print('FAILED' if fails else 'ALL PASS',fails); sys.exit(fails>0)
