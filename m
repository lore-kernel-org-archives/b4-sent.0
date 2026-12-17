From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Thu, 17 Dec 2026 23:13:43 +0700
Subject: [PATCH 1/2] arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: set
 chassis-type
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-pocketds-additions-v1-1-f7bb09360b0a@gmail.com>
References: <20261217-pocketds-additions-v1-0-f7bb09360b0a@gmail.com>
In-Reply-To: <20261217-pocketds-additions-v1-0-f7bb09360b0a@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524024; l=711;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=kvHzNSLKxfDlbiWfn/Aq5wizlygYFpGgvf5aeB0AchE=;
 b=+kDZT4ufA/4FINX/AvNvmll9hy7Cz+bjOdP+8cDktLrPl9i+CUX5Bew1bybexHT8GiB+XUqG+
 pkiAuO2BBa3ANKuyANuWAeMhVpeGLfAXWxJZmcIZcALGApLD7Dr8uek
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Set chassis-type to "handset", like the other AYANEO and AYN boards.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
index 72c81667c085..044c25ef2753 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
@@ -30,6 +30,7 @@
 
 / {
 	model = "AYANEO Pocket DS";
+	chassis-type = "handset";
 	compatible = "ayaneo,pocket-ds", "qcom,qcs8550", "qcom,sm8550";
 
 	aliases {

-- 
2.56.1

