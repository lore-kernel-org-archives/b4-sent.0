From: Ricardo Pardini <ricardo@pardini.net>
Subject: [PATCH v2 0/4] arm64: dts: rockchip: Add Mixtile Blade 3
Date: Tue, 08 Dec 2026 16:47:49 +0100
Message-Id: <20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKUmGGsC/3WNyw6CMBBFf4V0bU0fgIMr/8OwoGWQUSykrQRD+
 Hd5rF2e5N5zZhbQEwZ2TWbmcaRAvVtBnRJm28o9kFO9MlNC5VIq4P6lMwD+pilSh9x0VY2aQyp
 Aa9sYMJat38FjQ9PuvZcHh495oo2bbFu0FGLvv3t4lNvuaCiR/2mMkgueFpjhRTe6yOE2VL4mR
 2eHkZXLsvwAguE1Fc4AAAA=
X-Change-ID: 20261128-rk3588-mixtile-blade3-840833cfb8bc
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ricardo Pardini <ricardo@pardini.net>, 
 Kevin Zhuang <kevin.zhuang@focalcrest.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4163; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=YvHp3zlZs64jpADez99fPoBk9wvkBfOrPsofPXfCIak=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrGCan3UzcPjytt5rBd7aWJY25PyxU/XMyYeC5+
 dY2B1er4y+JATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxgmpwAKCRA7Xj/jnsft
 6W5DCACsfZ7s37Xr+j0EBdcJhSdgpWrIBecnezIH4C3Ey6WMKRR7QYSMqY9og4tEGBPhBWpVuPi
 piS9mEwODrBQSAjBRu+yLaXPZrf0k9E6TNt6z1Oax8I/RludPFlLTzS29E9GxBKQordcmNqcpPI
 tAKr1D7z8vfWuo9ARIHAR6ynil7Qw+B3asfaYGv4DoCBXHx+iU/mWUrGOVJv7wGXd1FEByiIA9J
 vW/RGI4kAULrVsktNTwrwyJUpdFbm2oefSdWjDrSqt4YPuZ9YH9qI8qxb76zM42qZpsZxWYrydi
 l1LgxNfLn/zbp9cFM3tPplF0V9ysqdz3mhT2lrIGhWcuRrrf
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Mixtile Blade 3, a single board
computer based on the Rockchip RK3588. It's notable as it has
two FUSB302, and a U.2 edge connector that, with a breakout board,
allows for PCIe endpoint mode.

The DT was Co-developed-by Kevin Zhuang (Focalcrest/Mixtile) and was
checked against the public schematic [1].

dt-check-style --mode=strict is clean except where the existing
rockchip DTs differ (pinctrl-names first, no blank line before status,
RK860x and RK806 regulator ordering).

The two RTL8125B NICs sit behind an ASM1182e PCIe switch on pcie2x1l0.
The switch ports and the NICs are described as done in [2].

vcc3v3_minipcie is always-on and boot-on, as a mini-PCIe Wi-Fi card
(AX200) fails to link without it; mSATA (sata2) needs it too.

The microSD slot uses broken-cd (polling) and no cd-gpios. The
socket's card detect is a separate mechanical spring contact, and it's
unreliable. The SDMMC_DET_L wiring itself is fine (GPIO0_A4, external
100K pull-up, [1] page 24).

USB-C1 is the board's power input (USB PD; 12V can also come in
through the U.2 connector), so it is sink only. USB-C0 is dual role.
Both ports have DP alt mode: dp0 goes to USB-C0 through usbdp_phy0 and
dp1 to USB-C1 through usbdp_phy1, with the same graph as in [3]. With
Sebastian Reichel's pending DWC3 glue [4], USBDP [5] and dw-dp [6]
series, an Apple USB-C to HDMI adapter on USB-C0 gives 1080p60 in both
orientations, with USB 3.0 on the adapter working too. A USB-C dock
with PD pass-through on USB-C1 powers the board and gives 1080p60 and
USB 3.0.

Tested on the board with v7.4-rc5: it boots from NVMe (on a U.2 to M.2
adapter) and eMMC, and both 2.5GbE ports, USB 3.0 and DP alt mode on
both Type-C ports, HDMI output with audio, the fan, the GPU (Panfrost)
and the NPU (Mesa Teflon) work.

Patch 4 adds an overlay for a board-to-board PCIe link through the U.2
breakout board, with one board in endpoint mode (tested Gen3 x2 with
pci-epf-test). It sets vpcie3v3-supply on pcie-ep, which the endpoint
binding accepts since Rob's [7], so the series is now based on
linux-next (next-20261207).

Cleanups, ordering and naming were done with Claude's help, based on
review feedback on recent series.

[1] https://damwold5pt25n.cloudfront.net/blade3/file/Schematic_Blade_3_v1.2.0.pdf
[2] https://lore.kernel.org/all/20261109-rk3588-dts-rtl-eth-describe-dt-alias-v6-0-91f1efefba0b@pardini.net/
[3] https://lore.kernel.org/all/20261126-rockchip-usb-c-dp-altmode-v1-0-7991eb5bb426@collabora.com/
[4] https://lore.kernel.org/all/20261114-b4-rockchip-dwc3-rockchip-glue-v19-0-b79fb5f4b42a@collabora.com/
[5] https://lore.kernel.org/all/20261119-b4-rockchip-usbdp-cleanup-part3-v18-0-fb325e336494@collabora.com/
[6] https://lore.kernel.org/all/20261114-synopsys-dw-dp-improvements-v12-0-d42d3dc5bdd4@collabora.com/
[7] https://lore.kernel.org/all/20261109184948.477095-1-robh@kernel.org/

---
Changes in v2:
- Patch 3: drop mmc-hs200-1_8v from &sdhci, it is redundant (Shawn Lin)
- Patch 3: start the pcie2x1l0 root port's bus-range at its secondary
  bus, 0x21 (Sashiko)
- Rebase onto next-20261207, which has the endpoint binding fix [7], so
  CHECK_DTBS is clean for the overlay too
- Link to v1: https://patch.msgid.link/20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net

---
Ricardo Pardini (4):
      dt-bindings: vendor-prefixes: Add Mixtile
      dt-bindings: arm: rockchip: Add Mixtile Blade 3
      arm64: dts: rockchip: Add Mixtile Blade 3
      arm64: dts: rockchip: Add Mixtile Blade 3 U.2 PCIe endpoint overlay

 .../devicetree/bindings/arm/rockchip.yaml          |    5 +
 .../devicetree/bindings/vendor-prefixes.yaml       |    2 +
 arch/arm64/boot/dts/rockchip/Makefile              |    6 +
 .../rockchip/rk3588-mixtile-blade3-u2-pcie-ep.dtso |   56 +
 .../boot/dts/rockchip/rk3588-mixtile-blade3.dts    | 1318 ++++++++++++++++++++
 5 files changed, 1387 insertions(+)
---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261128-rk3588-mixtile-blade3-840833cfb8bc

Best regards,
--  
Ricardo Pardini <ricardo@pardini.net>

