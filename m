From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Tue, 15 Dec 2026 14:12:13 +0100
Subject: [PATCH 2/2] media: qcom: camss: Suspend PM clocks on runtime
 resume failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-camss-runtime-resume-cleanup-v1-2-5a262995f188@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340331; l=1086;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=bh+VsQ3qm0VgSCYL4fCjWtSMA4F+5UWlIExtEUdzxNw=;
 b=BFjPW2KzCz/MiJ1vkyM/7VlQow7Rs/6zJbdAcD3/eGeCm2brMjGacQUBtDH7hfSncBv1kGh+m
 9/O3iSAbuFLD1C8wC8pApI62Tu7J971kPxKTbdyC36o4xx+38MUE3B5
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

camss_runtime_resume() enables the shared PM clocks with pm_clk_resume()
before voting on interconnect bandwidth. When icc_set_bw() fails, it
returns without calling pm_clk_suspend(), leaving those clocks enabled
on a runtime-suspended device.

Call pm_clk_suspend() on the error path under CONFIG_PM_CLK.

Fixes: e4a73365ec8c ("media: qcom: camss: Add PM clock support and integrate with runtime PM")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/media/platform/qcom/camss/camss.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index f0125792e..09949434a 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -6540,6 +6540,10 @@ static int __maybe_unused camss_runtime_resume(struct device *dev)
 
 	cpu_latency_qos_remove_request(&camss->cpu_latency);
 
+#if IS_ENABLED(CONFIG_PM_CLK)
+	pm_clk_suspend(dev);
+#endif
+
 	return ret;
 }
 

-- 
2.56.1

