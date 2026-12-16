From: Maksym Holovach <nergzd@nergzd723.xyz>
Date: Wed, 16 Dec 2026 12:27:03 +0200
Subject: [PATCH 1/6] dt-bindings: arm: qcom: Add OnePlus Pad 4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-iceland-upstream-v1-1-2476ee171ea2@nergzd723.xyz>
References: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
In-Reply-To: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Pengyu Luo <mitltlatltl@gmail.com>
Cc: Markuss Broks <markuss.broks@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Maksym Holovach <nergzd@nergzd723.xyz>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797416846; l=750;
 i=nergzd@nergzd723.xyz; s=20261216; h=from:subject:message-id;
 bh=w+Q8ucemJe/VQ5PJPgEguKs5hTGN4yNP3imBOgrRLQI=;
 b=tdn/v34KPO5/xyVmJbzCGNM3LQ3bUcpq7EkpN3GvXcYZMAAR7IVIhWwLWVp6xCMYlPg711xX7
 y7HIE+JQLW+Dw6wcV0wtNDbTzZseTJtpDVYNOpLndHRj62SgNwngCNy
X-Developer-Key: i=nergzd@nergzd723.xyz; a=ed25519;
 pk=l4Kv6d/WWY9ktcvzgtfrNUijHOXbS+pA96S64LWOISc=
X-Endpoint-Received: by B4 Relay for nergzd@nergzd723.xyz/20261216 with auth_id=1896
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the OnePlus Pad 4 tablet (codename iceland), which is based on
the Kaanapali (SM8850) SoC.

Signed-off-by: Maksym Holovach <nergzd@nergzd723.xyz>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index d659fb000036..8153a194f275 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -197,6 +197,7 @@ properties:
 
       - items:
           - enum:
+              - oneplus,iceland
               - qcom,kaanapali-mtp
               - qcom,kaanapali-qrd
           - const: qcom,kaanapali

-- 
2.56.1

