From: Aiden Isik <aidenisik@member.fsf.org>
Date: Mon, 21 Dec 2026 20:08:57 +0000
Subject: [PATCH v4 3/5] dt-bindings: arm: samsung: Add lucky7 board binding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-for-next-lucky7-v4-3-53db140646c2@member.fsf.org>
References: <20261221-for-next-lucky7-v4-0-53db140646c2@member.fsf.org>
In-Reply-To: <20261221-for-next-lucky7-v4-0-53db140646c2@member.fsf.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aiden Isik <aidenisik@member.fsf.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1082;
 i=aidenisik@member.fsf.org; h=from:subject:message-id;
 bh=KIVHw/Pac2ZkO5MO3vGvaO+9RycAxkMdDX+jqkR4vMg=;
 b=owEBiQJ2/ZANAwAIAUknAbLEetfrAcsmYgBrKYdbHeGB5gm6gEgSYyoGkv18tPk/urhG5yhrl
 EYrWcn5sgOJAk8EAAEIADkWIQSDy8UkXGpc3JNbEaVJJwGyxHrX6wUCaymHWxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQSScBssR61+sbJQ//fC6TokShHcwaIeX3DWuDguHJ7IpwX/E
 FWIst9RuJy6N8kdI/V7A47HyH29mzONslkJma2fVGyNOxGzSmoZBqvy6P5uvaBbcYeeSLWQHvnW
 wzC6KFTJr6XKSKAoHDLvNOI7d8xrKLIRNIxRkhE1yYEIsCy+WqvREwfIaH3oECPR1/F7SokhYCH
 qLMZncqSxaSHR+eYoELuC6N1nfcHI7WTXFRIA1MhEwERKSoIfztMLlRC727dU+d3rlHYYzdLGJz
 GOsNJV2RWvWiEeip5ZYV56mpJ24KFdvjUHUMMdO6/iIsT5bqP9UyROZf6HAkznAQAOXtQS9q0Zt
 kdDtcqsc5VCRdoeB+Zsq3b3l1Aw1xd/nRJLf8qIWgSn6X4cgL6tLUhV1nx37XfQKJrB3Tb8z+eI
 r1jh1wGOyIZa5BnWzhGEzDPm2V2SlzurfbfqDYjzsWj4OYMnlrhjTaUH9EiITRUwskOuCbjRpXq
 Q14I7zbGzqwtFKIwlceYXVs4q1l2HlluGhRK8RTA4wUKPxsmDkIGWW8C0afABV8swNq0mlWwe+1
 wTbQTy7S3Vsh5uplMmKH6PDTRKSX/ZaJNBY1jO5SdRTTlzmk6e5+Fs3U5FHMfrgnSk4ZQ2/6G94
 mXalf3WCy/ImHL7wY7jJQy0T70q5Ozj4lBW4X8/CgkiYhUTGn9nI=
X-Developer-Key: i=aidenisik@member.fsf.org; a=openpgp;
 fpr=83CBC5245C6A5CDC935B11A5492701B2C47AD7EB
X-Endpoint-Received: by B4 Relay for aidenisik@member.fsf.org/default with auth_id=956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add device tree binding for the Samsung Galaxy Watch FE (SM-R861/SM-R866)
board, based on the Exynos5515 SoC.

Signed-off-by: Aiden Isik <aidenisik@member.fsf.org>
---
 Documentation/devicetree/bindings/arm/samsung/samsung-boards.yaml | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/samsung/samsung-boards.yaml b/Documentation/devicetree/bindings/arm/samsung/samsung-boards.yaml
index db19a686f490..4c5d95f97e71 100644
--- a/Documentation/devicetree/bindings/arm/samsung/samsung-boards.yaml
+++ b/Documentation/devicetree/bindings/arm/samsung/samsung-boards.yaml
@@ -207,6 +207,12 @@ properties:
               - samsung,tm2e                    # Samsung TM2E
           - const: samsung,exynos5433
 
+      - description: Exynos5515 based boards
+        items:
+          - enum:
+              - samsung,lucky7                  # Samsung Galaxy Watch FE (SM-R861/SM-R866)
+          - const: samsung,exynos5515
+
       - description: Exynos7 based boards
         items:
           - enum:

-- 
2.55.0

