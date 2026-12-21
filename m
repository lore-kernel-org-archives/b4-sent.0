From: Aiden Isik <aidenisik@member.fsf.org>
Date: Mon, 21 Dec 2026 20:08:55 +0000
Subject: [PATCH v4 1/5] dt-bindings: soc: samsung: exynos-sysreg: Add
 compatibles for Exynos5515
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-for-next-lucky7-v4-1-53db140646c2@member.fsf.org>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1491;
 i=aidenisik@member.fsf.org; h=from:subject:message-id;
 bh=zEl4I5ZlDdifoHWsylxZ+CyGt8cWhHWMTQ5XNeaMXf8=;
 b=owEBiQJ2/ZANAwAIAUknAbLEetfrAcsmYgBrKYdaFL1zmocQcj/fvDnoQUBWq8zOZH98Xn0Ow
 B3hPoYWnmuJAk8EAAEIADkWIQSDy8UkXGpc3JNbEaVJJwGyxHrX6wUCaymHWhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQSScBssR61+shNQ//ROxR5JCElUu6fIJvSaLKs9ryZZz4AE9
 ekTczE8GTF6fQRbU3nDbxJyNlAzUkhNoLB/Zuh67iFRKmeyQeCs6BsWEiiZkKSOr8/S7EPB3MV9
 cY4bfJ49yZfvmVpjND4zg6yJIi0OUIjaUUdwDhkQqKcJquh/bkhznoffwF8P++/kES/nrIYS6VW
 2HiBKLqzT0xkbGOO8CJte0FL/ERhJepaWNQI9r7WIB4QRScTpRgZUapjLMDtV6wdKgJQ98nW9tN
 Q/csPxamcNNzVwJ2+qmhCIA1jMr4E0VSkhUcZjY62zejJ4xRanThmf6A6t0CFPl/9GBQU7qOxjn
 g5OFRZ2PURpq1XZDbmxdQHqSDLAcjlKhPBtAYyAtNFEIAkI7O1Oq72/fF3UmmpgI6DZWICoPupu
 0bYLVGeU9RH3cArWDzQdMAcyWPbI7n7isUNTgDm4+0JiVqVVSBYOpP1tPIXjNXlVTs9R0ocuD2o
 dQpY2bvcu3rdqIxCpUkOY9qxM/SvpRCOPkByucQ3OfYhLbVOf1xhwgJHyl6O3JKKJzmuQy/TcYf
 PdFw891VmSDYR7Vhha79KW6EP3j3aO+Cl9llvQ7SdR6QZJEuPDP2fcNgWKMtktJV33rNT+kU/LS
 zd0NZelNuck5VkvrEm/aZ2iHVviF1EtJpzty+1zKw7qt7KRHEMXY=
X-Developer-Key: i=aidenisik@member.fsf.org; a=openpgp;
 fpr=83CBC5245C6A5CDC935B11A5492701B2C47AD7EB
X-Endpoint-Received: by B4 Relay for aidenisik@member.fsf.org/default with auth_id=956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Exynos5515 compatibles for the following sysreg controllers:
- top
- peri
- fsys

Signed-off-by: Aiden Isik <aidenisik@member.fsf.org>
---
 .../devicetree/bindings/soc/samsung/samsung,exynos-sysreg.yaml       | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/soc/samsung/samsung,exynos-sysreg.yaml b/Documentation/devicetree/bindings/soc/samsung/samsung,exynos-sysreg.yaml
index fcdb9ffd2644..9e698d065820 100644
--- a/Documentation/devicetree/bindings/soc/samsung/samsung,exynos-sysreg.yaml
+++ b/Documentation/devicetree/bindings/soc/samsung/samsung,exynos-sysreg.yaml
@@ -29,6 +29,9 @@ properties:
               - samsung,exynos3-sysreg
               - samsung,exynos4-sysreg
               - samsung,exynos5-sysreg
+              - samsung,exynos5515-fsys-sysreg
+              - samsung,exynos5515-peri-sysreg
+              - samsung,exynos5515-top-sysreg
               - samsung,exynos7870-cam0-sysreg
               - samsung,exynos7870-disp-sysreg
               - samsung,exynos8895-fsys0-sysreg
@@ -100,6 +103,8 @@ allOf:
               - google,gs101-misc-sysreg
               - google,gs101-peric0-sysreg
               - google,gs101-peric1-sysreg
+              - samsung,exynos5515-fsys-sysreg
+              - samsung,exynos5515-peri-sysreg
               - samsung,exynos850-cmgp-sysreg
               - samsung,exynos850-peri-sysreg
               - samsung,exynos850-sysreg

-- 
2.55.0

