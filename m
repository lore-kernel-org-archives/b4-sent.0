From: Joachim Eastwood <joachim.eastwood@gmail.com>
Subject: [PATCH v3 0/2] arm64: dts: rockchip: fix hdmi on
 rk3588-h96-max-v58
Date: Mon, 07 Dec 2026 22:57:14 +0100
Message-Id: <20261207-dw-hdmi-qp-bridge_attach-v3-0-088dda295def@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CMBBFf8V0bU3bQQFX/ocxprQDjJGHLaKG8
 O9SjNGNLk9y7zkD8+gIPdsuBuawJ09NPQEsF8yUui6Qk52YKaE2Uso1tzde2or4peWZI1vgUXe
 dNiXXYNIIdKQNAJvurcOc7rN6f3ixv2YnNF3whUVJvmvcY273MuzemeR3ppdccIRYpEpkJs5hV
 1SazivTVCxkevURKSH/iNQk0kIYQAUiSZNv0TiOT4BE3j8bAQAA
X-Change-ID: 20261115-dw-hdmi-qp-bridge_attach-a3c943a4ac33
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Alexey Charkov <alchark@gmail.com>, 
 Viktor Oreshkin <imselfish@stek29.rocks>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, 
 Joachim Eastwood <joachim.eastwood@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796680676; l=1955;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=L/p1sDIsOuTI/+MR82kdteTa2udLkWE2Urfy5SBlmYM=;
 b=M9zB8HIDupZfpmhEchOUXP2byzn8nRaI6dpZgJ7J4J3cdIb7jrTmZqazVe4mhY4Q7Et4MYAQl
 3ADmXBLI6g5AgDgeUsQgljhaE7mitZbeUs2KbeB15GEj8o4wdX77PIl
X-Developer-Key: i=joachim.eastwood@gmail.com; a=ed25519;
 pk=ZN/8xWtdYaSd5oEfloYSZ1a+/ri0n0VZqjlEeHlbXFU=
X-Endpoint-Received: by B4 Relay for joachim.eastwood@gmail.com/20260701 with auth_id=846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series is an attempt to fix the broken HDMI out on the H96
MAX V58 board. On this board the on-chip DDC controller doesn't manage
to read the EDID with the default pinctrl settings on scl/sda pins. The
root cause of this is not known.

It was noted in the original submission of H96 MAX V58 [1] that HDMI was
untested but was assumed to be working. This is not the case.

Patch 1: Enable pull-ups on scl/sda HDMI pins to make EDID read work.
Patch 2: Enable HDMI sound on the board.

Tested on both an old Samsung TV and a more recent LG.

Also note that there is no schematics for H96 MAX V58 so it's not
possible to see where they screwed up the design. No other board in
mainline require this type of workaround.

Based on linux-rockchip v7.5-armsoc/dts64 branch.

[1]: https://lore.kernel.org/all/20250108-rk3588-h96-max-v58-v2-0-522301b905d6@gmail.com/

Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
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
Joachim Eastwood (2):
      arm64: dts: rockchip: fix hdmi ddc on rk3588-h96-max-v58
      arm64: dts: rockchip: enable hdmi sound on rk3588-h96-max-v58

 arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)
---
base-commit: e42edb4815efdd4bc402d99c409ae494d0f52c53
change-id: 20261115-dw-hdmi-qp-bridge_attach-a3c943a4ac33

Best regards,
--  
Joachim Eastwood <joachim.eastwood@gmail.com>

