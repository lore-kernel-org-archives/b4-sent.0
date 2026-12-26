From: Bin Kong <0x200kb@gmail.com>
Subject: [PATCH v2 0/2] soc: qcom: spm: Fix regulator init divide-by-zero
 and v1.1 voltage error handling
Date: Sun, 27 Dec 2026 02:29:59 +0800
Message-Id: <20261227-lumia-07-qcom-spm-fixes-v2-0-777c60a4705f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKcHMGsC/4WNTQ6CMBCFr0K6dkw7/Ikr72FYYBlgDKXYAtEQ7
 m7BA7j88r733io8OSYvrtEqHC3s2Q4B8BQJ3VVDS8B1YIESM4WYQz8brkDm8NLWgB8NNPwmD3G
 CcSZ1jpSgCO3R0RGE8r38sZ8fT9LTPrcbHfvJus9xvajd+/+yKJCgdHop0jrDptC31lTcn4Mly
 m3bvkRJw+jQAAAA
X-Change-ID: 20261227-lumia-07-qcom-spm-fixes-342360c72e42
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798309801; l=1908;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=pWULGzrvSkwVNpxwGzQO55pvVheakqU+t4s43ekRjsQ=;
 b=iExaMCQn9l7xUKtOSyK+JzJmEuUKU8aHeANnuZlMFrg3udRqdGuclt8tzoPMxPSbUcQn4CIHt
 XVSPFYV8Jo3BtAT2bz8GAdos7OgfghB6qpVacKYsgIEib64QvfzXu49
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Base: linux-next (next-20261221)

Two bug fixes for the SAW2 v1.1 voltage regulator path in drivers/soc/qcom/spm.c:
1. Remove a bogus DIV_ROUND_UP() with rdesc->uV_step == 0 in
   spm_register_regulator() that divides by zero before
   linear_range_get_selector_high() initializes drv->volt_sel.
2. Mask SPM_REG_STS1 with SPM_VCTL_VLVL in smp_set_vdd_v1_1(), revert
   the SAW voltage registers on timeout so hardware stays in sync with
   drv->volt_sel, propagate -ETIMEDOUT errors back to callers, and
   preserve probe success when the target CPU is offline (-ENXIO).

Tool disclosure: an AI coding assistant assisted with investigating
MSM8960 SAW2 v1.1 regulator failures and drafting these patches; both
fixes were verified on real MSM8960 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).

---
Changes in v2:
- Patch 1: unchanged.
- Patch 2:
  - Revert SPM_REG_VCTL, SPM_REG_PMIC_DATA_0, and SPM_REG_PMIC_DATA_1 to
    their pre-call values on timeout in smp_set_vdd_v1_1() so the SAW
    registers remain in sync with the rolled-back drv->volt_sel.
  - Handle -ENXIO from spm_set_voltage() in spm_register_regulator()
    when the target CPU is offline (e.g. maxcpus=1), keeping init_sel
    cached without failing probe or breaking cpuidle registration.
- Link to v1: https://patch.msgid.link/20261227-lumia-07-qcom-spm-fixes-v1-0-1c5895d62f9c@gmail.com

---
Bin Kong (2):
      soc: qcom: spm: Remove bogus DIV_ROUND_UP() with zero uV_step
      soc: qcom: spm: Mask STS1 VLVL and propagate v1.1 voltage errors

 drivers/soc/qcom/spm.c | 53 ++++++++++++++++++++++++++++++++++++--------------
 1 file changed, 38 insertions(+), 15 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-07-qcom-spm-fixes-342360c72e42

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

