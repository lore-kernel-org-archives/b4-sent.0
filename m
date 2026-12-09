From: Kyle Hendry <khendry@reliablecontrols.com>
Subject: [PATCH net-next v2 0/3] net: pcs: rzn1-miic: Deassert resets on
 RZ/N1
Date: Wed, 09 Dec 2026 09:50:27 -0800
Message-Id: <20261209-miic-reset-consumer-v2-0-6fb77b895200@reliablecontrols.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22PzW7DIBCEX8XiXKrlx8b41PeocuBnaZBsnAKx0
 kZ+91I3hxx6HM3s7Dd3UjBHLGTq7iTjFktcUxP8pSPubNIH0uibJhz4wBgf6BKjoxkLVurWVK4
 LZsqCl1prlM4DaZeXjCHejtZ3kloy4a2S05+T8fPa3tSHbU3B1rQssU6d4KEHphUE5kFKbXkQg
 CCUR6VMcKPxDoZRk2e8RvsLB1zR/J3YE2Gho4CxZ70x3MG09QfDOZa65q9j8sYOiMc69e+6jVG
 gwhmrRqslcvGWcY7GztgiNa9zeW385LTv+w8O1AW0TwEAAA==
X-Change-ID: 20261126-miic-reset-consumer-1fd4999e4cd0
To: =?utf-8?q?Cl=C3=A9ment_L=C3=A9ger?= <clement.leger@linux.dev>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Magnus Damm <magnus.damm@gmail.com>, 
 Lad Prabhakar <prabhakar.mahadev-lad.rj@bp.renesas.com>, 
 Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>
Cc: linux-renesas-soc@vger.kernel.org, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, Kyle Hendry <khendry@reliablecontrols.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796838631; l=1779;
 i=khendry@reliablecontrols.com; s=20260813; h=from:subject:message-id;
 bh=5JMmeoEqoWqg3eNJBfXFqzq+zj10aFGErLrWSPVS46k=;
 b=qtZwcmyBrwCCgKWSfriChlMi/wjWjPciWYZYF1RK4/HxRuW8cIwjadq7jOlIiK0bRobA7BARo
 DWGFOjt0d6IDTD2W4qAO/F5Zb3X3oER1QYGAe7iTQM0jHNePOX6n8Ek
X-Developer-Key: i=khendry@reliablecontrols.com; a=ed25519;
 pk=gbK6oghz3qBlBiaGCsEzALLOtj5VklmsuolHQNhDV5M=
X-Endpoint-Received: by B4 Relay for khendry@reliablecontrols.com/20260813 with auth_id=946
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two resets are held at boot and need to be cleared for the mii converter
to work. They are in the system controller managed by the clock driver and
are supported by this series:
https://lore.kernel.org/linux-renesas-soc/20261208-rzn1-miic-resets-v5-0-ed858a6ece8f@reliablecontrols.com

Add the reset information to the rzn1 info structure and device tree so
the miic driver can clear the resets the same way the rz/t2h does.

Signed-off-by: Kyle Hendry <khendry@reliablecontrols.com>
---
Changes in v2:
- Make the resets optional for rzn1
- Remove rst_ from reset names, make consistent with rz/t2h names
- Try to fix syntax for describing rzn1 resets in dt binding
- Better describe rzn1 resets in binding commit message
- Link to v1: https://lore.kernel.org/r/20261127-miic-reset-consumer-v1-0-3cab78b94e23@reliablecontrols.com

---
Kyle Hendry (3):
      dt-bindings: net: pcs: renesas,rzn1-miic: Document rzn1 resets
      net: pcs: rzn1-miic: Add resets to rzn1 info structure
      ARM: dts: renesas: r9a06g032: Add resets to mii converter

 .../bindings/net/pcs/renesas,rzn1-miic.yaml          |  9 +++++----
 arch/arm/boot/dts/renesas/r9a06g032.dtsi             |  3 +++
 drivers/net/pcs/pcs-rzn1-miic.c                      | 20 +++++++++++++++++---
 3 files changed, 25 insertions(+), 7 deletions(-)
---
base-commit: 32f501970f1d0449b2f30e037de77afc8adc0689
change-id: 20261126-miic-reset-consumer-1fd4999e4cd0
prerequisite-change-id: 20261027-rzn1-miic-resets-8308515aa2c0:v5
prerequisite-patch-id: 042f760d838dbbc49421e08bd4e8822b12b7cf74
prerequisite-patch-id: 297e7ad3d6c9de3e2168f6fd36e9257251fb99a9
prerequisite-patch-id: b56a4d7c0efa9bb17aa898bdc619733f30f9097c

Best regards,
-- 
Kyle Hendry <khendry@reliablecontrols.com>

