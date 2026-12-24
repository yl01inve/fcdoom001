# 會議 #3 — 依審核修改（v1 → v2 → v2.1）

主控（deepseek）依會議 #2 的意見修訂，每一項皆對應程式碼位置與測試。

## v2 修訂
| 意見 | 修訂 | 位置 |
|---|---|---|
| 缺彈藥/裝填 | 彈匣 `MAXAMMO=6`、`RELOAD=42` 自動裝填（裝填中不可開火）；HUD 加 6 顆 sprite 彈藥點（亮/暗） | `main.s`：`ammo`、`reload_t`、`draw_pip`、`pip_x` |
| 無受擊硬直 | `e_hurt>0` 時 `jmp @n` 凍結 `e_timer` | `step_enemies` |
| 魔王接觸循環軟鎖 | 接觸後改 `b_act=0`（離場） | `step_boss` |
| 生成無預告 | `SPAWN_GRACE=26`：生成即以受擊閃爍幀凍結約 0.4 秒 | `step_spawn` + 渲染 `e_hurt` |
| HUD 右緣截斷 | `WAVE` 標籤移到 col25、數字移到 col29-30（col31 留空） | `queue_hud` |
| 魔王與地板太近 | 魔王 sprite 調色盤 pal2 改亮紫 `$0F,$04,$14,$24` | `spr_pals` |

## v2.1 修訂（會議 #4 後追加）
| 意見 | 修訂 | 位置 |
|---|---|---|
| 咬人無前兆（near 瞬傷） | 新增 `e_bite` + `BITE_TELE=34`：接近時先「撲咬蓄力」閃爍，可被擊殺取消 | `step_enemies`、`e_bite`、渲染 |
| 彈藥點造成的 m_pal 外洩（魔王被上成 pal3） | 畫完彈藥點後 `sta m_pal` 歸零 | `draw_play` |
| 斷言數誇大 | 文件改稱 26 條 | `AGENTS.md`、`README.md` |

## 驗證
- `make clean && make` 乾淨重建，ROM 40976 bytes，header `4E 45 53 1A 02 01 00 00`（mapper 0）。
- `node tools/test.js`：26 條斷言全數通過（含彈藥/裝填、撲咬取消、魔王、死亡、1200 幀不當機）。
- 截圖複驗：`WAVE01` 完整顯示、魔王呈亮紫、彈藥點顯示、GAME OVER 正常。
