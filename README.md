# FCDOOM001 — FACEDOOM（FC／紅白機）

任天堂紅白機（NES）原創第一人稱射擊遊戲。**NROM / iNES Mapper 0**：32KB PRG + 8KB CHR-ROM，無 mapper 晶片、無擴充音源、無卡帶 RAM。

玩法刻意把 DOOM 簡化到極致：**面對惡魔、扣下扳機，就一定會命中**——沒有瞄準技巧、沒有時機判定、沒有自由移動。三條走道各有一隻惡魔由遠而近逼近；用 ← → 切換你「面對」的走道，按 A／B 開火。你唯一的兩個決策是**面對哪條走道**與**何時把子彈用完去換彈**。

本作由三個多模態 AI agent（deepseek、glm、muse）以一連串線上會議協作完成，會議紀錄見 `meetings/`。

## 線上試玩
- 試玩頁：<https://yl01inve.github.io/fcdoom001/demo/>
- 專案首頁（自動導向試玩頁）：<https://yl01inve.github.io/fcdoom001/>
- 本機：`python3 -m http.server -d docs/demo 8000` 後開 <http://localhost:8000/>

## 畫面

| 標題 | 遊戲中 | 魔王波 | 結束 |
|---|---|---|---|
| ![標題](docs/title.png) | ![遊玩](docs/play.png) | ![魔王](docs/boss.png) | ![結束](docs/over.png) |

## 操作
| 操作 | 指令 |
|---|---|
| 切換面對的走道 | ←／→（十字鍵） |
| 開火（面對的走道必中） | A 或 B |
| 暫停 | START |
| 開始／回到標題 | START 或 A |

彈匣 6 發，打完自動裝填（約 0.7 秒，期間無法開火），HUD 以 6 個彈藥點顯示（亮＝有彈、暗＝空）。
網頁鍵盤：← → 切換，K／空格＝A、J＝B、Enter＝START；支援手把與觸控。

## 玩法規則
- **命中**：只要面對的走道上有惡魔，開火必中，與距離無關。
- **敵人**：三段距離（遠／中／近），每前進一段重新判定。抵達近身時會先**撲咬蓄力並閃爍**（約 0.6 秒），此期間擊殺可取消咬擊；未擊殺則被咬 −12。
- **生命**：80。生命歸零＝GAME OVER（按 START 回標題）。
- **波次**：逐波增加數量與速度；**每第 4 波**出現魔王（8 發子彈，亮紫色，只在正中央走道＝中路可命中，為最簡化的「對準要害」）。
- **計分**：依距離 50／100／150，魔王 +1000。

## 建置與測試
需要 cc65（`ca65`/`ld65`）、Python 3 + Pillow、Node.js。
```
npm install
make                 # 產生 fcdoom001.nes 並複製到 docs/demo/
node tools/test.js   # 26 條自動斷言：狀態機、瞄準夾限、必中開火、彈藥/裝填、撲咬、魔王、死亡、1200 幀不當機
```

## 美術與音效
`tools/art.py` 以程序方式產生 8KB CHR-ROM（字型、走廊、惡魔 3×2 動畫、魔王 32×32、準心、彈藥點）與資料表；全部為原創點陣圖，**未取用任何 DOOM 素材**。音效與配樂由 `src/sound.s` 驅動 2A03 APU（無 DPCM）。

## 架構
- `src/main.s` — 遊戲引擎：狀態機、瞄準/開火、敵人、波次/魔王、HUD、渲染。
- `src/sound.s` — 2A03 音效與音樂。
- `src/nes.cfg` — NROM linker config。
- `tools/art.py` — CHR 與資料表產生器。
- `tools/emu.js` — jsnes headless 測試載具；`tools/shot.js` — 截圖。
- `docs/demo/index.html` — 瀏覽器 jsnes 試玩（含觸控與手把）。

## 授權
GPL-3.0（須保留署名，見 NOTICE）。本作為原創作品，非官方；與 id Software 無關。模擬器核心為 jsnes（Apache-2.0）。
