From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/4] clk: samsung: exynos7: Keep peripheral buses
 accessible and expose MCT and AUD
Date: Mon, 21 Dec 2026 00:34:49 +0000
Message-Id: <20261221-clk-exynos7-peric-mct-aud-v3-0-b3c769a3b702@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43Pz27CMAwG8Fepcp6n/ClN4cR7TBwcx4VstGVJW
 oFQ351QdtiR4yfZv8++i8QxcBK76i4izyGFcSjBfFSCTjgcGYIvWWipG6W1BDr/AF9vw5gsXMo
 uQU8ZcPLgXYOOaOs2jkXZv0TuwnW1vw6vnCb3zZSf4N9E5N+plObXmHCYGGjs+5B3lSTtyLK1X
 Yt1ad/4xqOxKOu2pI6t97VjXYunfgopj/G2PjKrFXvj5lmBBDROd771DSnaH3sM589ywqrO+m1
 JF8lsFSPLwhn9X1qW5QG6ssXjagEAAA==
X-Change-ID: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be
To: jbrunet+clk@baylibre.com, sboyd@kernel.org, s.nawrocki@samsung.com, 
 bmasney+clk@redhat.com, robh@kernel.org, peter.griffin@linaro.org, 
 krzk@kernel.org, cw00.choi@samsung.com, conor+dt@kernel.org
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, alim.akhtar@samsung.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813290; l=1764;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=jbAiPToc3hImCfFPrb6mPGbuOvP+19HwHO+EymVm8rc=;
 b=ydUdWvovhphYtMFqyn8EsTBUOQyaiK7IkTSJIhC8RCtz5jOEjUSmLlvA3WR/qsTYpaKfsmS8H
 0ZxYG9fEHI6DlRpQWxC2SGFvgiaIEqN9Ft/6d3U4g0UhUDTlGzgvZzD
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The first two patches protect the PERIC and PERIS register buses
independently of the new clock IDs. The last two patches expose the
MCT and audio clocks. ACLK_SRAMC and ACLK_ADMA supply the SRAM and
DMA clocks used by Exynos7420 LPASS [1].

[1] https://lore.kernel.org/r/20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com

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
 include/dt-bindings/clock/exynos7-clk.h |  6 ++++++
 2 files changed, 28 insertions(+), 7 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

