From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/2] mfd: exynos-lpass: Add Exynos7420 LPASS support
Date: Sat, 26 Dec 2026 11:49:51 +0000
Message-Id: <20261226-mfd-exynos-lpass-exynos7420-v2-0-88eb74fe39b1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NWw6CMBQFt0Lut01qWylhK4aPPm61Rh72FoMh7
 N0qfE7OycwKhCkiQVutkPAdKY5DAXGqwN3NcEMWfWEQXNRnITjrg2e4fIaR2HMyRAdoVTZdG+m
 4l1y6AMUwJQxx+duv3c402we6/FMej4SvuWTzfgNrCJkb+z7mtuJOWKdR69AYVfoXX3sjteGqK
 RRQe68sCgXdtn0BtHS1kssAAAA=
X-Change-ID: 20261220-mfd-exynos-lpass-exynos7420-76a3c0d303cf
To: peter.griffin@linaro.org, s.nawrocki@samsung.com, conor+dt@kernel.org, 
 robh@kernel.org, lee@kernel.org, krzk+dt@kernel.org
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 alim.akhtar@samsung.com, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285791; l=2602;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=R+A86riYQCB1TbPXpQuryZdN7r3CQQM5BGRgcOsil7w=;
 b=6g8m2IBYd02sGlkMwQOIi8UDAFcbftIg2nRnZZ+3G/Kh9VkqjyQbTYa0+eBbUzKE0CMHBR/cJ
 1vzPzfHb1diBinYwp3Ct0siSAvH9SK+Fb6rRqp+Gip00cLYK8Imf6Ea
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Exynos7420 support to the Samsung Exynos Low Power Audio Subsystem
(LPASS) binding and MFD driver. Exynos7420 retains both the LPASS TOP
(0x11400000) and LPASS-s (0x11500000) register ranges and uses separate
clock sets: sramc stays enabled while LPASS is active, and dmac is
enabled only around the LPASS_DMA_SW_RESET pulse so ADMA can clock-gate
independently afterward.

The Exynos7420 LPASS driver and integration have a runtime dependency on
the Exynos7 clock series providing ACLK_SRAMC, PCLK_UART and SCLK_UART.
The binding example uses literal clock IDs so it validates standalone on
v7.4-rc7.

Changes in v2
- Keep Exynos5433's sfr0_ctrl clock and example untouched while adding a
  separate Exynos7420 schema branch for the reset-only dmac clock and
  sramc clock.
- Document that Exynos7420 CMU_AUD does not register a pclk_sfr0 gate
  (drivers/clk/samsung/clk-exynos7420.c:80, 3320-3332 declares the enum
  entry without a gate), unlike Exynos5433's CLK_PCLK_SFR0_CTRL.
- Expand the Exynos7420 DT binding example with power-domains and child
  nodes (dma-controller with label, i2s and serial using exynos7-uart),
  using literal clock IDs with comments instead of header #undefs.
- Clarify that hardware VERSION 0x00370100 was observed on Exynos7420
  silicon whereas Samsung's universal7420 lpass.c maps the compatible to
  LPASS_VER_370210 without reading a version register.
- Cite vendor sound/soc/samsung/lpass.c:120-123, 634-641, 685,
  1111-1117 and 1209-1210 for the reset sequence and interrupt masks
  (intr_ca5_mask 0x01, intr_cpu_mask 0x5f).
- Set match data explicitly via device_get_match_data(), unwind failed
  enable/probe before enumerating children, and propagate runtime resume
  errors.
- Add explicit array_size.h, dev_printk.h and err.h includes.
- Link to v1: https://lore.kernel.org/r/20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com

The v7.4-rc7 series is compile-tested and DT-schema checked. Hardware
testing of this exact revision has not yet been performed.

---
Jiang Tianyou (2):
      dt-bindings: mfd: samsung,exynos5433-lpass: Describe Exynos7420
      mfd: exynos-lpass: Add Exynos7420 support

 .../bindings/mfd/samsung,exynos5433-lpass.yaml     |  93 +++++++++++-
 drivers/mfd/exynos-lpass.c                         | 163 ++++++++++++++++-----
 2 files changed, 214 insertions(+), 42 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-mfd-exynos-lpass-exynos7420-76a3c0d303cf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

