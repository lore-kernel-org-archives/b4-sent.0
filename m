From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Sat, 12 Dec 2026 19:23:17 +0100
Subject: [PATCH v2 1/5] dt-bindings: input: touchscreen: samsung,s6sy761:
 Introduce reset and mode-switch GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-crosshatch_touchscreen-v2-1-fddfb2c4ab62@runbox.com>
References: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
In-Reply-To: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1030;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=IB/tagEcc1He8rJ2Ovhwgs7tnYIS5U+W/JEy8EFwIfo=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrHZEf59kg6ulB7BPPN0fvEiu7s8Pn2Q6exSlQR
 zGHS4LM3pqJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCax2RHwAKCRBzj5cqntfF
 x+Y8EACU0/PXXfjJDXajA3Xc/UEE3+nf8s2BDjomfL06Sj3/WH0G5hWjJnFvSu6upqp6wOicxsQ
 eQOhlAxWzWMm6JBzKvfGRebvyfpx8TynQ3D0gg5NGV75dD2LC4hfIF++2KjUZBTe5NOHPtf+qGm
 qD+NBGJaQNWXvRVJ7FYQ0x2Rg9GqUtTaagD+OVle6lyYjGTHlgYSZcO1rFv7j0OdxdobW071LGg
 WLWTh4WJWfusEF/M+iJAdUiHgGOyHywxEHRf0Rab3JBiw13wBkEVlk0M2SBnYQ66N0R7l59RS2U
 WtN7qGKG6tOdh6KENla7WeijLX5Wbx0XG4PtX0xR92xhesWTzr1fu1PFzwYlLEvyS8hsgdtEnQv
 +c7bmHUtrXpH+MIYv4a4IaHukoHj7CKpp/3PQXvkf1PNIG2R8Tt139es9lylBFb5ifMTGNMTyF2
 bzjcM+YpQB2bzMU/QeJ/a6tDsVKrxeBY2LFXbBXZTkZFGBA4fL0MnfuS/uMqsDYVyEf1HwB0Umc
 DLHcqRbkwuu8uD2nVUyunOgF6PQp/1HN5qSPn2E4m14po+dzGpMIdgz+P6IxHoQwjN4mzdsuug5
 tnSqG/q8rmTpiYudZ7wmThwvl1N/YBMcfzz+wena+8gUNB3ULH6k9aRwJOGfxqLAyoaw3pSKWER
 M5QzZD/3IYpuumw==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pixel 3 XL (google-crosshatch) features this touchscreen using reset and
mode-switch GPIO pins.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 .../devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml   | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml b/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml
index 1ffd17af3c53f..0754195a1a7dd 100644
--- a/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml
+++ b/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml
@@ -25,6 +25,15 @@ properties:
   avdd-supply: true
   vdd-supply: true
 
+  reset-gpios:
+    description: Reset GPIO (active-low)
+    maxItems: 1
+
+  mode-switch-gpios:
+    description:
+      Switch between touchscreen SLPI and AP mode.
+    maxItems: 1
+
 unevaluatedProperties: false
 
 required:

-- 
2.53.0

