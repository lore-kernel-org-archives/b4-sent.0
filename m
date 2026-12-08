From: Ricardo Pardini <ricardo@pardini.net>
Subject: [PATCH v4 0/3] arm64: dts: rockchip: Add Mekotronics R58X-Pro
Date: Tue, 08 Dec 2026 16:46:15 +0100
Message-Id: <20261208-rk3588-mekotronics-r58x-pro-v4-0-47ef3654f8be@pardini.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEcmGGsC/33NzUrEMBSG4VsZsjaSXxtczX2Ii/TkxDkOJuWkl
 pGh9246CipClx98PO9VNGTCJh4PV8G4UKNa+nB3BwGnWF5QUupbGGUetNZB8tn6EOQbnuvMtRA
 0yT5c5MRVegc5RTemEJ3owsSY6XLTn56/dnsfXxHmjdweJ2pz5Y9bftHb77tk1G5p0VJJh4MCN
 QwwjO44RU5U6L7gLLbWYn5rdl8zXTPROqsg+xzCf83+aEb5fc12TQNmDSlr1Pavtq7rJ0PTmm1
 2AQAA
X-Change-ID: 20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Sebastian Reichel <sebastian.reichel@collabora.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4093; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=taJpr6sksaYU1wQBrvMY7bXbX1t1rlhb52ar5nwfUrU=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrGCZkJK9YtNKMSPQn2l/UWJ6cGyqyjXK8nWmFC
 i9cQ6vscKyJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxgmZAAKCRA7Xj/jnsft
 6SW+CACJ4g8uJ89m6I7rdGYiiYZ4BwS8PL/hm6/DUlvtxX/toEoofhtzS4c/I0bEOqiHg8c0qpj
 P6T8d4dfW25SFNv5K0uIYc7QKkVW68ALPoDUZ0QjqC960iAJ7pbdj/K2omOREY7jOFhJhdzhyzf
 /IF/U8X/pRgPO0XDGM5vYCWwhUOD7D7uvJYdN7R5K+2E0ccJLvuBeCisGlsxCUebuq/VrUWk59k
 MgBjRoKsZBKuk5mujIZ3mauPcjc/vt1qKsMQnROu1Ih8xqYr8aUpWOtmwcnELNc56NKZY94x48t
 /IEX9Nsz0hMH8zFtQSZYLqV5XeHkxZTgqppBC2ltkOnYtkxh
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Mekotronics R58X-Pro, an industrial
mini PC based on the Rockchip RK3588.

There is no public schematic; the DT is based on Armbian's and on the
vendor BSP DT.

dt-check-style --mode=strict is clean except where the existing
rockchip DTs differ (pinctrl-names first, no blank line before status)
and for names fixed by bindings.

GMAC0 gets RX CRC errors with rgmii-id under iperf3 load, so it uses
rgmii-rxid with tx_delay = <0x44>; GMAC1 uses rgmii-id.

The Type-C port is source only (the board is powered from a 12V barrel
jack). usbdp_phy0 has both orientation-switch and mode-switch, as
asked for in the cover letter of [2]. On its own, v7.4-rc4 brings up
USB 3.0 in either orientation at boot, but when the cable is re-plugged
the other way round, the SuperSpeed link does not come up until the
USBDP PHY is re-initialized. With Sebastian Reichel's pending DWC3 glue
[1] and USBDP [2] series applied, it works in both orientations on
hotplug. DP alt mode goes to dp0 (VP1) through usbdp_phy0. With [1],
[2] and the dw-dp series [3], an Apple USB-C to HDMI adapter gives
1080p60 in both orientations, with USB 3.0 on the adapter working too.

Tested on the board with v7.4-rc4: it boots from eMMC and NVMe, and
both GbE ports, USB 3.0 over Type-C, the HDMI and DP outputs, DP alt
mode, headphone audio, the RTC, WiFi/BT, the LEDs, the keys, the GPU
(Panfrost) and the NPU (Mesa Teflon) work.

I used Claude for cleanups, ordering and naming, according to recent
series lore.

[1] https://lore.kernel.org/all/20261114-b4-rockchip-dwc3-rockchip-glue-v19-0-b79fb5f4b42a@collabora.com/
[2] https://lore.kernel.org/all/20261119-b4-rockchip-usbdp-cleanup-part3-v18-0-fb325e336494@collabora.com/
[3] https://lore.kernel.org/all/20261114-synopsys-dw-dp-improvements-v12-0-d42d3dc5bdd4@collabora.com/
[4] https://lore.kernel.org/all/20261126-rockchip-usb-c-dp-altmode-v1-0-7991eb5bb426@collabora.com/

---
Changes in v4:
- Drop the pull-up on the volume dial GPIOs: the dial circuit drives
  both lines (low at rest, active-high pulses), so no pull is needed
  (Sashiko)
- Link to v3: https://patch.msgid.link/20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net

Changes in v3:
- Set the DP alt mode VDO to 0x1c46 instead of the vendor 0xffffffff,
  as done for the other Rockchip boards in [4]
- Rename the usbdp_phy0 DP output endpoint to usbdp_phy0_dp_out, to
  match the naming in [4]
- Set PDO_FIXED_DATA_SWAP in the USB-C source PDO: the port is
  source-only with a dual data role, so device mode needs a DR_Swap,
  which partners only accept with the Dual-Role Data bit set
- Route the headphone jack from LOUT2/ROUT2 instead of LOUT1/ROUT1:
  the board's only audio jack is wired to the codec's second output
- Re-tested DP alt mode and USB 3.0 on the adapter with the new VDO
- Link to v2: https://patch.msgid.link/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88@pardini.net

Changes in v2:
- Describe DP alt mode on the Type-C port (dp0 via usbdp_phy0)
- Keep the default USB3 PHY on usb_host1_xhci, so the USBDP PHY disables
  the unused U3 port (Sashiko)
- Pull down the BT host-wake pin, it is active high (Sashiko)
- Add pinctrl for the HDMI0 FRL enable GPIO (Sashiko)
- Link to v1: https://patch.msgid.link/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4@pardini.net

---
Ricardo Pardini (3):
      dt-bindings: vendor-prefixes: Add Mekotronics
      dt-bindings: arm: rockchip: Add Mekotronics R58X-Pro
      arm64: dts: rockchip: Add Mekotronics R58X-Pro

 .../devicetree/bindings/arm/rockchip.yaml          |    5 +
 .../devicetree/bindings/vendor-prefixes.yaml       |    2 +
 arch/arm64/boot/dts/rockchip/Makefile              |    1 +
 .../dts/rockchip/rk3588-mekotronics-r58x-pro.dts   | 1286 ++++++++++++++++++++
 4 files changed, 1294 insertions(+)
---
base-commit: 23c62304dde29abe92013d85910d03a77dada35d
change-id: 20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4

Best regards,
--  
Ricardo Pardini <ricardo@pardini.net>

