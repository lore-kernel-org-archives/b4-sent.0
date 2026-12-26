From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v5 0/4] clk: samsung: exynos7: Keep peripheral buses
 accessible and expose MCT and AUD
Date: Sat, 26 Dec 2026 11:49:39 +0000
Message-Id: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43RzW7bMAwH8FcJfJ4GiaJFO6e+x7ADv9R4a5LOd
 oIWRd59arpDswFDLgII6P8jQb51i8+TL91289bNfp6W6XhoRf9l0+mOD48eJmt1BxFKAohBn34
 Gf3k9HBcKzy2rYa9r4JMFk8KiOkov3rX88+x1erna375/1MtJfriu7+CfH7P/OrWm68e3Tnjxo
 Mf9flq3m6ggSk5UB8bWvbdinIkjDq2qTmYoDnileNVdm3W7kewFBqOsMVnBXFxyMaE8EmSP7Rl
 NosTbFA7JvY7FqiUsGktRIxQVMhwighTsoVS6TbWBzLwMFZQRgQGxZx29KcYsxDmx1mG4TZERg
 buzAWrKQKlQKX1kY5JUa49t+sjcvW9tNy3rcX69Huicrku64xbnFGLgLFBtsKJJHx73PD19bau
 9qme4W4Im5TE5e2xchr+l/FlK/5NykyQrlbFNRvEfCe+WsEljW3x0VBoTfZYul8tvW29XgdYCA
 AA=
X-Change-ID: 20261220-clk-exynos7-peric-mct-aud-db6abcc9b5be
To: krzk@kernel.org, conor+dt@kernel.org, s.nawrocki@samsung.com, 
 peter.griffin@linaro.org, cw00.choi@samsung.com, bmasney+clk@redhat.com, 
 robh@kernel.org, sboyd@kernel.org, jbrunet+clk@baylibre.com
Cc: linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285779; l=2847;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=M/qPsHlxlfrvFq+u+sOYZJCIlqIsXwMn+fW8HJWM3PA=;
 b=k+yV8+pf1AK9JvRGz/bY2ivoIeeGUTNKNEHjlW1zn/k0hRjPfWFlZW/KqOpI3wurbRAyFcirk
 H1vQ+Phh0GVCLSd7w+CKE3kRfaIIhBxtNmVxuvj15jpSKOBRMLj+0ex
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

Changes in v5
- Save ENABLE_ACLK_TOPC0 and ENABLE_SCLK_TOPC1 alongside ENABLE_ACLK_TOPC1
  in topc_clk_regs[], matching vendor clk-exynos7420.c.
- Explain why CLK_IS_CRITICAL is used on CLK_OF_DECLARE CMUs (no runtime
  PM device) and why aclk_mscl_532 remains unflagged.
- Cite vendor clk-exynos7420.c line numbers for pclk_mct (bit 5) and
  aclk_sramc (bit 30).
- Collect Conor Dooley's Acked-by on the binding header patch.
- Link to v4: https://lore.kernel.org/r/20261221-clk-exynos7-peric-mct-aud-v4-0-9de60e4c7917@gmail.com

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

Sashiko flagged issues in v2 and v4. This revision has not been tested on
hardware.

---
Jiang Tianyou (4):
      clk: samsung: exynos7: Keep the PERIC bus clocks enabled
      clk: samsung: exynos7: Keep the PERIS bus clock enabled
      dt-bindings: clock: exynos7: Add MCT, AUD UART and SRAM clock IDs
      clk: samsung: exynos7: Expose MCT and AUD clocks

 drivers/clk/samsung/clk-exynos7.c       | 28 +++++++++++++++++++++-------
 include/dt-bindings/clock/exynos7-clk.h |  4 ++++
 2 files changed, 25 insertions(+), 7 deletions(-)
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

