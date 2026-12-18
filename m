From: Haipeng Lin <jimmie.lin@gmail.com>
Subject: [PATCH 0/6] arm64: dts: mediatek: add MT6835 and Motorola Moto Pad
 2026 (sycamore)
Date: Fri, 18 Dec 2026 00:02:06 -0500
Message-Id: <20261218-b4-mt6835-minimal-v1-0-3020a777e8e6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBtQK4uuEi3MphpIC40IpLsnL
 d/i/wSRAlOEvkgQ6ObIh8+QZQF2M34l5DkblFBaKqlxqtFduqsadOzZmR3NbJtKtLK2VkPuzkA
 LP/9zGN/3A3dwN+xjAAAA
X-Change-ID: 20261216-b4-mt6835-minimal-adc530714cc6
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-watchdog@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797570141; l=4829;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=Mjjy1UMoT4eLkgXdUx27NavyVO5ivBHl4/s3IQ4JMy4=;
 b=CgzAE6WDDSOuj1bJfziUEef56vtjuUGE/7RBzooBObo+ZlboNIQSK6wgFq48qLUtMbWdBLPWN
 7dvMi4XQLm8CvZyMtQsb0L0ei8pUBuS+PhMcuojYuHgKg//O5WxU5mP
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series adds initial devicetree support for the MediaTek MT6835
(Dimensity 6300, also sold as MT8755 for tablets) SoC and the Motorola
Moto Pad (2026) (XT2575, "sycamore"), a rebranded Lenovo Idea Tab 11.

The SoC dtsi is currently scoped to the blocks supported by existing
mainline drivers:
- 6x Cortex-A55, 2x Cortex-A76
  Cache info is read from CCSIDR_EL1 (private per-core L2, shared L3)
  Two cpufreq-hw performance domains.
- PSCI core-off and cluster-off idle states.
  Deeper states involve proprietary SPM and are not included.
- gic-v3 with per-cluster ppi-partitions for the A55, A76 PMUs.
- Fixed 26 MHz oscillator and derived 13 MHz clock.
- Architected timer (firmware programs CNTFRQ_EL0 to 13 MHz), system
  timer (broadcast timer), and MediaTek TOPRGU watchdog.

The board DTS adds the memory node, which the bootloader updates at boot
with the detected DRAM layout.

The watchdog uses a standalone compatible rather than falling back to
mediatek,mt6589-wdt since the fallback implies MT6589's 12 TOPRGU reset
lines and the MT6835 reset layout is not known. MT6833 and MT6895 in
-next appear to have the same situation.

Patch 3 matches mediatek,mt6835-wdt in mtk_wdt without reset data. The
bootloader leaves this watchdog enabled with a 31 s timeout, so patch 5
has a runtime dependency on patch 2 and 3 to stay up past 31 s.

The pin controller series was sent separately [1] and has no dependency
with this series. This is a minimal series to start mainline support of
this SoC. Clocks, power domains, PMIC, UFS, USB, and display will 
follow in later series and run on a downstream bring-up tree [2].

Hardware addresses, interrupts, capacities, and idle latencies were
checked against MediaTek's downstream mt6835.dts [3] from Motorola's
GPL source release and verified on the tablet.

Bootloader notes:
Lenovo's build of MediaTek LK refuses to boot unless the DTB provides
certain nodes it expects (SCP, VCP, empty emicen/emimpu/emiisu nodes,
and /product_region). Because those do not describe mainline kernel
hardware, they are kept out of this series and merged at test time with
fdtoverlay [4], alongside a minimal placeholder dtbo overlay for LK's
dtbo partition (details in [5]).

Testing:
This tablet has no accessible UART and the minimal series has no USB or
display, so the series was tested headless with a small initramfs that
checks at 50 s uptime that:
- all 8 CPUs are online; 
- systimer is the broadcast timer;
- both clusters enter the PSCI idle states;
- cpufreq exposes both cluster policies;
- mtk-wdt is bound;
- both PMUs are registered;
- sysfs cache topology matches the DT.
Then it reboots the (originally Android) tablet into fastboot at 70 s
on pass, or later on failure. It was observed that the tablet rebooted
into fastboot at 70 s confirming all checks passed (and mtk-wdt was
correct or the watchdog set up by LK would have restarted the device at
~31 s).

Verified with dt_binding_check and `make CHECK_DTBS=y W=1` for
mediatek/mt6835-lenovo-sycamore.dtb.

LLM assisted with translating nodes and hardware characteristics from
the vendor device tree and debugging the various ways LK rejects the
DTB when booting mainline, and final on-device testing.

Thanks,

[1] https://lore.kernel.org/lkml/20261217-mt6835-pinctrl-v1-0-d20dbbb65f03@gmail.com
[2] https://github.com/jimmielin/linux/tree/xt2575-mainline
[3] https://github.com/MotorolaMobilityLLC/kernel-mtk/blob/MMI-W1WEOS36.48-22-3-3-4-9/arch/arm64/boot/dts/mediatek/mt6835.dts
[4] https://github.com/jimmielin/xt2575-mainline-linux/blob/main/dtbo/sycamore-lk.dtso
[5] https://github.com/jimmielin/xt2575-mainline-linux/blob/main/docs/booting.md

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
Haipeng Lin (6):
      dt-bindings: arm: mediatek: add Motorola Moto Pad 2026 (sycamore)
      dt-bindings: watchdog: mediatek,mtk-wdt: add MT6835
      watchdog: mediatek: add MT6835
      dt-bindings: timer: mediatek,timer: add MT6835 system timer
      arm64: dts: mediatek: add MT6835 SoC
      arm64: dts: mediatek: add Motorola Moto Pad 2026 (sycamore)

 .../devicetree/bindings/arm/mediatek.yaml          |   4 +
 .../devicetree/bindings/timer/mediatek,timer.yaml  |   1 +
 .../bindings/watchdog/mediatek,mtk-wdt.yaml        |   1 +
 arch/arm64/boot/dts/mediatek/Makefile              |   1 +
 .../boot/dts/mediatek/mt6835-lenovo-sycamore.dts   |  22 ++
 arch/arm64/boot/dts/mediatek/mt6835.dtsi           | 426 +++++++++++++++++++++
 drivers/watchdog/mtk_wdt.c                         |   1 +
 7 files changed, 456 insertions(+)
---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261216-b4-mt6835-minimal-adc530714cc6

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

