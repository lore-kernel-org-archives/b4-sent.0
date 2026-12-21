From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v4 0/4] clk: samsung: exynos7: Keep peripheral buses
 accessible and expose MCT and AUD
Date: Mon, 21 Dec 2026 13:27:19 +0000
Message-Id: <20261221-clk-exynos7-peric-mct-aud-v4-0-9de60e4c7917@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42RzW7bQAyEX8XQuVvsclek5FPeo+iBfxurje1Uk
 o0Egd+9G6WHuociFwIDcD4Ohm/d4vPkS7ffvXWzX6dlOp+aKF92nR749OhhsqY7iIAJIAZ9+hn
 85fV0Xig8N6+Go66BLxZMkEV1lF68a/7n2ev0srG/ff/Qy0V+uK7vwD8bs/+6tKPrx1onvHjQ8
 /E4rftdVBAlJ6oDl3a9NzTOxLEMTVUnsyIOZUPxqoeWdb+T7AiDUdaYDEtGl4wmlEeC7LGN0SR
 KvHeVIbnXEa1aKqgRUY2KqJCVIRYQLD1gpXtXC2TmOFRQLgUYSulZR28UYxbinFjrMNy7yIjA3
 dmgaMpACQmxj2xMkmrtS0sfmbv31g7Tsp7n1+1B17SV9IlfXFOIgbNAtcFQkz48Hnl6+tqq3ah
 X+DQJGimPydljw2X4l5T/JqX/kXIjSVbCsSWjeEe63W6/ASq5tN6MAgAA
X-Change-ID: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be
To: bmasney+clk@redhat.com, s.nawrocki@samsung.com, 
 jbrunet+clk@baylibre.com, krzk@kernel.org, conor+dt@kernel.org, 
 sboyd@kernel.org, cw00.choi@samsung.com, robh@kernel.org, 
 peter.griffin@linaro.org
Cc: linux-samsung-soc@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859639; l=2413;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=/QGMBT2YOP6bF8e26wxwTnsekeCk+EgkUJ6Qn4Et9+E=;
 b=YoirFUDfWjIcYEcMmaO9RS5HQIlR2hvbcA32t6JRxF7TNJCicMSUErcfCcnQt7mXd63dRF93K
 t0sZmnSfij2CAx568001jk+O8Q4kkkpbbkPew55pPRxyCcQMvaMgmbB
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The first two patches protect the PERIC and PERIS register buses
independently of the new clock IDs. The last two patches expose the
MCT and audio clocks. ACLK_SRAMC and ACLK_ADMA supply the SRAM and
DMA clocks used by Exynos7420 LPASS [1].

[1] https://lore.kernel.org/r/20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com
[2] https://lore.kernel.org/r/20261221-clk-samsung-nr-clks-v1-0-daab0fa130a0@oss.qualcomm.com

Changes in v4
- Rebase on the four Samsung clock count cleanups [2]. Update the
  driver-local CLKS_NR_PERIS and CLKS_NR_AUD in the consumer patch.
- Shorten the binding commit message.
- Link to v3: https://lore.kernel.org/r/20261221-clk-exynos7-peric-mct-aud-v3-0-b3c769a3b702@gmail.com

Changes in v3
- Split the PERIS fix from the MCT and AUD additions and identify
  both the TOPC gate and the PERIS mux change in the Fixes tags.
- Link to v2: https://lore.kernel.org/r/20261220-clk-exynos7-peric-mct-aud-v2-0-391eae0b2f32@gmail.com

Changes in v2
- Register PCLK_MCT only after the binding defines its ID.
- Keep the PERIS bus clock enabled and save its gate on suspend.
- Size PERIS and AUD clock tables locally, preserving existing macros.
- Link to v1: https://lore.kernel.org/r/20261220-clk-exynos7-peric-mct-aud-v1-0-a3b2fd8d6c1c@gmail.com

Sashiko flagged issues in v2. OpenAI Codex (GPT-6) assisted with
review, code, commit messages and local testing. The changes were
built on v7.4-rc7. They have not been tested on hardware.

---
Jiang Tianyou (4):
      clk: samsung: exynos7: Keep the PERIC bus clocks enabled
      clk: samsung: exynos7: Keep the PERIS bus clock enabled
      dt-bindings: clock: exynos7: Add MCT, AUD UART and SRAM clock IDs
      clk: samsung: exynos7: Expose MCT and AUD clocks

 drivers/clk/samsung/clk-exynos7.c       | 29 ++++++++++++++++++++++-------
 include/dt-bindings/clock/exynos7-clk.h |  4 ++++
 2 files changed, 26 insertions(+), 7 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be
prerequisite-patch-id: b3e628d73c01d6436eb36db739723e07239db0b0
prerequisite-patch-id: 481eef96dfd146c066cd74bcb7d48042b64526f7
prerequisite-patch-id: d6ddde68f2ca442a2445ac9edfddaab7a31acf88
prerequisite-patch-id: 7d772eeead24c13271676650ada7b1ff54d730aa

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

