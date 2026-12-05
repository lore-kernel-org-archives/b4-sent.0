From: Sylvain LE FLOCH <vantom@protonmail.ch>
Date: Sat, 05 Dec 2026 22:45:35 +0100
Subject: [PATCH 2/2] arm64: dts: rockchip: Fix the microSD's default sample
 phase on NanoPi Zero2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-zero2-dts-v1-2-eb08c4eb5ab3@protonmail.ch>
References: <20261205-zero2-dts-v1-0-eb08c4eb5ab3@protonmail.ch>
In-Reply-To: <20261205-zero2-dts-v1-0-eb08c4eb5ab3@protonmail.ch>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Jonas Karlman <jonas@kwiboo.se>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Sylvain LE FLOCH <vantom@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796507315; l=1913;
 i=vantom@protonmail.ch; s=20261205; h=from:subject:message-id;
 bh=6w/5Dch+JMRd/+Wl6dnm9tA1W9rYJ8geeKUD2/vFsm4=;
 b=y0lwRtDjQQehkbP3aoXdrEXAZCtCDxZrzDMEnXNlH1eHSGciNDXKEopfmOeeKivq36IKDcSbH
 Av5Kv3sQCUxANPozCleRYdt75TS9hONZP0hbVF4uQ3qwO4WmVE5pmeZ
X-Developer-Key: i=vantom@protonmail.ch; a=ed25519;
 pk=ORBr5XNfveJmgl+kBwhJe88MWmutg2SXHQM+1fWxdMk=
X-Endpoint-Received: by B4 Relay for vantom@protonmail.ch/20261205 with auth_id=1756
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In SDR104 at 148.5 MHz, some cards pass the tuning block at every sample
phase. dw_mmc-rockchip then reports "All phases work" and uses
rockchip,default-sample-phase, which rk3528.dtsi sets to 90 degrees. On
the NanoPi Zero2 that phase is outside the window where data reads
work: with a SanDisk Extreme 32 GB card, reads fail, the card is
re-tuned and re-initialised over and over, and reading 1 GiB of it
gives up after 8 MiB.

With the same card, default phases of 180, 225, 270 and 315 degrees
each read 1 GiB without an error, at 56 to 69 MB/s. When tuning does
find failing phases, the windows it finds are centred at 241 to 281
degrees (281 with that card, 241 and 247 with a Samsung EVO Plus).

Use 270 degrees on this board, a multiple of 90 that needs no fine
delay element. With this change, on two boards, the SanDisk card reads
1 GiB in SDR104 at 55 to 68 MB/s (seven boots, five of them on the
default phase) and in SDR50 at 43 to 47 MB/s (four boots), without an
error, a re-tuning or a re-initialisation. The Samsung card, whose
tuning finds failing phases, is not affected: it still picks its own
phase (242 and 245 degrees) and reads 1 GiB at 58 to 60 MB/s.

Fixes: b944112abef4 ("arm64: dts: rockchip: Add FriendlyElec NanoPi Zero2")
Signed-off-by: Sylvain LE FLOCH <vantom@protonmail.ch>
---
 arch/arm64/boot/dts/rockchip/rk3528-nanopi-zero2.dts | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3528-nanopi-zero2.dts b/arch/arm64/boot/dts/rockchip/rk3528-nanopi-zero2.dts
index 2e43f1f4c2f3..eea46b07368e 100644
--- a/arch/arm64/boot/dts/rockchip/rk3528-nanopi-zero2.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3528-nanopi-zero2.dts
@@ -71,6 +71,10 @@ usb20_host1_pwren: usb20-host1-pwren {
 	};
 };
 
+&sdmmc {
+	rockchip,default-sample-phase = <270>;
+};
+
 &usb_host0_ehci {
 	status = "okay";
 };

-- 
2.53.0

