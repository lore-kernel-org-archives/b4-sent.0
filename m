From: Xianwei Zhao <xianwei.zhao@amlogic.com>
Date: Thu, 10 Dec 2026 05:59:49 +0000
Subject: [PATCH v4 1/2] dt-bindings: thermal: amlogic: Add C3 CPU thermal
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-c3-thermal-v4-1-ed58dd074bd0@amlogic.com>
References: <20261210-c3-thermal-v4-0-ed58dd074bd0@amlogic.com>
In-Reply-To: <20261210-c3-thermal-v4-0-ed58dd074bd0@amlogic.com>
To: Guillaume La Roque <glaroque@baylibre.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>
Cc: linux-pm@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Liming Xue <liming.xue@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796882404; l=1164;
 i=xianwei.zhao@amlogic.com; s=20251216; h=from:subject:message-id;
 bh=M8T/Ny/SYTE12dapgKWJQ3kLIGJMf2KH2Q0GoMSv83A=;
 b=fHm4Eb/tBfhAbLdyxHlFu4yhQWLv4f9Xf4t/tPlcxmV9PbkJ4s43SDOli/DQZcfX35YXTMdVe
 TSlkBmb/6UKB4kM8144MpaCyGjYXxMxANCrroovEZ8KMUMqF3iEhOG2
X-Developer-Key: i=xianwei.zhao@amlogic.com; a=ed25519;
 pk=dWwxtWCxC6FHRurOmxEtr34SuBYU+WJowV/ZmRJ7H+k=
X-Endpoint-Received: by B4 Relay for xianwei.zhao@amlogic.com/20251216 with auth_id=578
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add amlogic,c3-cpu-thermal as a variant of amlogic,t7-thermal in the
thermal binding.

C3 follows the same thermal data access method as T7, allowing it to reuse
the existing driver implementation without additional driver changes.

Signed-off-by: Liming Xue <liming.xue@amlogic.com>
Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
---
 Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml b/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml
index e72cb39ac635..d125e92742a0 100644
--- a/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml
+++ b/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml
@@ -21,6 +21,10 @@ properties:
               - amlogic,g12a-cpu-thermal
               - amlogic,g12a-ddr-thermal
           - const: amlogic,g12a-thermal
+      - items:
+          - enum:
+              - amlogic,c3-cpu-thermal
+          - const: amlogic,t7-thermal
       - enum:
           - amlogic,a1-cpu-thermal
           - amlogic,t7-thermal

-- 
2.52.0

