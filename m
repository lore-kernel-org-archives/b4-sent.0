From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 23:59:27 +0100
Subject: [PATCH 2/4] media: qcom: iris: Drop PD_FLAG_DEV_LINK_ON from OPP
 power domains
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-iris-pm-irq-fixes-v1-2-f056af12509f@gmail.com>
References: <20261213-iris-pm-irq-fixes-v1-0-f056af12509f@gmail.com>
In-Reply-To: <20261213-iris-pm-irq-fixes-v1-0-f056af12509f@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, Hungyu Lin <dennylin0707@gmail.com>, 
 linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797202765; l=1608;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=5+dayiyYki+yszsoZ/k2vOAqoH3Yw9g7RXeRTdzbmSk=;
 b=9Ch2EB69PuwEWJOB0eySgNihYqsCYIIJR6j8d6EkKb2LFQnCzAgIqUGx/Nn3G9VI2JXP3Cu5x
 jD/k8pA4xBRDyOK5bFfBbrCeI7Qr14ML+9ZyBuWFhW64jsnEsmSQXc7
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iris_init_power_domains() attaches the OPP power domains with
PD_FLAG_DEV_LINK_ON, which passes DL_FLAG_RPM_ACTIVE to device_link_add()
and immediately powers on the supplier domains (such as MMCX/MX) during
probe.

iris_probe() never accesses VPU hardware and enables runtime PM with the
device in RPM_SUSPENDED state. Because the device never transitions from
active to suspended until a video device is opened and later closed, the
OPP power domains remain active from boot and across s2idle.

Drop PD_FLAG_DEV_LINK_ON so the DL_FLAG_PM_RUNTIME device links keep the
OPP power domains suspended until runtime PM resumes the Iris device.

Fixes: 38506cb7e8d2 ("media: iris: add platform driver for iris video device")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/media/platform/qcom/iris/iris_probe.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/iris/iris_probe.c b/drivers/media/platform/qcom/iris/iris_probe.c
index 343e44c6b..ea8c08c5b 100644
--- a/drivers/media/platform/qcom/iris/iris_probe.c
+++ b/drivers/media/platform/qcom/iris/iris_probe.c
@@ -52,7 +52,7 @@ static int iris_init_power_domains(struct iris_core *core)
 	struct dev_pm_domain_attach_data iris_opp_pd_data = {
 		.pd_names = core->iris_platform_data->opp_pd_tbl,
 		.num_pd_names = core->iris_platform_data->opp_pd_tbl_size,
-		.pd_flags = PD_FLAG_DEV_LINK_ON | PD_FLAG_REQUIRED_OPP,
+		.pd_flags = PD_FLAG_REQUIRED_OPP,
 	};
 
 	struct dev_pm_opp_config iris_opp_clk_data = {

-- 
2.56.1

