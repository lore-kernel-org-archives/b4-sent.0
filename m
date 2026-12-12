From: Joachim Eastwood <joachim.eastwood@gmail.com>
Date: Sat, 12 Dec 2026 15:24:58 +0100
Subject: [PATCH v5 1/3] dt-bindings: pinctrl: rockchip: Add
 input-schmitt-disable property
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-dw-hdmi-qp-bridge_attach-v5-1-7cd2428bc15c@gmail.com>
References: <20261212-dw-hdmi-qp-bridge_attach-v5-0-7cd2428bc15c@gmail.com>
In-Reply-To: <20261212-dw-hdmi-qp-bridge_attach-v5-0-7cd2428bc15c@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797085527; l=761;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=jHkRB7OoK/8tXRFC1jtryilqc6xq3Yqf/IauMjlWxCA=;
 b=Kh1gxbJqcv1mwP7zsuqDe45i64Jcsq/u8xzoMOAIVouHNFMXKIRokZIcjm6TixGpouX9nh9pB
 Rxj+KCc1DhaBbWMDuETjU8WW+RZZdmp3Jpu9nAoJ18y0oPpqFpv8k2k
X-Developer-Key: i=joachim.eastwood@gmail.com; a=ed25519;
 pk=ZN/8xWtdYaSd5oEfloYSZ1a+/ri0n0VZqjlEeHlbXFU=
X-Endpoint-Received: by B4 Relay for joachim.eastwood@gmail.com/20260701 with auth_id=846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Property is already supported by the Rockchip pinctrl driver.

Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
 Documentation/devicetree/bindings/pinctrl/rockchip,pinctrl.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/pinctrl/rockchip,pinctrl.yaml b/Documentation/devicetree/bindings/pinctrl/rockchip,pinctrl.yaml
index 81747bb530569..d3284fec7cf40 100644
--- a/Documentation/devicetree/bindings/pinctrl/rockchip,pinctrl.yaml
+++ b/Documentation/devicetree/bindings/pinctrl/rockchip,pinctrl.yaml
@@ -109,6 +109,8 @@ patternProperties:
 
       input-enable: true
 
+      input-schmitt-disable: true
+
       input-schmitt-enable: true
 
       output-high: true

-- 
2.56.1

