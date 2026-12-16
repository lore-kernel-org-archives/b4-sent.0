From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v2 0/4] clk: mediatek: Add MT6983
Date: Thu, 17 Dec 2026 01:05:16 +0530
Message-Id: <20261217-aries-clk-v2-0-812507bed2a1@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NOQ7CMBQFrxL9mo+8QCKocg+Uwis2S4zsEBFFv
 jt2aCnnaTRvhWSiNwnOzQrRzD75MBZguwaUE+PVoNeFgRHWUkY5iqqjetxRU9npY5lba6H4r2i
 s/2yty/Dj9JY3o6YaqIbzaQpx2c5mWr1/3ZkiQXIgkgtx4pZ0/SJcCHsVnjDknL+OgusztAAAA
 A==
X-Change-ID: 20261213-aries-clk-d1b7d52616ff
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, Eugen Hristev <ehristev@kernel.org>, 
 Chun-Jie Chen <chun-jie.chen@mediatek.com>
Cc: devicetree@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, phone-devel@vger.kernel.org, 
 Roman Vivchar <rva333@protonmail.com>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797449716; l=5681;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=EUqwUHFKqPCb7Q7BO3poe6zLy2+nLc01Q38+D4yE/U8=;
 b=WL1tNKsB90Z1rCY1wPI9+S766lt2Hb2hY6KUUJlcYrqHh2krPyvMAwiiERGiFkD/Jv9TmLWB+
 6jNuMdnDkOtAktvnGFu03AcpLE4ne719nHqi02/f/mJx5hZztRDxkKh
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the clock controllers of the MediaTek MT6983 (Dimensity 9000): the
PLLs, topckgen, VLP and infra/peri gates, then the I2C, UFS and audio
controllers, and the display, camera and video codec subsystems.

The display gates are registered on a platform device created by
mtk-mmsys; MT6983 support for mtk-mmsys comes with the display series.

Tested on the OnePlus Pad (next-20261211 with the rest of the MT6983
support), without clk_ignore_unused: display, touch, Wi-Fi, speaker
playback and microphone capture, SCP sensors, USB gadget, UFS root and
s2idle suspend/resume.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v2:
- Rebased on clk-next.
- One dt-bindings header per clock controller, plus reset headers for
  infracfg_ao and the ufscfg blocks (Roman).
- No CLK_IS_CRITICAL left (Roman). As on MT8196, the bus muxes and the
  muxes of firmware-run blocks (SSPM, SCP, MCUPM, SPMI/PMIF, secure
  world) are registered without their gate, and so is dvfsrc_sel until
  mtk-dvfsrc supports MT6983. mminfra_sel is a normal mux gate, held by
  the MM_INFRA power domain. The display APB and SMI gates are no longer
  critical either.
- mcu_acp_sel, peri_hf_fmem_sel and ap2conn_host_sel are registered
  without their gate too: booting without clk_ignore_unused showed that
  the SoC hangs, or the connectivity bus protection times out, when
  they are turned off.
- Don't register the infracfg_ao gates used only by the secure world
  and the memory subsystem, perao_iic and perao_ssusb_pclk (Roman).
- Don't register mpll; imgpll is no longer PLL_AO; explain why mainpll,
  univpll and mmpll stay on (Roman).
- Drop the PCIe gates, whose parent is not known (Roman).
- Register the 260 MHz ulposc oscillator in topckgen (Roman).
- Drop the _ck/_rg suffixes: apll12_divN, tl_p1_sel (Roman).
- Share identical parent arrays (Roman).
- Vendor kernel reference as a Link: tag instead of driver comments;
  fix the DVFSRC and "(arch timer)" comments (Roman).
- Drop <linux/mod_devicetable.h> (Uwe).
- The dividers of the shared PLLs, the MSDC muxes and the GPU reference
  muxes no longer propagate rate changes to their parents; the display
  DSI, DP and 26 MHz gates have their real parents (Sashiko).
- One schema, mediatek,mt6983-clock.yaml, for the camsys, vdecsys and
  vencsys blocks, with an example (Sashiko).
