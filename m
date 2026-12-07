From: Demeter Barna <me@fromdisposition.org>
Date: Mon, 07 Dec 2026 23:34:28 +0000
Subject: [PATCH v2 1/4] dt-bindings: vendor-prefixes: Add Razer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-razer-edge-v2-1-f45990f9d4f9@fromdisposition.org>
References: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
In-Reply-To: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796686499; l=858;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=hII/W7BDPUkRezNfm9XR1BhkVzXK9breRFq7wqZEhnI=;
 b=QkPxY6utmvgJ8sovM9/NHnmzAlU1qeahsIc6Rf1urLYYAGoTpvy+0JWSbKJGHuwfh/ww4/Fb8
 I4CxdVt8kW7CDxcpU7yg1/0CXVfKFG5uv/S4bsTIhBBbxdUdN8SiPNM
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Razer Inc. makes gaming hardware, including the Razer Edge handheld.

Acked-by: Rob Herring (Arm) <robh@kernel.org>
Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 0c7a61ccc..704eaf9c5 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1443,6 +1443,8 @@ patternProperties:
     description: Raydium Semiconductor Corp.
   "^raystar,.*":
     description: Raystar Optronics, Inc.
+  "^razer,.*":
+    description: Razer Inc.
   "^rda,.*":
     description: Unisoc Communications, Inc.
   "^realtek,.*":

-- 
2.53.0

