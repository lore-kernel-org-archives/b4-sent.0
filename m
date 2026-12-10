From: Joachim Eastwood <joachim.eastwood@gmail.com>
Subject: [PATCH v4 0/2] arm64: dts: rockchip: fix hdmi on
 rk3588-h96-max-v58
Date: Thu, 10 Dec 2026 21:59:11 +0100
Message-Id: <20261210-dw-hdmi-qp-bridge_attach-v4-0-f68ba87b630a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33N0W7CMAyF4VdBuV6QE5c15WrvgdDkJm7raaUs6
 QoT6rsvBU1Dk8blkezvv6jEUTip7eqiIk+SZDjkUTytlO/o0LKWkLeyYJ+NMRsdTroLveiPo66
 jhJZfaRzJd5rQVwVSQR5R5fdj5EbOV3q3v+30Wb+xHxdvuegkjUP8urYns9z9ZNz/mclo0IwlV
 BZqXzb40vYk72s/9GrJTPYXsmAeQDZDBOCRLYKr3F8I76HyAYQZAudCIFttAjf30DzP33sHD2h
 kAQAA
X-Change-ID: 20261115-dw-hdmi-qp-bridge_attach-a3c943a4ac33
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Alexey Charkov <alchark@gmail.com>, 
 Viktor Oreshkin <imselfish@stek29.rocks>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, 
 Joachim Eastwood <joachim.eastwood@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796936372; l=2520;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=+71qUtbXhO96IA4YzqUZLdIQHXuzcZBzwXeHPZqxm38=;
 b=BKTxMw8yp++wC3LfaLFqehteakyFNipdvBpEPrHLD6Luc79A2oOF3zoczBZMhywhqoW0jryjO
 20tjjxgjIiNBNRGKPUE3vnMW2N8uRX/vKXHOEznQUp8uBQsTYLn3Pyn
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

Patch 1: Remove Schmitt trigger input on scl HDMI pins to make EDID read
         work.
Patch 2: Enable HDMI sound on the board.

Tested on both an old Samsung TV and a more recent LG.

Viktor Oreshkin: Could you please test the first patch on your side to
                 confirm removing smt on scl works for you as well?

Also note that there is no schematics for H96 MAX V58 so it's not
possible to see where they screwed up the design. No other board in
mainline require this type of workaround.

Based on linux-rockchip v7.5-armsoc/dts64 branch.

[1]: https://lore.kernel.org/all/20250108-rk3588-h96-max-v58-v2-0-522301b905d6@gmail.com/

Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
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
Joachim Eastwood (2):
      arm64: dts: rockchip: fix hdmi ddc on rk3588-h96-max-v58
      arm64: dts: rockchip: enable hdmi sound on rk3588-h96-max-v58

 arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts | 13 +++++++++++++
 1 file changed, 13 insertions(+)
---
base-commit: 3130811628a9e030116ea98c9802da48f3a0ba19
change-id: 20261115-dw-hdmi-qp-bridge_attach-a3c943a4ac33

Best regards,
--  
Joachim Eastwood <joachim.eastwood@gmail.com>

