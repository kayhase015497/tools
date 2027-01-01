# 陸戰人體動作來源

**Ajian Motion 6.5**　https://github.com/Ajian-Motion/ajian-motion （2027-01-02 版）

使用內容：`Motions/` 的 200 段動作資料與 `rig.json` 骨架，兩者依該專案 NOTICE 屬 MIT 授權。轉檔成 `godot-rift/data/rift/motion.bin`（`tools-src/rift/motion/bake.py`）。

**沒有使用**「阿笺」角色（模型、外觀、綁定）：該角色是另外的非商業授權，不可改作或再散布，不要放進本 repo。

## 授權全文

```
MIT License

Copyright (c) 2026 Ajian Motion contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## 真人武術（R41）：CMU Graphics Lab Motion Capture Database

- 原始資料：mocap.cs.cmu.edu；BVH 轉檔：Bruce Hahne（cgspeed.com），取自 github.com/una-dinosauria/cmu-mocap
- 使用條款（摘自資料庫網站）："This data is free for use in research and commercial projects worldwide." 可放進作品、可商用，但**不可把資料本身（含轉檔）拿去賣**。Bruce Hahne 對轉檔不另加限制。
- 本專案只收 23 小段、已轉到鐵騎骨架（`godot-rift/data/rift/kungfu.bin`），原始檔不放進 repo。
- 致謝文字（依對方要求）：The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
- 用到的檔：13_17、14_01、74_04、74_06、75_16、86_06、87_01、87_03、88_06、90_05、90_07、135_01、135_04、135_07、135_09、135_10、135_11、141_14、143_24、144_09
