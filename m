From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Fri, 04 Dec 2026 23:13:12 +0100
Subject: [PATCH 1/5] dt-bindings: input: touchscreen: samsung,s6sy761:
 Introduce reset and mode-switch GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-crosshatch_touchscreen-v1-1-9f76ff10eab1@runbox.com>
References: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
In-Reply-To: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1128;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=lZ5ouKh0iTueeHLT1dIQAFKSnUP2Ace4cFJ3gTMPxvg=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrEzr+EP1T4XWY0f/LQ3zCwfRxTOcZhRoaELLx9
 nItEB0ndteJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCaxM6/gAKCRBzj5cqntfF
 x+moD/4k3E6zWreL7Qaz+osL5TyalAnHbeb5iQcC3FNu0bzh0gQhzBX22NG+UAoN2giES8An4HW
 9sXjII306HWvHnuYGi+rVaniFJD2w3fUkDCjFAW0d0BY49Yged0WIAfPtUbHCDs3lvFclqTniCR
 nC0BLZpALACOoe2bMDP4m+DF3ScjgxNWDeK6+4LnsEkcapcS6wzO8LBPWT23RQVoa9MXwHFO8iX
 Y+YYquOj8d0VVdXbIlUq/j/lH2OzzdOI+itLlxFR2MZdtcUfVlHHsw/g6VmG2Ih8TorPUwSc+Ok
 T/FCv3hfdO35csvw03fVACVo4OfjF83Sjv96+Zjty1IoGxc/2MGLL88JLRuvJu9Yuq/3tVmDtly
 BoaPACj93rPESKg+f6Q16gLmRDUFRr0SVa0l2mPJDjawlDRXDzK3l8JGOjirqVdl53LznG7Of12
 bUSTFdoLnivMvQVoKkGTRxgiFjFGIGhcBxd4745I35iQhK3NvHxVKmdi0qFzSv121dmjV59tUWg
 jcya6FZsxAKMpQjHQMhAaHXLJ5VAxqFztWYXyTDnupyZFSxYAIZHh+HAKubTV+db47S4a329x7Q
 RDKyTNNHu3GAMzbPi97YfKzaSTtIims6EXlRYetAqsPsfcr0JZgP/UO+4P49pbawDm+fp87dqUY
 w40zDbuE9+usvFQ==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pixel 3 XL (google-crosshatch) features this touchscreen using reset and
mode-switch GPIO pins.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 .../devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml b/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml
index 1ffd17af3c53..6f9af51d8461 100644
--- a/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml
+++ b/Documentation/devicetree/bindings/input/touchscreen/samsung,s6sy761.yaml
@@ -25,6 +25,16 @@ properties:
   avdd-supply: true
   vdd-supply: true
 
+  reset-gpios:
+    description: Reset GPIO (active-low)
+    maxItems: 1
+
+  mode-switch-gpios:
+    description:
+      Selects the I2C bus master on boards that share the touch bus between
+      the AP and the SLPI sensor DSP. Asserted gives the bus to the AP.
+    maxItems: 1
+
 unevaluatedProperties: false
 
 required:

-- 
2.53.0

