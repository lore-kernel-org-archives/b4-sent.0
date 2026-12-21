From: Aiden Isik <aidenisik@member.fsf.org>
Date: Mon, 21 Dec 2026 20:08:56 +0000
Subject: [PATCH v4 2/5] dt-bindings: soc: samsung: exynos-pmu: Add
 Exynos5515 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-for-next-lucky7-v4-2-53db140646c2@member.fsf.org>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=956;
 i=aidenisik@member.fsf.org; h=from:subject:message-id;
 bh=qDx52dhyYXpWmX3QzIact3B2pURE3Nd/2a/O8xAr8GM=;
 b=owEBiQJ2/ZANAwAIAUknAbLEetfrAcsmYgBrKYdb69HCZfZPe0GP+TCFkMv6alJlBon08/v2q
 G55nm//aI2JAk8EAAEIADkWIQSDy8UkXGpc3JNbEaVJJwGyxHrX6wUCaymHWxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQSScBssR61+sO/RAAmqE9QhqrJ/M7teDJICoSKJf4js0cvy4
 HSeehBdUiQuf5pUxytHtAREkASn6AkBgCVISOZlTX85y+8hgZ4EitlrS8VlcZJwRJoE1fxH8p71
 P/4NYrz+KJ12HvqYETQtReD7Beodaxevb3YxpXjUvoj8JCZWTCyTpLbIubkraXOoCgflWiXrURt
 mjt98bttXwT8N1Z1O7dHgdTpAUZM9mqq6LWCahh2XLx+4kvIxGNDHDkHEOi9wJ4JIfbar8hmMVA
 NZQQKeR9uTHsMR78jFudXYBrOfWTjSdT3O83bfKhjiNrkjRGPf/GbUzTQEzJlRWlSgeeZxFBX0Y
 XvA2mJKagVdCLyj/oYwUUnK0jvjbLwU/y+2TuIpWQXeBN0TITTAlv4ID/zLyx7EHTW2CVYZv/b5
 2proVNDOGVMERTPNriV1nOgm6lUNqgKLEU51jjqyNRPUFZa3KEUaybBkcgBN+Xk81vXAyTd0hQG
 h+hPTBXlSsp1CgMKSEwvnIx5g4y8sPX71ZRET1kfXjFrvtwWNRhNTAIKkQCJ5X2WZMXv45mHy04
 ormLYhuZ6OthFM1ldOmn7iWZu5mk7tPdzo/BGLPLy/MOEEpB3YArGNenADlAnq/kRGiIlasIMLr
 CJq/8G8hCw5sWyTp5AYCjKrESqkPgZk3GGrVZNrWlYCAzk5it3ZY=
X-Developer-Key: i=aidenisik@member.fsf.org; a=openpgp;
 fpr=83CBC5245C6A5CDC935B11A5492701B2C47AD7EB
X-Endpoint-Received: by B4 Relay for aidenisik@member.fsf.org/default with auth_id=956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add exynos5515-pmu compatible to the device tree bindings documentation.
Use the samsung,exynos7-pmu compatible, as it works the same for Exynos7
and Exynos5515.

Signed-off-by: Aiden Isik <aidenisik@member.fsf.org>
---
 Documentation/devicetree/bindings/soc/samsung/exynos-pmu.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/soc/samsung/exynos-pmu.yaml b/Documentation/devicetree/bindings/soc/samsung/exynos-pmu.yaml
index 5bd39876e3b3..1a0d9de79696 100644
--- a/Documentation/devicetree/bindings/soc/samsung/exynos-pmu.yaml
+++ b/Documentation/devicetree/bindings/soc/samsung/exynos-pmu.yaml
@@ -33,6 +33,7 @@ properties:
           - enum:
               - axis,artpec9-pmu
               - samsung,exynos2200-pmu
+              - samsung,exynos5515-pmu
               - samsung,exynos7870-pmu
               - samsung,exynos7885-pmu
               - samsung,exynos8890-pmu

-- 
2.55.0

