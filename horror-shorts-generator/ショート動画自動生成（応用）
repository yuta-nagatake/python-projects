"""Local vertical-video generator: JSON + images -> MP4, SRT, thumbnail, post text."""
import argparse
import array
import json
import math
import os
from pathlib import Path
import random
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import wave
import io

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent
W, H, FPS, SR = 720, 1280, 24, 24000


def command(*args):
    subprocess.run([str(x) for x in args], check=True)


def font_file(cfg):
    candidates = [cfg.get('font_path'),
                  str(Path(os.environ.get('WINDIR', 'C:/Windows')) / 'Fonts/meiryob.ttc'),
                  str(Path(os.environ.get('WINDIR', 'C:/Windows')) / 'Fonts/YuGothB.ttc'),
                  '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',
                  '/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc']
    for name in candidates:
        if name and Path(name).is_file():
            return name
    raise RuntimeError('日本語フォントが見つかりません。config.json の font_path を設定してください。')


def font(cfg, size):
    return ImageFont.truetype(cfg['_font'], size)


def wrap(draw, text, fnt, width):
    lines = []
    for paragraph in text.splitlines():
        line = ''
        for char in paragraph:
            if line and draw.textlength(line + char, font=fnt) > width:
                lines.append(line)
                line = char
            else:
                line += char
        lines.append(line)
    return lines


def caption(draw, text, cfg, center, width, size, max_lines, color='white'):
    for n in range(size, 17, -2):
        fnt = font(cfg, n)
        lines = wrap(draw, text, fnt, width)
        if len(lines) <= max_lines:
            break
    else:
        raise ValueError('字幕が長すぎます: ' + text)
    height = n + 12
    for i, line in enumerate(lines):
        draw.text((center[0], center[1] + (i - (len(lines)-1)/2)*height), line,
                  font=fnt, fill=color, anchor='mm', stroke_width=2, stroke_fill='black')


def background(scene, base, seed):
    if scene.get('image'):
        p = base / scene['image']
        if not p.is_file():
            raise FileNotFoundError(p)
        with Image.open(p) as im:
            return ImageOps.fit(ImageOps.exif_transpose(im).convert('RGB'), (W,H))
    # Original procedural fallback, not a photorealistic or AI-generated photo.
    im = Image.new('RGB', (W,H), (13,9,13))
    d = ImageDraw.Draw(im)
    for i in range(13):
        x = 25 + i*25
        y = 145 + i*37
        d.rectangle((x,y,W-x,1060-i*34), outline=(90-i*5,22,29), width=4)
    rng = random.Random(seed)
    x = rng.randint(290,430)
    d.ellipse((x-60,390,x+60,520),fill=(5,4,6),outline=(130,29,39),width=3)
    d.polygon([(x-48,500),(x+48,500),(x+110,790),(x-110,790)],fill=(5,4,6))
    for xx in (x-20,x+20):
        d.ellipse((xx-3,445,xx+3,451),fill=(228,32,42))
    for y in range(0,H,5):
        d.line((0,y,W,y),fill=(17,11,15),width=1)
    return im


