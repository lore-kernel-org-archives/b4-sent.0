From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Thu, 17 Dec 2026 23:13:23 +0700
Subject: [PATCH 1/2] arm64: dts: qcom: build the Ayaneo Pocket DS DTB
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-pocketds-fixes-v1-1-3768eb15af77@gmail.com>
References: <20261217-pocketds-fixes-v1-0-3768eb15af77@gmail.com>
In-Reply-To: <20261217-pocketds-fixes-v1-0-3768eb15af77@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Teguh Sobirin <teguh@sobir.in>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524004; l=1010;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=ioKInsfGuomkIz2rlJx1Hof1hjKrP3YI18ZdcD/dmz4=;
 b=991bVVDxGBsFfEtJpSIIan4BM7WuAjg4naCXMo20GHzARpxMllgrM/2x9IOmgAgfog2vu7IKm
 NAofa/JwvIeCb3+mA1OXb0jvqvjLrQVO0H5Fjmbo3+tN5hpMXN9TxbT
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qcs8550-ayaneo-pocket-ds.dts was added without its Makefile entry, so
the DTB is never built or installed. Add it.

Fixes: b1d387319cdf ("arm64: dts: qcom: qcs8550: add basic devicetree for Ayaneo Pocket DS gaming console")
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm64/boot/dts/qcom/Makefile | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/Makefile b/arch/arm64/boot/dts/qcom/Makefile
index 61659615615e..b75e3c122a38 100644
--- a/arch/arm64/boot/dts/qcom/Makefile
+++ b/arch/arm64/boot/dts/qcom/Makefile
@@ -273,6 +273,7 @@ qcs8300-ride-el2-dtbs := qcs8300-ride.dtb monaco-el2.dtbo
 
 dtb-$(CONFIG_ARCH_QCOM)	+= qcs8300-ride-el2.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= qcs8550-aim300-aiot.dtb
+dtb-$(CONFIG_ARCH_QCOM)	+= qcs8550-ayaneo-pocket-ds.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= qcs8550-ayntec-odin2mini.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= qcs8550-ayntec-odin2portal.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= qcs8550-ayntec-thor.dtb

-- 
2.56.1

