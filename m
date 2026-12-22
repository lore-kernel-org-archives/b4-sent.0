From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:07:57 +0300
Subject: [PATCH v2 02/10] i2c: qcom-cci: Check only i2c-bus nodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-2-840b98d8183a@mainlining.org>
References: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
In-Reply-To: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 phone-devel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Muzaffer Kadir <muzafferkadir@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=905;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=fpx7V4z9oF+TKUerJFAMWzxMcE3JxZjmgwaU20K7tdU=;
 b=FYU2oStFoz8E8vVrbBAKAFQUYyV7jlFOMLZqSj/VON0v72mUQU5rPVdbvRl93p2/u6eH44uVh
 0kfIlVdpsCwCW4nIURUmucYQKmkw51XQiYATFroYr/oGjqaSEY+A/4k
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

According to the DT binding, only i2c-bus nodes can represent I2C
bus masters. Other child nodes do not need to be checked.

Skip these nodes when checking for I2C bus masters to avoid warnings
caused by the opp-table node.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/i2c/busses/i2c-qcom-cci.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/i2c/busses/i2c-qcom-cci.c b/drivers/i2c/busses/i2c-qcom-cci.c
index 476526b099c3..a7519a6236bf 100644
--- a/drivers/i2c/busses/i2c-qcom-cci.c
+++ b/drivers/i2c/busses/i2c-qcom-cci.c
@@ -686,6 +686,9 @@ static int cci_probe(struct platform_device *pdev)
 		struct cci_master *master;
 		u32 idx;
 
+		if (!of_node_name_eq(child, "i2c-bus"))
+			continue;
+
 		ret = of_property_read_u32(child, "reg", &idx);
 		if (ret) {
 			dev_err(dev, "%pOF invalid 'reg' property", child);

-- 
2.56.1