def frame(scene, episode, cfg, base, seed, path):
    im = background(scene, base, seed)
    d = ImageDraw.Draw(im)
    d.rectangle((0,0,W,132),fill=(9,7,10))
    d.rectangle((0,130,W,135),fill=(210,28,40))
    caption(d,cfg['channel_name'],cfg,(W//2,57),600,34,1)
    d.rectangle((0,900,W,H),fill=(9,7,10))
    d.rectangle((44,917,W-44,923),fill=(210,28,40))
    caption(d,scene.get('label','記録'),cfg,(W//2,967),600,42,2,'#ff535c')
    caption(d,scene.get('caption',scene['text']),cfg,(W//2,1075),600,37,4)
    if episode.get('fiction',True):
        caption(d,'創作ホラー',cfg,(W//2,1190),500,21,1,'#cccccc')
    im.save(path)


def thumbnail(episode,cfg,base,path):
    scene = episode['segments'][0]
    im = background(scene,base,42)
    d = ImageDraw.Draw(im)
    d.rectangle((0,0,W,135),fill=(9,7,10))
    caption(d,cfg['channel_name'],cfg,(W//2,65),620,40,1)
    d.rectangle((0,785,W,H),fill=(9,7,10))
    caption(d,'閲覧注意',cfg,(W//2,850),600,54,1,'#ff454f')
    caption(d,episode['title'],cfg,(W//2,1040),610,62,4)
    im.save(path,quality=92)


def api(cfg,path,data=None,params=None):
    url=cfg['voicevox_url'].rstrip('/')+path
    if params:
        url+='?'+urllib.parse.urlencode(params)
    request=urllib.request.Request(url,data=data,headers={'Content-Type':'application/json'} if data is not None else {})
    with urllib.request.urlopen(request,timeout=120) as response:
        return response.read()


def select_speaker(cfg):
    styles=[(p['name'],s['name'],s['id']) for p in json.loads(api(cfg,'/speakers')) for s in p['styles']]
    if not styles:
        raise RuntimeError('VOICEVOXの話者が取得できません。')
    sid=cfg.get('speaker_id')
    if sid is None:
        return next((s for s in styles if s[:2]==('玄野武宏','ノーマル')),styles[0])
    return next((s for s in styles if s[2]==sid),None) or (_ for _ in ()).throw(ValueError('speaker_id が存在しません'))


def speech(text,cfg,speaker):
    q=json.loads(api(cfg,'/audio_query',b'',{'text':text,'speaker':speaker}))
    q.update(speedScale=cfg['speed'],pitchScale=-0.04,intonationScale=0.9,
             prePhonemeLength=0.025,postPhonemeLength=0.045,
             outputSamplingRate=SR,outputStereo=False)
    with wave.open(io.BytesIO(api(cfg,'/synthesis',json.dumps(q).encode(),{'speaker':speaker})), 'rb') as w:
        if (w.getframerate(),w.getnchannels(),w.getsampwidth())!=(SR,1,2):
            raise ValueError('VOICEVOXの音声形式が想定と異なります。')
        return w.readframes(w.getnframes())


def write_wave(path,data):
    with wave.open(str(path),'wb') as w:
        w.setparams((1,2,SR,0,'NONE','not compressed'))
        w.writeframes(data)


def bgm(path,seconds):
    # Original synthesized drone + soft pulse, no external music samples.
    rng=random.Random(23)
    values=array.array('h')
    for i in range(round(SR*seconds)):
        t=i/SR
        a=(.085*math.sin(2*math.pi*48*t)+.04*math.sin(2*math.pi*51.3*t)
           +.025*math.sin(2*math.pi*96*t+.65*math.sin(t*.7)))
        a*=.75+.25*math.sin(t*.65)**2
        pulse=t%1.45
        a+=.05*math.exp(-pulse*9)*math.sin(2*math.pi*67*pulse)+rng.uniform(-.004,.004)
        a*=min(1,t/.15,max(0,(seconds-t)/.2))
        values.append(int(max(-1,min(1,a))*32767))
    if sys.byteorder!='little':
        values.byteswap()
    write_wave(path,values.tobytes())


def stamp(seconds):
    ms=round(seconds*1000)
    return f'{ms//3600000:02}:{ms//60000%60:02}:{ms//1000%60:02},{ms%1000:03}'


def render(ep,cfg,base,out,speaker):
    name=ep['id']
    if not name or Path(name).name!=name or any(c in name for c in '\\/:*?"<>|') or name in ('.','..'):
        raise ValueError('id に使用できない文字があります。')
    out.mkdir(parents=True,exist_ok=True)
    audio=bytearray(); subtitles=[]; elapsed=0
    with tempfile.TemporaryDirectory() as tmp:
        temp=Path(tmp)
        segments=ep['segments']
        if not segments:
            raise ValueError('segments が空です。')
        for i,scene in enumerate(segments):
            text=scene['text']
            if speaker is not None:
                data=speech(text,cfg,speaker[2])
                frames=max(1,math.ceil((len(data)//2+round(SR*cfg['pause']))/(SR/FPS)))
                audio.extend(data)
                audio.extend(bytes(frames*(SR//FPS)*2-len(data)))
            else:
                frames=max(1,math.ceil(float(scene.get('seconds',max(1.3,len(text)/8)))*FPS))
            duration=frames/FPS
            image=temp/f'{i:03}.png'
            frame(scene,ep,cfg,base,i,image)
            # Subtle push-in; safe margins keep captions within the frame.
            vf=f"scale=1440:2560,zoompan=z='1+0.025*on/{max(1,frames-1)}':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d={frames}:s={W}x{H}:fps={FPS},format=yuv420p"
            command('ffmpeg','-hide_banner','-loglevel','error','-y','-i',image,'-vf',vf,
                    '-frames:v',frames,'-an','-c:v','libx264','-threads','2','-preset','veryfast','-crf','23',temp/f'{i:03}.mp4')
            subtitles.append(f'{i+1}\n{stamp(elapsed)} --> {stamp(elapsed+duration)}\n{scene.get("caption",text)}\n')
            elapsed+=duration
        (temp/'concat.txt').write_text(''.join(f"file '{i:03}.mp4'\n" for i in range(len(segments))),encoding='ascii')
        bgm_path=temp/'bgm.wav'
        bgm(bgm_path,elapsed)
        if cfg.get('bgm_path'):
            bgm_path=base/cfg['bgm_path']
            if not bgm_path.is_file():
                raise FileNotFoundError(bgm_path)
        args=['-f','concat','-safe','0','-i',temp/'concat.txt','-stream_loop','-1','-i',bgm_path]
        if speaker is not None:
            write_wave(temp/'voice.wav',audio)
            args+=['-i',temp/'voice.wav','-filter_complex',f'[1:a]volume={cfg["bgm_volume"]}[bg];[bg][2:a]amix=inputs=2:duration=shortest:normalize=0,alimiter=limit=0.95[a]','-map','0:v','-map','[a]']
        else:
            args+=['-map','0:v','-map','1:a','-af',f'volume={cfg["bgm_volume"]}']
        command('ffmpeg','-hide_banner','-loglevel','error','-y',*args,'-t',f'{elapsed:.6f}',
                '-c:v','copy','-c:a','aac','-b:a','128k','-movflags','+faststart',out/f'{name}.mp4')
    (out/f'{name}.srt').write_text('\n'.join(subtitles),encoding='utf-8')
    thumbnail(ep,cfg,base,out/f'{name}_thumbnail.jpg')
    voice_credit=f'\nVOICEVOX:{speaker[0]}' if speaker is not None else ''
    description=ep.get('description','')+ ('\n※創作ホラーです。' if ep.get('fiction',True) else '')
    (out/f'{name}_posting.txt').write_text(f'タイトル：{ep["title"]}\n\n{description}{voice_credit}\n\n{ep.get("hashtags","#shorts #ホラー #怖い話")}\n',encoding='utf-8')
    print(f'{name}: {elapsed:.2f}秒')
    if elapsed>30:
        print('注意：30秒超。台本の短縮を検討してください。')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--episodes',type=Path,default=ROOT/'episodes.json')
    parser.add_argument('--config',type=Path,default=ROOT/'config.json')
    parser.add_argument('--output',type=Path,default=ROOT/'output')
    parser.add_argument('--preview',action='store_true',help='VOICEVOXなし、BGMのみで生成')
    parser.add_argument('--only',help='指定idの動画のみ生成')
    args=parser.parse_args()
    if not shutil.which('ffmpeg'):
        raise RuntimeError('FFmpeg をインストールして PATH を設定してください。')
    cfg=json.loads(args.config.read_text(encoding='utf-8'))
    cfg['_font']=font_file(cfg)
    speaker=None if args.preview else select_speaker(cfg)
    if speaker:
        print(f'VOICEVOX: {speaker[0]} / {speaker[1]} (id={speaker[2]})')
    episodes=json.loads(args.episodes.read_text(encoding='utf-8'))
    selected=[ep for ep in episodes if args.only is None or ep['id']==args.only]
    if not selected:
        raise ValueError('該当するエピソードがありません。')
    for ep in selected:
        render(ep,cfg,args.episodes.resolve().parent,args.output.resolve(),speaker)


if __name__=='__main__':
    try:
        main()
    except Exception as error:
        print(f'ERROR: {error}',file=sys.stderr)
        sys.exit(1)
