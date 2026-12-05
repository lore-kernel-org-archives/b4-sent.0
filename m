From: Ricardo Pardini <ricardo@pardini.net>
Subject: [PATCH v3 0/2] arm64: dts: rockchip: Add Seeed Studio reComputer
 RK3576 Dev Kit
Date: Sat, 05 Dec 2026 18:44:39 +0100
Message-Id: <20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIdNFGsC/32NQQ6CMBBFr0K6tqYtUNSV9zAuoJ3KSATSlkZDu
 LstbHShyWxe8ue9mTiwCI6csplYCOhw6CPku4yotu5vQFFHJoIJybnIqe3yspLUghoe4+TBUg2
 hQ09lKY0yquGs5CS+jxYMPlf15bqxm5o7KJ98adGi84N9re3A027LCMZ/ZwKnjNZGH0xz1JUu9
 HmsrcYe9z14kkJBfKqKPyoRVboo4h0VZwy+VcuyvAFXbmpDHwEAAA==
X-Change-ID: 20261123-rk3576-recomputer-devkit-656fcfcb1051
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Zhangqun Ming <north_sea@qq.com>, Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3153; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=RTIX27sav1QJ1MMb1oiBiuacgJho6+Ut00jAegNILnk=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFE2TYfBzW5q8rSzc1JjMyLkyRHOf5yLCTI1HY
 +/OqTe43RCJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxRNkwAKCRA7Xj/jnsft
 6TtsB/0dL74GBSLngcnWuXqBnHtzWCtH4jQWIMHJ5Lge4X+8nyKkyujSubeu/k/KivKSN8pnMVc
 ByNIZ2sINuT0tuXUJx0SDjeBsIf08mIPhEPcfckQCN3QByw+eKmDG+TVbKBEvKLwMutrJMHvIUj
 8u3XxoqQ0wQ0VHi7k8sLvdgm+2l0RL20Ye1PJAE9Jy/ZnS1DQNAX01KZjjKOFi8M7v32l5WZUtU
 DdecyXOfsSj4UF+6xBtXmZwHBslKTMsLFg+GXOYKMThUJ8pbQIdIfkWxQ4eM+6srgDovu8Xv4db
 pgcgxEMWIzglXAmYM3Uz2WeJOUTSoP3RozUk71N4XVQl5hZP
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Seeed Studio reComputer RK3576 Dev Kit is a single board computer
built around the Rockchip RK3576.

The DT follows Seeed's public schematic [1].

The USB-C CC controller is an Awinic AW35615, a FUSB302-compatible part,
described as fcs,fusb302 (as in the vendor DT). The port is source only.
The USB-C port uses the same graph as the RK3576 EVB1: usbdp_phy with
mode-switch/orientation-switch, DP0 on VP1. DP alt mode was tested with
an Apple USB-C to HDMI adapter in both orientations, including hot
flips, with USB 3.0 on the adapter at the same time, and together with
HDMI. That needs Sebastian's pending dwc3 glue [2], usbdp part3 [3] and
dw-dp [4] series.

scripts/dtc/dt-check-style --mode=strict reports only the usual Rockchip
exceptions.

Tested on the board: boot from NVMe through U-Boot in SPI NOR, both
Gigabit Ethernet ports, HDMI with audio, USB 3.0 and USB 2.0 Type-A,
USB 3.0 on the Type-C port in both orientations, DP alt mode as above,
microSD, headphone audio with jack detection, RTC, EEPROM, keys, LEDs,
GPU (Panfrost) and the 40-pin header I2C.

The series is based on linux-next (next-20261130) for pd_gpu.

Cleanups, ordering and naming were done with Claude's help, based on
review feedback on recent series.

[1] https://files.seeedstudio.com/wiki/reComputer_RK/Documents/recomputer_rk3576/RECOMPUTER%20RK3576_V1.0_SCH_2026.pdf
[2] https://lore.kernel.org/all/20261114-b4-rockchip-dwc3-rockchip-glue-v19-0-b79fb5f4b42a@collabora.com/
[3] https://lore.kernel.org/all/20261119-b4-rockchip-usbdp-cleanup-part3-v18-0-fb325e336494@collabora.com/
[4] https://lore.kernel.org/all/20261114-synopsys-dw-dp-improvements-v12-0-d42d3dc5bdd4@collabora.com/

Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
Changes in v3:
- Drop the &tsadc override, rk3576.dtsi already enables it (Sashiko)
- Rename the es8311-sound node to the generic "sound" (Sashiko)
- Set PDO_FIXED_DATA_SWAP in the USB-C source PDO, since the port is
  dual data-role (Sashiko)
- ES8311: drop the fixed 12.288 MHz MCLK (system-clock-frequency and
  assigned-clock-rates), so the card is no longer locked to 48 kHz;
  tested 22.05/44.1/48/96 kHz on hw: (Sashiko)
- Link to v2: https://patch.msgid.link/20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net

Changes in v2:
- sdmmc: add cd-gpios for card detect, so hot-plug works while the
  controller is runtime suspended (Shawn Lin)
- Link to v1: https://patch.msgid.link/20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net

---
Ricardo Pardini (2):
      dt-bindings: arm: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit
      arm64: dts: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit

 .../devicetree/bindings/arm/rockchip.yaml          |    5 +
 arch/arm64/boot/dts/rockchip/Makefile              |    1 +
 .../boot/dts/rockchip/rk3576-recomputer-devkit.dts | 1175 ++++++++++++++++++++
 3 files changed, 1181 insertions(+)
---
base-commit: 253f86660c1f882fbf554db5eaa34bc5d66dc7e8
change-id: 20261123-rk3576-recomputer-devkit-656fcfcb1051

Best regards,
--  
Ricardo Pardini <ricardo@pardini.net>

