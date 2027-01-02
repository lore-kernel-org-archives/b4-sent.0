From: Daniel Nagy <andy1210@gmail.com>
Date: Sat, 02 Jan 2027 15:55:46 +0100
Subject: [PATCH] interconnect: qcom: sm8350: Link the gem_noc PCIe port to
 config_noc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-sm8350-icc-pcie-v1-1-ed39b34ea856@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPEPOWsC/yXMQQqDQAxA0atI1gbGWFG8irgYM6lG0MpES0G8e
 6d1+Rb/n2ASVQza7IQobzV9rQlFngFPfh0FNSQDOapd4QhtacrKoTLjxioYqGYv5IN/NJCqLcp
 TP/9j19+2Y5iF998GrusL/fBarXMAAAA=
X-Change-ID: 20270102-sm8350-icc-pcie-d27cae2ada48
To: Georgi Djakov <djakov@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 Daniel Nagy <info@danielnagy.dev>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798901745; l=1953;
 i=andy1210@gmail.com; s=openduo20270102; h=from:subject:message-id;
 bh=f55K8tNvsTH7ASeeb6Wa1OO2sf5P9LsRBKo0Y3JV1Fw=;
 b=6PhPIirW5XgbZWWgtySRFYjq8g6GQ4IPnZgu1veaZkjvFIZv19CRCGv5kyCrDLhym+lcICP1V
 xsaVRuNx9EEB/T/7iGi9fGoOQyNy0gV4jbXRFc3inku6tRdBNpddC29
X-Developer-Key: i=andy1210@gmail.com; a=ed25519;
 pk=/BLXJ/3rm31bumQicp0btL7AGbOzYt8CW9yJEr7e+J4=
X-Endpoint-Received: by B4 Relay for andy1210@gmail.com/openduo20270102 with auth_id=2098
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Daniel Nagy <info@danielnagy.dev>

qns_pcie, the port of gem_noc towards the PCIe slaves, has no link. Nothing
therefore reaches qnm_gemnoc_pcie in config_noc, and through it xs_pcie_0
and xs_pcie_1. No path exists from MASTER_APPSS_PROC to SLAVE_PCIE_0. When
a device tree names it as "cpu-pcie", of_icc_get() returns -EPROBE_DEFER
and the host bridge never probes.

The SM8350 device trees do not name this path, so the bug does not show in
mainline today. It showed on a Microsoft Surface Duo 2 whose device tree
did, as that of SM8450 does.

Link qns_pcie to qnm_gemnoc_pcie, as SM8450 and SC7280 do.

The bug was found and the fix was written with the help of Claude, an AI
coding assistant.

Fixes: d26a56674497 ("interconnect: qcom: Add SM8350 interconnect provider driver")
Signed-off-by: Daniel Nagy <info@danielnagy.dev>
---
Tested on a Microsoft Surface Duo 2 with v7.3.4, with the PCIe paths named in
its device tree: the WLAN's host bridge probes and gets its votes. On
linux-next this is build-tested only.

The pending series that adds the PCIe interconnects of sm8350.dtsi names
SLAVE_PCIE_0_CFG and SLAVE_PCIE_1_CFG, which are reachable without this fix.
The paths to SLAVE_PCIE_0 and SLAVE_PCIE_1, which other SoCs such as SM8450
name, are not.
---
 drivers/interconnect/qcom/sm8350.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/interconnect/qcom/sm8350.c b/drivers/interconnect/qcom/sm8350.c
index d92c26bee..857e51620 100644
--- a/drivers/interconnect/qcom/sm8350.c
+++ b/drivers/interconnect/qcom/sm8350.c
@@ -1131,6 +1131,8 @@ static struct qcom_icc_node qns_pcie = {
 	.name = "qns_pcie",
 	.channels = 1,
 	.buswidth = 8,
+	.num_links = 1,
+	.link_nodes = { &qnm_gemnoc_pcie },
 };
 
 static struct qcom_icc_node srvc_even_gemnoc = {

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-sm8350-icc-pcie-d27cae2ada48

Best regards,
--  
Daniel Nagy <andy1210@gmail.com>

