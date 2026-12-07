From: Demeter Barna <me@fromdisposition.org>
Date: Mon, 07 Dec 2026 23:34:29 +0000
Subject: [PATCH v2 2/4] dt-bindings: arm: qcom: Document Razer Edge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-razer-edge-v2-2-f45990f9d4f9@fromdisposition.org>
References: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
In-Reply-To: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796686499; l=949;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=S2HTJKMIPPgslAn0kZlOdR+YbmhbeyHctqxkvTnvd7Q=;
 b=QbqnSe0iBJaZc0Q90VyEcL2zdVcVsKllk7FHbNZZbqknEzWFCiD7rNs9VJLNHWcj9LMM/VXpX
 J51JyXUAVprBJkYjbmUGup81tcVLt7LCFAaD5vfa5w7mkIbw6sGEfJv
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Razer Edge (codename nicole) is a gaming handheld based on the
Snapdragon G3x Gen 1, an SM8350 derivative. It is sold as a 5G and a
Wi-Fi model.

Acked-by: Rob Herring (Arm) <robh@kernel.org>
Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index 23d12e07e..8259d1add 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1205,6 +1205,8 @@ properties:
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

