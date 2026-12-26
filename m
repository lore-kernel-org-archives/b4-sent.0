From: Bin Kong <0x200kb@gmail.com>
Subject: [PATCH 0/2] soc: qcom: spm: Fix regulator init divide-by-zero and
 v1.1 voltage error handling
Date: Sun, 27 Dec 2026 02:07:08 +0800
Message-Id: <20261227-lumia-07-qcom-spm-fixes-v1-0-1c5895d62f9c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEwCMGsC/yXMQQqDMBCF4avIrDsQRzHgVcSFjWM7pVGbMUUQ7
 27U5cfjfxsoB2GFOtsg8F9UpjEhf2Tg3t34YpQ+GchQlRNZ/EYvHRqLPzd51NnjICsrFiUVlXG
 WuCRI9Rz4GlLctLc1Pj/slvMO9v0AQPme23sAAAA=
X-Change-ID: 20261227-lumia-07-qcom-spm-fixes-342360c72e42
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308433; l=1195;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=Rf53szHxDMy6e1VpWBqphsbLpquoBWmWJjXpU0KLwf4=;
 b=ff61EK4+SHAY7H+Vq/OR4RxIDHs7KE6gVo6YKZ6IXIINZ1qvhSqKiLQt+NE4efcdrt+uFGnOc
 9rii7PSs1jAApqqQAZ+mJnDQZ/S5Z8roqMj7LxCnp3gSLjL5E5PhCp0
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Base: linux-next (next-20261221)

Two bug fixes for the SAW2 v1.1 voltage regulator path in drivers/soc/qcom/spm.c:
1. Remove a bogus DIV_ROUND_UP() with rdesc->uV_step == 0 in
   spm_register_regulator() that divides by zero before
   linear_range_get_selector_high() initializes drv->volt_sel.
2. Mask SPM_REG_STS1 with SPM_VCTL_VLVL in smp_set_vdd_v1_1() and
   propagate -ETIMEDOUT errors back to spm_set_voltage_sel() and
   spm_register_regulator().

Tool disclosure: an AI coding assistant assisted with investigating
MSM8960 SAW2 v1.1 regulator failures and drafting these patches; both
fixes were verified on real MSM8960 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).

---
Bin Kong (2):
      soc: qcom: spm: Remove bogus DIV_ROUND_UP() with zero uV_step
      soc: qcom: spm: Mask STS1 VLVL and propagate v1.1 voltage errors

 drivers/soc/qcom/spm.c | 33 ++++++++++++++++++++++++---------
 1 file changed, 24 insertions(+), 9 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-07-qcom-spm-fixes-342360c72e42

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

