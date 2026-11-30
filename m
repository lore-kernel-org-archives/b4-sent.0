From: Demeter Barna <me@fromdisposition.org>
Date: Mon, 30 Nov 2026 05:59:43 +0000
Subject: [PATCH 2/4] dt-bindings: arm: qcom: Document Razer Edge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-razer-edge-v1-2-7cc9274057ab@fromdisposition.org>
References: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
In-Reply-To: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796018424; l=902;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=XH+8MIvBVq/HxaQm0BgZUh+pjd6tMNOzT2a0qhklUTI=;
 b=5kHHfewCuM1X5IkEXe95T8MggaDtNzTyE3r3peDGstekm75hJs8GcdYBqQ2x8Rkh/WMp0oVbm
 o3vByFjp3r3DO52PQMgPJu6AbIGXFhyUZwhuMZ/IqgCiw+90AhEMwHF
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Razer Edge (codename nicole) is a gaming handheld based on the
Snapdragon G3x Gen 1, an SM8350 derivative. It is sold as a 5G and a
Wi-Fi model.

Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index a71577958..c2079b07d 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1197,6 +1197,8 @@ properties:
               - microsoft,surface-duo2
               - qcom,sm8350-hdk
               - qcom,sm8350-mtp
+              - razer,nicole-5g
+              - razer,nicole-wifi
               - sony,pdx214-generic
               - sony,pdx215-generic
           - const: qcom,sm8350

-- 
2.53.0

