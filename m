From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Tue, 15 Dec 2026 14:12:12 +0100
Subject: [PATCH 1/2] media: qcom: camss: Roll back interconnect votes on
 resume failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-camss-runtime-resume-cleanup-v1-1-5a262995f188@gmail.com>
References: <20261215-camss-runtime-resume-cleanup-v1-0-5a262995f188@gmail.com>
In-Reply-To: <20261215-camss-runtime-resume-cleanup-v1-0-5a262995f188@gmail.com>
To: Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340331; l=1441;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=qwqj0DrQ9TUPXd2wUqSJLFUHaAFr2V6Jd88OKsBUyZ4=;
 b=aQnpIxfju2DR/+9C+19lWpTFIXJQgDZu0dRKDHZ6n9EE5mave7j4ULEpeRC8R37rguUQwl0v8
 FUwVXsBSVUAAbXSRWZhcqcuMZ/nKIUx1j1ARg5anNCbMvEJJGokUE0N
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When icc_set_bw() fails in camss_runtime_resume(), bandwidth votes on
earlier paths stay active. Runtime PM leaves the device suspended and
skips camss_runtime_suspend(), so nothing clears them.

Clear the earlier interconnect paths in reverse order before removing
the CPU latency QoS request and returning the error.

Fixes: 5ba38efb2622 ("media: camss: Add SM8250 bandwdith configuration support")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/media/platform/qcom/camss/camss.c | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index 189f4bada..f0125792e 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -6528,13 +6528,19 @@ static int __maybe_unused camss_runtime_resume(struct device *dev)
 		ret = icc_set_bw(camss->icc_path[i],
 				 icc_res[i].icc_bw_tbl.avg,
 				 icc_res[i].icc_bw_tbl.peak);
-		if (ret) {
-			cpu_latency_qos_remove_request(&camss->cpu_latency);
-			return ret;
-		}
+		if (ret)
+			goto err_icc_set_bw;
 	}
 
 	return 0;
+
+err_icc_set_bw:
+	while (i--)
+		icc_set_bw(camss->icc_path[i], 0, 0);
+
+	cpu_latency_qos_remove_request(&camss->cpu_latency);
+
+	return ret;
 }
 
 static const struct dev_pm_ops camss_pm_ops = {

-- 
2.56.1

