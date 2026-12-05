From: Sylvain LE FLOCH <vantom@protonmail.ch>
Subject: [PATCH 0/2] arm64: dts: rockchip: NanoPi Zero2: enable PCIe, fix
 the microSD sample phase
Date: Sat, 05 Dec 2026 22:45:33 +0100
Message-Id: <20261205-zero2-dts-v1-0-eb08c4eb5ab3@protonmail.ch>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNT3arUonwj3ZSSYl3DpBTLtFTLpCTjpFQloPqCotS0zAqwWdGxEH5
 xaVJWanIJyACl2loAxoYgRm0AAAA=
X-Change-ID: 20261205-zero2-dts-1bd9fe9bb3be
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Jonas Karlman <jonas@kwiboo.se>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Sylvain LE FLOCH <vantom@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796507315; l=1759;
 i=vantom@protonmail.ch; s=20261205; h=from:subject:message-id;
 bh=41DmCkEg3NkK/K+W+hCXRae/Ig0ypZ1SI4vSDOxuUV8=;
 b=7DWeXn/XtZPZQ7SFHs1z4GF4y+Qltlymz+eT6PMgmpoC5OqwPMEZXMDRaF3hdpCXORW0hB77O
 /P5Yc92lmvvA4NOrPlA5mVBghKXh8BZBTimHBOl3HK0khy9YeR1Pt7L
X-Developer-Key: i=vantom@protonmail.ch; a=ed25519;
 pk=ORBr5XNfveJmgl+kBwhJe88MWmutg2SXHQM+1fWxdMk=
X-Endpoint-Received: by B4 Relay for vantom@protonmail.ch/20261205 with auth_id=1756
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two independent changes to the NanoPi Zero2's device tree. Both go in
rk3528-nanopi-zero2.dts rather than the shared rk3528-nanopi.dtsi: the
M.2 slot is the Zero2's own, and the sample phase depends on how the
board routes the microSD lines.

Patch 1 enables the PCIe controller for the M.2 Key-E slot.

Patch 2 sets the microSD's default sample phase to 270 degrees. When
tuning finds that every phase works, dw_mmc-rockchip falls back to the
default, 90 degrees from rk3528.dtsi, and at that phase reads fail on
this board.

Testing: two boards (RK3528A, 2 GB), one booting from microSD with an
empty M.2 slot, the other with an eMMC module and an RTL8822CE Wi-Fi
card in the slot, and two microSD cards (SanDisk Extreme and Samsung
EVO Plus, 32 GB). The tests ran on Linux 7.3.7 with the same nodes,
before the common NanoPi parts were split out. On for-next, the series
builds and passes CHECK_DTBS without a warning.

These patches were prepared with an AI coding assistant (Claude Code).
It read FriendlyElec's vendor device tree and the upstream device trees
of other RK3528 boards to find the PCIe pins, wrote the changes and
their descriptions, and wrote the diagnostic image that ran the read
tests. I ran the tests on my boards and reviewed the patches.

---
Sylvain LE FLOCH (2):
      arm64: dts: rockchip: Enable PCIe for the M.2 slot on NanoPi Zero2
      arm64: dts: rockchip: Fix the microSD's default sample phase on NanoPi Zero2

 arch/arm64/boot/dts/rockchip/rk3528-nanopi-zero2.dts | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)
---
base-commit: ef6427a0fcc86af4f434bc92b9d01fdc5c094e5c
change-id: 20261205-zero2-dts-1bd9fe9bb3be

Best regards,
--  
Sylvain LE FLOCH <vantom@protonmail.ch>

