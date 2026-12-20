From: Mayank Raut <msingh2127@gmail.com>
Date: Sun, 20 Dec 2026 13:26:09 +0000
Subject: [PATCH 1/2] dt-bindings: phy: amlogic,g12a-usb2-phy: Add SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-sc2-phy-v1-1-302c33ba949c@gmail.com>
References: <20261220-sc2-phy-v1-0-302c33ba949c@gmail.com>
In-Reply-To: <20261220-sc2-phy-v1-0-302c33ba949c@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797773170; l=826;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=m3yetHzdkNHs2hfk7fJI9je6IuRQP12ZcEedVpKgYOM=;
 b=G/a0WhIbtNd+uFzAFA4bjpXonaWV1mtLSBtfAtMeXEbe/adLsOb/MR3wIFTwl+0jOWw/gxXQs
 Nx0ULeT+UvLDWp469bj+nuPV9+s6dFetsCszfBHnnefYaw+MyWgxn6S
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a compatible for the USB2 PHY of the Amlogic SC2 (S905X4) SoC. It is
the G12A PHY with a different PLL DCO clock selection.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 Documentation/devicetree/bindings/phy/amlogic,g12a-usb2-phy.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/phy/amlogic,g12a-usb2-phy.yaml b/Documentation/devicetree/bindings/phy/amlogic,g12a-usb2-phy.yaml
index 54058d2e6053..267d1a23a4ba 100644
--- a/Documentation/devicetree/bindings/phy/amlogic,g12a-usb2-phy.yaml
+++ b/Documentation/devicetree/bindings/phy/amlogic,g12a-usb2-phy.yaml
@@ -16,6 +16,7 @@ properties:
       - amlogic,g12a-usb2-phy
       - amlogic,a1-usb2-phy
       - amlogic,s4-usb2-phy
+      - amlogic,sc2-usb2-phy
 
   reg:
     maxItems: 1

-- 
2.43.0

