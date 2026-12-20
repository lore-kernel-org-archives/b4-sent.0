From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] phy: amlogic: meson-g12a-usb2: Add SC2 support
Date: Sun, 20 Dec 2026 13:26:08 +0000
Message-Id: <20261220-sc2-phy-v1-0-302c33ba949c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHDXJ2sC/yWMQQ6CMBBFr0Jm7SRtQwC9inExLYMdF5V00GAId
 7eF5ft5/22gnIUVbs0Gmb+i8k4F7KWBECk9GWUsDM64zjpnUIPDOf7Qd60drob6iQYo9px5kvU
 o3R8n68e/OCz1Xg1PyugzpRDrVEO+xcTrgmfd9rDvf0darQeSAAAA
X-Change-ID: 20261220-sc2-phy-b641890a7fa8
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Vinod Koul <vkoul@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-phy@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797773170; l=1294;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=eIL6BLOYQI1Lmi7loZ8MUT44R4L2TN+cQr6/zjfbbIU=;
 b=fZ6bXxmNgOrl4XEenilS7Khllh3i2CLJZ6KDl/l2lZR4Ket+wewWq41PvNeV4U8hsm8ZRve4w
 WPqJO2Hx4EWBRT9ZKdKrU//SZI1pspuLLslGG56VHr6pwrcNBOxRLu+
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Add the SC2 USB2 PHY next to the S4 entry. The SC2 keeps the G12A
calibration and analog settings, with the DCO clock select bit of A1/S4.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
On an earlier build with the same PHY driver, USB gadget Ethernet
carried SSH traffic on a Jio JMSC200A. Host mode was not tested.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

---
Mayank Raut (2):
      dt-bindings: phy: amlogic,g12a-usb2-phy: Add SC2
      phy: amlogic: phy-meson-g12a-usb2: Add SC2 support

 .../devicetree/bindings/phy/amlogic,g12a-usb2-phy.yaml    |  1 +
 drivers/phy/amlogic/phy-meson-g12a-usb2.c                 | 15 +++++++++++----
 2 files changed, 12 insertions(+), 4 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-sc2-phy-b641890a7fa8

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

