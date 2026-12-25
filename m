From: David Heidelberg <david@ixit.cz>
Date: Fri, 25 Dec 2026 06:07:08 +0100
Subject: [PATCH 1/3] dt-bindings: power: supply: qcom,pmi8998-charger: Add
 DCIN plugin interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-smbx-dcin-v1-1-c20bc0c253cd@ixit.cz>
References: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
In-Reply-To: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1318; i=david@ixit.cz;
 h=from:subject:message-id; bh=YKHDpOtDD1HzMkv0T3kkbG3W5kivG37qyK8g/D8fos8=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLfn+DccR4l55wmMSzl+1HUY7e9v6+ivSYJvpt
 yVq5MvdYDmJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay35/gAKCRBgAj/E00kg
 cg2kD/0RYedWsy3hx0SXLn+m6w+ECQsjU1kZH0fuHzCtC0vlWoR6hI4qpKCtH0+5Gk+I7RAUN+D
 TKLy3HBNUGO2lQCKfEu/OpY/+kkjylo10qY3WYZdW4+IFyUqYC/bFK6SEtjPnOfyhTV1cA6HmN9
 9d2wcQl2SKwjUZNCMIiIy1uH80ecHfr8nFGZPIDTqtus4/D43t4uZQO43bvjE9AsacRts0F98VH
 E0vE95ZVicKfLJVbPkSHwnB3y1tm9nVOzxI8oIwP0ArbUYHuoL5x/CLjsZn1U3TlhSa14PrXzXW
 uM1D385PsxQHbKwtq2hTPQKKN7JTKeCQ47ImLd3qTw2AIG+9uw8M5J95hOpWzBALijp8c1SuZiy
 9YkOF+c/N1OZU7rC3fdYO4KSUlp85WTyUmMIAqTvaowObIcQ60dGdv2340O9YfJ4vJjyeNoS5iQ
 y2Z4lvGF7aOlyU1SnEVjheV7zMD2CYgnQxHUm+sfk7RRJEzRAVEISC0QHQea8kelk7Cnh0yUrAV
 bml17YI6Al9AsTYCEMv9DxbLRbYUk331Tndh3XAUZMD92JKxqQ4Iwfa9BCm6YlQOhw3fsFiVE72
 OK4eqlK0K+fQuHFI6Wtd3U0w1Ca2s64GvD6Z2HW62r8ke8Tu6UVnxmWva4zg0SMsT2ekiTBj25A
 BjrQ6LL0Y7wc1gg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SMB2 charger has a second DCIN input, which boards with a wireless
power receiver use. Allow describing its plug-in interrupt so the
driver can react to it.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 .../devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml         | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml b/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml
index 7dfb0823ccbb3..8823117dc2ec4 100644
--- a/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml
+++ b/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml
@@ -15,26 +15,27 @@ properties:
       - qcom,pmi8998-charger
       - qcom,pm660-charger
 
   reg:
     maxItems: 1
 
   interrupts:
     minItems: 4
-    maxItems: 5
+    maxItems: 6
 
   interrupt-names:
     minItems: 4
     items:
       - const: usb-plugin
       - const: bat-ov
       - const: wdog-bark
       - const: usbin-icl-change
       - const: chg-state-change
+      - const: dcin-plugin
 
   io-channels:
     items:
       - description: USB in current in uA
       - description: USB in voltage in uV
 
   io-channel-names:
     items:

-- 
2.55.0