- ufscfg: the Kconfig entry says it is a reset driver, and the binding
  commit says why the gates have no indices (Sashiko).
- audsys: populate the child AFE through populate_children (Sashiko).
- vdecsys depends on PM_GENERIC_DOMAINS (Sashiko).
- vlpckgen: serialise the VLP mux updates with a lock, as topckgen does.
- Do not propagate rate changes to tvdpll (DisplayPort) and apll1 (audio)
  from the muxes other than dp_sel and the audio muxes.
- Say why the hardware-voted image, IPE, camera and CCU muxes have no
  gate, and why the vdecsys notifier is registered before the clocks.
- Link to v1: https://patch.msgid.link/20261213-aries-clk-v1-0-040b3aa93f07@yahoo.com

---
Venkat Yadlapati (4):
      dt-bindings: clock: mediatek: Add MT6983 clock controllers
      clk: mediatek: Add MT6983 basic clock support
      clk: mediatek: Add MT6983 I2C, UFS and audio clock controllers
      clk: mediatek: Add MT6983 multimedia clock controllers

 .../bindings/arm/mediatek/mediatek,audsys.yaml     |    1 +
 .../bindings/clock/mediatek,mt6983-clock.yaml      |   51 +
 .../bindings/clock/mediatek,mt8186-clock.yaml      |    7 +
 .../bindings/clock/mediatek,mt8186-sys-clock.yaml  |    5 +
 drivers/clk/mediatek/Kconfig                       |   84 ++
 drivers/clk/mediatek/Makefile                      |   10 +
 drivers/clk/mediatek/clk-mt6983-apmixedsys.c       |  127 +++
 drivers/clk/mediatek/clk-mt6983-aud.c              |  107 ++
 drivers/clk/mediatek/clk-mt6983-cam.c              |   61 ++
 drivers/clk/mediatek/clk-mt6983-disp.c             |  167 +++
 drivers/clk/mediatek/clk-mt6983-imp_iic_wrap.c     |   82 ++
 drivers/clk/mediatek/clk-mt6983-infra_ao.c         |  136 +++
 drivers/clk/mediatek/clk-mt6983-peri_ao.c          |  136 +++
 drivers/clk/mediatek/clk-mt6983-topckgen.c         | 1071 ++++++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-ufs.c              |   70 ++
 drivers/clk/mediatek/clk-mt6983-vdec.c             |  157 +++
 drivers/clk/mediatek/clk-mt6983-venc.c             |   74 ++
 drivers/clk/mediatek/clk-mt6983-vlpckgen.c         |  198 ++++
 .../dt-bindings/clock/mediatek,mt6983-apmixedsys.h |   19 +
 include/dt-bindings/clock/mediatek,mt6983-audsys.h |   49 +
 include/dt-bindings/clock/mediatek,mt6983-camsys.h |   22 +
 .../dt-bindings/clock/mediatek,mt6983-dispsys.h    |  109 ++
 .../clock/mediatek,mt6983-imp-iic-wrap.h           |   29 +
 .../clock/mediatek,mt6983-infracfg-ao.h            |   33 +
 .../dt-bindings/clock/mediatek,mt6983-pericfg-ao.h |   61 ++
 .../dt-bindings/clock/mediatek,mt6983-topckgen.h   |  186 ++++
 .../dt-bindings/clock/mediatek,mt6983-vdecsys.h    |   17 +
 .../dt-bindings/clock/mediatek,mt6983-vencsys.h    |   17 +
 .../dt-bindings/clock/mediatek,mt6983-vlpckgen.h   |   26 +
 .../reset/mediatek,mt6983-infracfg-ao.h            |   12 +
 include/dt-bindings/reset/mediatek,mt6983-ufscfg.h |   16 +
 31 files changed, 3140 insertions(+)
---
base-commit: b8fd42bc9aa0277d658e13ec485df7eabf04772e
change-id: 20261213-aries-clk-d1b7d52616ff

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

