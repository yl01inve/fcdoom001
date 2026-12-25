# FCDOOM001 — DOOM E1M1（FC／紅白機）

任天堂紅白機（NES）上的**第一人稱射線投影（raycasting）引擎**，完整重現 DOOM 共享版第一關 **E1M1「Hangar」**。**NROM / iNES Mapper 0**：32KB PRG + 8KB CHR-ROM，無 mapper 晶片、無擴充音源、無卡帶 RAM。

不是準星小遊戲：**你可以自由走動、自由轉向**，像 Wolfenstein 3D 那樣在真正的 3D 迷宮裡探索 E1M1。地圖地形、**29 隻怪物的原始出現位置**，以及牠們的行為（待機／察覺／追擊／攻擊）都取自真實的 DOOM 關卡資料，沒有簡化。

## 這是什麼
- **引擎**：32 欄視角的 raycasting 渲染器（DDA 找牆、依距離著色、天花板／地板、Z-buffer 遮擋），玩家以 8.8 定點自由移動，逐軸碰撞。
- **地圖**：由共享版 `DOOM1.WAD` 的 `E1M1` 圖塊（467 頂點、475 線段、138 things）光柵化為 72×45 格；一側線段＝實心牆，牆面標記到「空洞側」以確保出生點不會卡牆。
- **怪物**：29 隻——16 隻 shotgun sergeant、9 隻 zombieman、4 隻 imp——位置與種類皆為原關卡數值。行為：附近玩家時察覺、朝玩家逼近（含碰撞）、進入攻擊距離後以冷卻時間攻擊，依種類造成不同傷害，可被子彈殺死。
- **玩家**：100 血、50 發彈藥，準星對準怪物按開火＝命中（具角度與距離判定，非必中）。
- **CPU 自動遊玩**：按 **SELECT** 或在網頁按「自動遊玩（CPU）」即可，由電腦自己尋路（沿 E1M1 出口的 BFS 路線）、避牆、朝準星上的怪物開火，一路走到 **E1M1 出口開關**，抵達時顯示 **LEVEL CLEARED**（過關）。

> 誠實說明：目前尚未實作**道具拾取**（E1M1 的 75 個 things）。怪物以 16×16 精靈（2×2 CHR 拼貼）呈現、攻擊以即時判定近似（imp 的火球尚未做成飛行投射物）。另外，主迴圈每次更新約跨 10 個視訊幀（約 6 Hz），上傳 nametable 的黑屏時間會溢出到下一幀前段，導致畫面上方每約 10 幀出現一次輕微暗帶（forced-blank 溢出的已知限制）。這些是後續工作。

## 線上試玩
- 試玩頁：<https://yl01inve.github.io/fcdoom001/demo/>
- 專案首頁（自動導向試玩頁）：<https://yl01inve.github.io/fcdoom001/>
- 本機：`python3 -m http.server -d docs/demo 8000` 後開 <http://localhost:8000/>

## 畫面
| 起點（Hangar） | 走廊 | 遭遇怪物 | 開火 |
|---|---|---|---|
| ![起點](docs/start.png) | ![走廊](docs/corridor.png) | ![怪物](docs/monster.png) | ![開火](docs/fire.png) |

## 操作
| 操作 | 按鍵 |
|---|---|
| 前進／後退 | ↑ ／ ↓（十字鍵上／下） |
| 左轉／右轉 | ← ／ →（十字鍵左／右） |
| 開火 | A 或 B |
| SELECT | 切換 CPU 自動遊玩（自己走到出口過關） |
| START | 未使用（生命歸零後自動重新開始） |

網頁鍵盤：↑↓←→ 或 W A S D 移動／轉身，K／空格＝開火，Enter＝START；支援手把與觸控。

## 玩法
- 自由走動；牆壁會擋住去路。
- 準星（畫面中央）對準怪物、在攻擊角度內按開火即可命中（子彈消耗 1）；**牆後的怪物打不到**（與畫面遮擋用同一 Z-buffer 判定）。
- 怪物在附近會主動靠近；距離 2 格內、且**中間沒有牆**時，會週期性攻擊玩家，依種類造成 4／6／9 點傷害。
- 血量歸零＝重新開始（回到出生點、怪物全部重生）。
- 走到 E1M1 出口（原關卡的出口開關位置）即過關，顯示 LEVEL CLEARED。

## 建置與測試
需要 cc65（`ca65`/`ld65`）、Python 3 + Pillow、Node.js。
```
make                 # 由 tools/doom1.wad 產生 build/map.bin，再生成 CHR/資料表、組譯、連結，並複製到 docs/demo/
node tools/test.js   # 自動斷言(27)：標頭、出生點朝向、29 隻怪物與種類、出生格不卡牆、移動/碰撞、轉身、命中開火(含面西)、牆後不可命中(LOS)、怪物追擊(x/y)、精靈左右方向、四面繪製、怪物攻擊、死亡重生、SELECT 切換 CPU、CPU 自動遊玩過關、2400 幀不當機
node tools/shot.js   # 產生 build/shot_*.ppm 截圖
```
`tools/doom1.wad`（共享版 DOOM1.WAD）**未納入版控**；請自 id Software 的共享版取得後放到 `tools/doom1.wad`（`tools/mapdata.py` 會讀取 `E1M1`）。

## 架構
- `src/main.s` — 引擎：raycaster、玩家移動/碰撞、怪物 AI 與渲染、命中掃描、HUD、NMI/blit。
- `src/nes.cfg` — NROM linker config。
- `tools/mapdata.py` — 由 `DOOM1.WAD` 抽出 E1M1 為 `build/map.bin`（牆格 + 怪物/道具清單）。
- `tools/art.py` — 程序化 CHR 與資料表（三角表、紋理、字型、怪物精靈）。
- `tools/emu.js` — jsnes headless 測試載具；`tools/shot.js` — 截圖；`tools/test.js` — 斷言。
- `docs/demo/index.html` — 瀏覽器 jsnes 試玩（含觸控與手把）。

## 授權
GPL-3.0（須保留署名，見 NOTICE）。本作引擎與美術為原創；關卡資料取自 id Software 免費散布的共享版 DOOM1.WAD。與 id Software 無隸屬關係。模擬器核心為 jsnes（Apache-2.0）。
