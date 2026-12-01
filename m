From: Ricardo Pardini <ricardo@pardini.net>
Subject: [PATCH 0/2] arm64: dts: rockchip: Add Seeed Studio reComputer
 RK3576 Dev Kit
Date: Tue, 01 Dec 2026 14:18:53 +0100
Message-Id: <20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAD3JDmsC/yXMwQqDMAyA4VeRnBcwlXbgq4wdZky3KFNJqwjiu
 6/bjt/h/w9IYioJ2uoAk02TzlMBXSrg12N6CmpfDK52gcg1aGPjrwFNeH4vaxbDXrZRMwYfIkf
 uqPYEJV9Mou6/9e3+d1q7QTh/f3CeH8whbCt8AAAA
X-Change-ID: 20261123-rk3576-recomputer-devkit-656fcfcb1051
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Zhangqun Ming <north_sea@qq.com>, Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2369; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=zUWG5HF3/wqivUFE19YlFwjxcBIOElSfyCp5ovoVRXg=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrDslmFsYiOWJKD3gEQBhGu+/48Kvi7/cukzFHA
 SP+96udu+SJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaw7JZgAKCRA7Xj/jnsft
 6bDWB/92gwf5NnUlRRcRsoWd45ZJr9fUgJa/cslw/ZaDItSeKLidKEKuW6tEIUBnM62W3Gs011C
 v+R2NXD2XNA41BVcDimKsdGo7Ne20TFPEchlDGSA1SWkA1WbeO9LWQBBBbSsBIax1Fdbk4u8wFb
 QPlWdGjoEqSO9DXxa2UIi+MCSDiu6Kje+byz/3Ept+uK/vSl7vuFkB9Gna8NAEaK9qUDhtA5Dwc
 v2vc1cJDzaY63/SJMLSKJMslCaBBst7dNU5nfItfY++3yz3dLrqEclvvNGmLC3UZmw3fEy5F7ha
 rUp2RqY7BEMrt+0aA3bajMIiWT7DmnhxwdZmT2aqpnMxlIWv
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
Ricardo Pardini (2):
      dt-bindings: arm: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit
      arm64: dts: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit

 .../devicetree/bindings/arm/rockchip.yaml          |    5 +
 arch/arm64/boot/dts/rockchip/Makefile              |    1 +
 .../boot/dts/rockchip/rk3576-recomputer-devkit.dts | 1180 ++++++++++++++++++++
 3 files changed, 1186 insertions(+)
---
base-commit: 253f86660c1f882fbf554db5eaa34bc5d66dc7e8
change-id: 20261123-rk3576-recomputer-devkit-656fcfcb1051

Best regards,
--  
Ricardo Pardini <ricardo@pardini.net>

