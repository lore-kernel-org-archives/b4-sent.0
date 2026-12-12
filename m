From: Joachim Eastwood <joachim.eastwood@gmail.com>
Subject: [PATCH v5 0/3] arm64: dts: rockchip: fix hdmi on
 rk3588-h96-max-v58
Date: Sat, 12 Dec 2026 15:24:57 +0100
Message-Id: <20261212-dw-hdmi-qp-bridge_attach-v5-0-7cd2428bc15c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33N3UrEMBCG4VtZcmxkkulPukfeh4hMkmkbsds1q
 VVZeu+mK2JZsIcfzDzvRSSOgZM4Hi4i8hxSGE95lHcH4Xo6dSyDz1to0JVSqpT+Q/Z+CPLtLG0
 MvuNnmiZyvSR0TYFUkEMU+f0cuQ2fV/rx6Wend/vCblq99aIPaRrj17U9q/XuN2P+z8xKgmSso
 dFgXd3iQzdQeL134yDWzKz/IA1qB9IZIgCHrBFMY24h3EL1DoQZAmO8J92UnttbqNhACnagIkN
 tZSyZ2lYItIWWZfkGaKxl260BAAA=
X-Change-ID: 20261115-dw-hdmi-qp-bridge_attach-a3c943a4ac33
To: Heiko Stuebner <heiko@sntech.de>, Linus Walleij <linusw@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Alexey Charkov <alchark@gmail.com>, 
 Viktor Oreshkin <imselfish@stek29.rocks>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, 
 Joachim Eastwood <joachim.eastwood@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797085526; l=3098;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=+9Y/52QCDU1W3nj9wPgKwFdhCmkK7p/xkKXZhfIFdVU=;
 b=yywzHmYclb+llIAFNwNnM/20KkcBGjuFMX3356z+wdRPPq2uxVtOqowqyE9oh25FOX8uIkCgf
 IrfVoT0hOkKCroKv3NE3zO9X6ZpW/s0mZoPuxSVplcnGlFtl70BpmZX
X-Developer-Key: i=joachim.eastwood@gmail.com; a=ed25519;
 pk=ZN/8xWtdYaSd5oEfloYSZ1a+/ri0n0VZqjlEeHlbXFU=
X-Endpoint-Received: by B4 Relay for joachim.eastwood@gmail.com/20260701 with auth_id=846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series is an attempt to fix the broken HDMI out on the H96
MAX V58 board. On this board the on-chip DDC controller doesn't manage
to read the EDID with the default pinctrl settings on the scl pin. The
root cause of this is not known.

It was noted in the original submission of H96 MAX V58 [1] that HDMI was
untested but was assumed to be working. This is not the case.

Patch 1: Document input-schmitt-disable property in rockchip,pinctrl.yaml
Patch 2: Fix HDMI by disable Schmitt trigger input on scl DDC bus to
         make EDID read work.
Patch 3: Enable HDMI sound on the board.

Tested on both an old Samsung TV and a more recent LG.

Also note that there is no schematics for H96 MAX V58 so it's not
possible to see where they screwed up the design. No other board in
mainline require this type of workaround.

Based on linux-rockchip v7.5-armsoc/dts64 branch.

[1]: https://lore.kernel.org/all/20250108-rk3588-h96-max-v58-v2-0-522301b905d6@gmail.com/

Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
Changes in v5:
- Explicitly disable Schmitt trigger (Sashiko)
  This is done to guard against boot loaders that may have turn it on.
- Add tested-by to patch 2 and 3 (Viktor)
  Note that I have kept Viktors tested-by on patch 2 even though the
  patch is changed since the end result is the same.
- Link to v4: https://patch.msgid.link/20261210-dw-hdmi-qp-bridge_attach-v4-0-f68ba87b630a@gmail.com

Changes in v4:
- Use label override on scl pin (Heiko and Sashiko)
- Turns out that pull-up is not what makes the DDC bus work. Just
  removing Schmitt trigger input makes it possible to read the EDID.
  There is obviously something wrong with the signal integrity on the
  DDC bus on this board.
- Link to v3: https://patch.msgid.link/20261207-dw-hdmi-qp-bridge_attach-v3-0-088dda295def@gmail.com

Changes in v3:
- Drop DRM patches since its possible to use dw-hdmi-qp internal i2c.
  Thanks to Viktor Oreshkin for figuring out this.
- Add patch to enable pull-ups on scl/sda.
- Link to v2: https://patch.msgid.link/20261201-dw-hdmi-qp-bridge_attach-v2-0-a00c3e230898@gmail.com

Changes in v2:
- Select DRM_DISPLAY_CONNECTOR in Kconfig to prevent a possible eternal
  probe defer (Sashiko).
- Rebased on drm misc next
- Link to v1: https://patch.msgid.link/20261118-dw-hdmi-qp-bridge_attach-v1-0-e370920bc7f3@gmail.com

---
Joachim Eastwood (3):
      dt-bindings: pinctrl: rockchip: Add input-schmitt-disable property
      arm64: dts: rockchip: fix hdmi ddc on rk3588-h96-max-v58
      arm64: dts: rockchip: enable hdmi sound on rk3588-h96-max-v58

 .../devicetree/bindings/pinctrl/rockchip,pinctrl.yaml       |  2 ++
 arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts         | 13 +++++++++++++
 arch/arm64/boot/dts/rockchip/rockchip-pinconf.dtsi          |  7 +++++++
 3 files changed, 22 insertions(+)
---
base-commit: 3130811628a9e030116ea98c9802da48f3a0ba19
change-id: 20261115-dw-hdmi-qp-bridge_attach-a3c943a4ac33

Best regards,
--  
Joachim Eastwood <joachim.eastwood@gmail.com>

