From: Rajan Yadav <rajanyadav0307@gmail.com>
Subject: [PATCH v4 0/4] arm64: dts: allwinner: Add KickPi K5C
Date: Sun, 13 Dec 2026 15:44:25 -0600
Message-Id: <20261213-k5c-dt-v1-v4-0-9405dbdd8940@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALkRH2sC/23NTQ6CMBAF4KuQrq3pH21x5T2MC5gWqAoYikRDu
 LstLmyMyWxe8r43C/J2dNajQ7ag0c7Ou6EPQewyBG3ZNxY7EzJihElKGcHXHLCZ8Ewx18rKvNS
 CgkChfx9t7Z7b1un8yf5RXSxMcSA2WuenYXxtz2Yae/92wxFsCqmpqaWqgBybrnS3PQwdirszS
 6VOJQvSlsCkUEQUYH4l/0pGVCp5lJTzGpSiSuhUruv6Bj2TRnMoAQAA
X-Change-ID: 20261120-k5c-dt-v1-387e65a841c4
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Maxime Ripard <mripard@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-sunxi@lists.linux.dev, 
 Andre Przywara <andre.przywara@arm.com>, 
 Paul Kocialkowski <paulk@sys-base.io>, 
 Rajan Yadav <rajanyadav0307@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797198265; l=3117;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=ugaW/zxHHgsjHDWziuWC5nNpK0Fg1f74ML1u0QyoHDo=;
 b=RQZbdFzVzoKCg70k8QAXjlVpNhl297bhzQwrdQKNH8kWeisi04YGs7d8gWHEX9CwW9zERi29O
 q57MRT/HnMpBXIu/dvBHbXcvnE/Y88HtDeitbpwSo3hjQZ1jX+P3KSo
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The KickPi K5C is an SBC based on Allwinner A133 SoC.
4 patches add:
- KickPi vendor prefix
- board compatible
- I2C3 pin group on PH12/PH13 (for RTC)
- board device tree

Testing (KickPi K5C, PCB V1.3):
The v4 DTB was tested with:
2 cold boots; eMMC, SD, USB hub, LED
and cpufreq work, no errors. Kernel now
switches off the unused DCDC6.
30 warm reboots, 3 cold boots, soaks of 1 hour and 3 hours
under full load with no errors (with the v1 DTB).
dtbs_check with W=1 adds no warning;
dt_binding_check and checkpatch are clean.

---
Changes in v4:
- 1/4, 2/4, 3/4: no change
- 4/4: dropped redundant DCDC6 node,
  comment kept (Jernej)
- Link to v3: https://patch.msgid.link/20261207-k5c-dt-v1-v3-0-e133fc771748@gmail.com

Anthropic's Claude Code (Opus 5.5) dropped DCDC6 node,
re-ran dtbs_check, a W=1 build and checkpatch.
I reviewed the code line by line, ensuring correctness
and purpose of change. I tested it on my K5C board.

Changes in v3:
- 1/4, 2/4: added Rob's Reviewed-by
- 3/4: no changes
- 4/4: empty lines before status were removed (Andre);
  added Andre's Reviewed-by;
  ALDO3 comment dropped;
  PL supply shown as comment in &r_pio (Andre)
- based on v7.4-rc1
- Link to v2: https://patch.msgid.link/20261128-k5c-dt-v1-v2-0-eac2647049cd@gmail.com

Anthropic's Claude Code (Opus 5.5) rebased the series onto v7.4-rc1,
removed the empty lines, ALDO3 comment moved into &r_pio,
re-ran dtbs_check, a W=1 build and checkpatch.
I reviewed the code line by line, ensuring correctness
and purpose of change. I tested it on my K5C board.

Changes in v2:
- rebased on next-20261127 (v1 failed to apply for the DT bot)
- AI notes moved below --- (Krzysztof)
- commit messages rewritten
- 1/4: subject shortened, trademark sentence dropped
- 3/4: added Andre's Reviewed-by
- 4/4: dropped the AXP707/AXP803 paragraph;
  Ethernet note now says the schematic shows an RTL8211F
  and the board has a Maxio PHY (Andre); DTS unchanged.
- Link to v1: https://patch.msgid.link/20261120-k5c-dt-v1-v1-0-d9681df67bc0@gmail.com

Anthropic's Claude Code (Opus 5.5) drafted v1 patches and their messages.
For v2, I wrote all messages. The AI tool helped rebase the series
and ran the checks.
I reviewed the code line by line, ensuring correctness and purpose
of change. I tested it on my K5C board.

---
Rajan Yadav (4):
      dt-bindings: vendor-prefixes: Add KickPi
      dt-bindings: arm: sunxi: Add KickPi K5C
      arm64: dts: allwinner: a100: Add I2C3 pins on PH12/PH13
      arm64: dts: allwinner: a133: Add KickPi K5C

 Documentation/devicetree/bindings/arm/sunxi.yaml   |   5 +
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 arch/arm64/boot/dts/allwinner/Makefile             |   1 +
 arch/arm64/boot/dts/allwinner/sun50i-a100.dtsi     |   6 +
 .../boot/dts/allwinner/sun50i-a133-kickpi-k5c.dts  | 223 +++++++++++++++++++++
 5 files changed, 237 insertions(+)
---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261120-k5c-dt-v1-387e65a841c4

Best regards,
--  
Rajan Yadav <rajanyadav0307@gmail.com>

