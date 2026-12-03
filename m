From: Ivan Pfarher <ipfarher@gmail.com>
Subject: [PATCH v2 0/4] ARM: dts: allwinner: orangepi-zero-plus2: Fix
 Bluetooth and USB gadget
Date: Thu, 03 Dec 2026 10:04:14 +0100
Message-Id: <20261203-orangepi-zero-plus2-fixes-v2-0-286df6b782f4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAI4wEWsC/42NQQ6CMBBFr0Jm7Zh2EsS68h6EBZYpTAKUtNqoh
 LtbOIHL93/e/ytEDsIRbsUKgZNE8XMGOhVgh3buGaXLDKToojUp9GFPF8EvB4/L+IqETt4c0VD
 Hylj9KF0J2V8CH0XW6ybzIPHpw+e4SnpP/1lNGhWy7SpD+mocVfd+amU8Wz9Bs23bD4UL5ijCA
 AAA
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Ivan Pfarher <ipfarher@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796288655; l=3336;
 i=ipfarher@gmail.com; s=20261120; h=from:subject:message-id;
 bh=wumvV2luISlz5eoEWMGoiXYv4NYPyJuNDFKlhQFX8wc=;
 b=SRUcZayJ2GWgR2Zdw5ueSHC6PqPT6dZ/EYY4oj1FM2p7syrl35zSD4nOBVPz5xH+6JXDwEtUu
 fwGGaHj6ix0AzFlVqHAEQUV+cmbBjT50nk6yPn9m91J2PtSQ119Fmgy
X-Developer-Key: i=ipfarher@gmail.com; a=ed25519;
 pk=3DMYyz/xl+KRAx2TNGJpheG+5QUm7lqHhKXFqVu2TmY=
X-Endpoint-Received: by B4 Relay for ipfarher@gmail.com/20261120 with auth_id=1582
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Orange Pi Zero Plus2, neither the Bluetooth part of the AP6212
module nor the micro USB port in peripheral mode work with the current
device trees. The board exists with an H3 and with an H5; it is the same
board, only the SoC differs. The H5 fixes from v1 have been applied
(bfa27cff7430, 4fb04f870eb6 in sunxi/dt-for-7.5). This series does the
same for the H3 version, moves the common parts to a shared dtsi and
then adds Bluetooth there:

1.   H3: the AP6212 needs the RTC 32.768 kHz clock (osc32k-out) as LPO.
     It is not referenced, so it gets disabled as unused, and the BT ROM
     then answers nothing but HCI_Reset.
2.   H3: EHCI0/OHCI0 share USB PHY 0 with the MUSB controller; when they
     register, the USB core switches the PHY to host mode, so the
     peripheral-only micro USB port never enumerates as a gadget.
3.   Move the common parts to sunxi-orangepi-zero-plus2.dtsi. No
     functional change.
4.   Describe the Bluetooth controller on UART1 (BT_RST_N on PA10,
     BT_WAKE on PA20, BT_HOST_WAKE on PL2), so hci_bcm can power it,
     load its firmware and use it at 1.5 Mbaud.

Testing: the H5 version was tested running Linux 6.6.160 with the same
DT content: Bluetooth comes up with firmware loaded, runtime-suspends
when idle and wakes up for scans, and the g_cdc gadget enumerates on a
PC. The H3 version was not tested on hardware. Against sunxi/dt-for-7.5
the series is build-tested only: dtc gives no warnings and dt-validate
reports nothing for both DTBs.

The issues were found and the patches drafted with the help of an AI
coding assistant (Claude by Anthropic), which also ran the diagnostics
on the board (raw HCI commands over the UART, GPIO and clock
experiments, USB PHY state). I reviewed and tested the changes.

Changes in v2:
- Rebased on sunxi/dt-for-7.5; dropped the H5 LPO and USB fixes, which
  were applied from v1.
- Describe the BT_WAKE (PA20) and BT_HOST_WAKE (PL2) lines from the
  schematic, as suggested in review; tested runtime suspend and
  wake-up on the board.
- The H3 and H5 versions are the same board, as pointed out in review:
  add the LPO and USB fixes for the H3 version too (patches 1-2), move
  the common parts to a shared dtsi (patch 3), and add Bluetooth there
  (patch 4) instead of to the H5 file.
- Drop the MMC aliases patch: sunxi does not use MMC aliases; root
  devices should be given by UUID or PARTUUID.
- Link to v1: https://lore.kernel.org/r/20261120-orangepi-zero-plus2-fixes-v1-0-ecd792189f27@gmail.com

---
Ivan Pfarher (4):
      ARM: dts: allwinner: orangepi-zero-plus2: Add LPO clock for AP6212
      ARM: dts: allwinner: orangepi-zero-plus2: Fix USB peripheral mode
      ARM: dts: allwinner: orangepi-zero-plus2: Share common board parts
      ARM: dts: allwinner: orangepi-zero-plus2: Add AP6212 Bluetooth

 .../dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts | 127 +-----------------
 .../dts/allwinner/sunxi-orangepi-zero-plus2.dtsi   | 147 +++++++++++++++++++++
 .../allwinner/sun50i-h5-orangepi-zero-plus2.dts    | 125 +-----------------
 3 files changed, 149 insertions(+), 250 deletions(-)
---
base-commit: 7b78b5603bb6fa10848aa607d4298c7558765b1f
change-id: 20261120-orangepi-zero-plus2-fixes-92de09c1b5f5

Best regards,
-- 
Ivan Pfarher <ipfarher@gmail.com>

