"""重新下載 CC0 原始錄音：python fetch.py <輸出夾>（來源：Hugging Face 的 FSD50K 鏡像）"""
import json,os,subprocess,sys
H=os.path.dirname(os.path.abspath(__file__)); O=sys.argv[1]; os.makedirs(O,exist_ok=True)
for i,s in json.load(open(H+"/split.json")).items():
    p=f"{O}/{i}.wav"; os.path.exists(p) or subprocess.run(["curl","-sL","--retry","4","-o",p,f"https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/clips/{s}/{i}.wav"],check=True)
