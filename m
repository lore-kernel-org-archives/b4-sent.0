From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/4] media: qcom: iris: Fix PM, IRQ power-off deadlock, and
 DCI-P3 mapping
Date: Sun, 13 Dec 2026 23:59:25 +0100
Message-Id: <20261213-iris-pm-irq-fixes-v1-0-f056af12509f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAE0jH2sC/yWMQQqDQBAEvyJzzsDuqkvIV0IOalqdQIzumCCIf
 3eip6ZoqlZSJIHSLVsp4Scqn8HAXzJq+mrowPI0puBC9MHnLEmUx7ftxK0sUC5dUaCFu8boybw
 x4ThMuz9O1m/9QjP/Q7RtO/D1ugZ1AAAA
X-Change-ID: 20261213-iris-pm-irq-fixes-5044efe08661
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797202765; l=1828;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=+GaHOUZ+E1pe1bHcrnNrXqUdptx02aDMCNl+mLw3dYg=;
 b=g0duvStJZtIQCvhyAfwx8cr2desr8hyRoWmZcmqOuNKXML3gLGCc3p+XsaLo/fqFR/ITU5cip
 Hhr3lsWzzOLBMp+tqofSf4fUd4pDDA30VRXozsR1LUOQejKib8F4Yu6
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This four-patch series fixes four self-contained bugs in the Qualcomm Iris
video driver:

1. Avoid a second runtime PM put when pm_runtime_resume_and_get() fails in
   iris_hfi_queue_cmd_write().
2. Drop PD_FLAG_DEV_LINK_ON when attaching OPP power domains so MMCX/MX
   rails are not held active from probe while Iris starts RPM_SUSPENDED.
3. Resolve the ABBA deadlock introduced by calling disable_irq() under
   core->lock in iris_vpu_power_off(), while preventing threaded IRQ
   register access after power-off, mid-response autosuspend, and
   teardown races in iris_remove().
4. Fix the swapped case/return values for DCI-P3 in
   iris_hfi_get_v4l2_color_primaries().

Tooling note: AI assistance was used during audit and patch drafting; all
changes, build checks, and runtime testing on OnePlus Pad 3 (SM8750) were
reviewed and verified by me.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Lorenzo Golluscio (4):
      media: qcom: iris: Fix runtime PM refcount underflow on cmd write failure
      media: qcom: iris: Drop PD_FLAG_DEV_LINK_ON from OPP power domains
      media: qcom: iris: Fix IRQ deadlock and race with VPU power-off
      media: qcom: iris: Fix DCI-P3 color primaries mapping

 drivers/media/platform/qcom/iris/iris_core.h       |  4 ++++
 drivers/media/platform/qcom/iris/iris_hfi_common.c | 24 +++++++++++++++++++---
 drivers/media/platform/qcom/iris/iris_hfi_queue.c  |  2 +-
 drivers/media/platform/qcom/iris/iris_probe.c      |  7 ++++++-
 drivers/media/platform/qcom/iris/iris_vpu_common.c | 11 +++++++---
 5 files changed, 40 insertions(+), 8 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261213-iris-pm-irq-fixes-5044efe08661

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

