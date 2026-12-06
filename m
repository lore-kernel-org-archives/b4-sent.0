From: Tobias Merkens <tobias@merkens.bayern>
Date: Sun, 06 Dec 2026 11:01:30 +0000
Subject: [PATCH v2] arm64: dts: rockchip: Add SD card power-off delay to
 RK3328
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rk3328-sd-delay-v2-1-fb1262882ea1@merkens.bayern>
X-B4-Tracking: v=1; b=H4sIAIlAFWsC/yWNS27DMAxErxJoXQYkLctyV71HkQVtMY3axi5E5
 9fAd6/tzu4BM2+ezrRkNfe6e7qi12x5HBbgl53rTzJ8KOS0sGPkQIwByldVcQRLkPRbHkAUPVG
 SrorBLaufosd834zvh3+2S/ep/bRq1sYp2zSWx3Z5pbXnkJCRhDm12DY+AJNq1/ojNIICHmMHs
 a9rYF83nBoJXgVwy5te4KY2Ae3lLL/jYGr7fjy7wzzPf4UNByrgAAAA
X-Change-ID: 20261206-rk3328-sd-delay-118411dab386
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Tobias Merkens <tobias@merkens.bayern>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796554913; l=1603;
 i=tobias@merkens.bayern; s=20261206; h=from:subject:message-id;
 bh=rmIvEf2q6/f/zT7V3EkuiXfJ73FBJgRt46JedqfaFo0=;
 b=hF8RYwwvDaf4bborEw7gv85ooDExkQA7zLk25ST1G9r3Y0Rpg/EDAFAtBh+nz+rlZySYQYPVk
 biDA4CqMz1iBE+mBKNpQW3pKiJ1wtJCm5eo1a2GrRou5/Nx0rTmBrou
X-Developer-Key: i=tobias@merkens.bayern; a=ed25519;
 pk=NAfW9h4kOowd5pLzSpOvPBsYHMMgTrtHAni4dVWfe5Y=
X-Endpoint-Received: by B4 Relay for tobias@merkens.bayern/20261206 with auth_id=1761
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a NanoPi R2S with a UHS SD card, every reboot hangs until the
power is cycled. The board boots fine when the MMC core waits 1.5 ms
or longer after it switched off the card supply.

Set power-off-delay-us to 10 ms in the sdmmc node, so every RK3328
board gets it.

Signed-off-by: Tobias Merkens <tobias@merkens.bayern>
---
Tested on a NanoPi R2S with a 32 GB UHS-I card, on OpenWrt kernel 6.12
with the delay backport. Not tested on a mainline kernel or other
boards.

The change and the commit message were prepared with Claude
(claude-sonnet-5-5). I reviewed both.
---
Changes in v2:
- Move power-off-delay-us from rk3328-nanopi-r2s.dtsi to rk3328.dtsi
- Shorten the commit message
- Link to v1: https://patch.msgid.link/010201a22d909746-21eeb94f-7a0a-408b-8c55-24572d7a64ea-000000@eu-west-1.amazonses.com
---
 arch/arm64/boot/dts/rockchip/rk3328.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3328.dtsi b/arch/arm64/boot/dts/rockchip/rk3328.dtsi
index 26c9f4558e..d552131632 100644
--- a/arch/arm64/boot/dts/rockchip/rk3328.dtsi
+++ b/arch/arm64/boot/dts/rockchip/rk3328.dtsi
@@ -945,6 +945,7 @@ sdmmc: mmc@ff500000 {
 		clock-names = "biu", "ciu", "ciu-drive", "ciu-sample";
 		fifo-depth = <0x100>;
 		max-frequency = <150000000>;
+		power-off-delay-us = <10000>;
 		resets = <&cru SRST_MMC0>;
 		reset-names = "reset";
 		status = "disabled";

---
base-commit: b6a9fa34ce4187cb69d3c588a4bbffc31ce5db8f
change-id: 20261206-rk3328-sd-delay-118411dab386

Best regards,
--  
Tobias Merkens <tobias@merkens.bayern>

