# 會議 #5 — 最終雙模型審核（Final two-model review）

規則：每一輪成果須由**另外兩個模型**（glm、muse）審核並給出 PASS 才算完成。

## Round 1（v2.2，加血跡／地圖後）
附件：title / play / blood / gore / pain / map / boss / over 實機截圖。
原始回覆：`m5_glm_final.txt`、`m5_muse_final.txt`

- **muse：VERDICT: PASS**
- **glm：VERDICT: FAIL**，必須修正：
  1. 血花池只有 3 格（`fx_t: .res 3`），宣稱的「6 滴血花」實際上不可能出現。
  2. 地圖截圖出現「魔王紫點＋3 紅點」同時存在＝不可達狀態（魔王波 `spawn_left=0` 且需清空 `e_act`），判定截圖為擺拍。
  3. `over` 截圖其實不是 GAME OVER（HP 未歸零、hall 仍活躍），須提供真正 HP=0 的畫面。
  （附帶：HUD 分數與 WAVE 無分隔；標題未列 SELECT。）

## 修正（v2.3）
1. 血粒子池 `fx_t/fx_x/fx_y` 由 3 格擴為 **6 格**，`gore_burst` 6 滴全部命中（測試 `gore burst (6/6)` PASS）。
2. 地圖改為**兩個可達狀態**各拍一張：一般惡魔波（`shot_map`，3 紅點）與魔王波（`shot_mapboss`，僅紫點）。
3. `shot_over` 改為真正 HP=0：血條空框、`GAME OVER` 橫幅、精靈清空、`gstate=2`。
4. HUD 版面重排：`SCORE 0150  WAVE01`（加入分隔），序號欄仍在可見區內。
5. 標題畫面新增 `SELECT   AUTOMAP` 一行；標題惡魔列移出操作文字區以避重疊。

## Round 2（v2.3）
附件：同上一組、但為修正後的實機截圖。
原始回覆：`m6_glm_final2.txt`、`m6_muse_final2.txt`

- **glm：VERDICT: PASS**（僅一項非阻斷 nitpick：標題惡魔與文字略重疊 → 已於 v2.3 一併調整）
- **muse：VERDICT: PASS**

## 結論
**兩模型皆 PASS，本輪通過。** 最終 ROM：`fcdoom001.nes`（40976 bytes，mapper 0），`make test` 31 條斷言全通過。
