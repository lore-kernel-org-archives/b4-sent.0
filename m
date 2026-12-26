From: Bin Kong <0x200kb@gmail.com>
Subject: [PATCH v3 0/2] soc: qcom: spm: Fix regulator init divide-by-zero
 and v1.1 voltage error handling
Date: Sun, 27 Dec 2026 03:03:15 +0800
Message-Id: <20261227-lumia-07-qcom-spm-fixes-v3-0-7a8086458dbb@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHMPMGsC/42NQQ6CMBREr0K69pv2A6268h7GRS0FaihgC42Gc
 Hdb3LjT5cvMvFmI185oT07ZQpwOxpuhj5DvMqJa2TcaTBWZIEXOEAV0szUSqICHGiz40UJtntp
 DXmDOqRKoCyRxPTq9BXF8uX7Yz7e7VlPSpUZr/DS413YdWOr9fgkMKDBVHo5lxbE+qnNjpen2s
 UXSS8A/PRg9QgjFqSwELetvz7qub0Sm0rwYAQAA
X-Change-ID: 20261227-lumia-07-qcom-spm-fixes-342360c72e42
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798311798; l=2398;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=41VRFGgSK3C88uBI6MzLaNobPeJwa4F97BsaaILeRss=;
 b=idCqhlaaJccR0YUwLOe0avb6qnA3Zg2rU7K3sFtczH06D9ztgnsRs1uALNy6u6XqOmVwifBef
 SBqzDq62njKBScLGWkokNhrhA2GdoHMLsJqJQwr4rn5zh+NVhPv+dKS
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Base: linux-next (next-20261221)

Two bug fixes for the SAW2 v1.1 voltage regulator path in drivers/soc/qcom/spm.c:
1. Remove a bogus DIV_ROUND_UP() with rdesc->uV_step == 0 in
   spm_register_regulator() that divides by zero before
   linear_range_get_selector_high() initializes drv->volt_sel.
2. Mask SPM_REG_STS1 with SPM_VCTL_VLVL in smp_set_vdd_v1_1(), sync
   drv->volt_sel from SPM_REG_STS1 and restore PMIC_DATA_0/1 on timeout
   without issuing an unpolled VCTL write, propagate -ETIMEDOUT errors
   back to callers, and preserve probe success when the target CPU is
   offline (-ENXIO).

Tool disclosure: an AI coding assistant assisted with investigating
MSM8960 SAW2 v1.1 regulator failures and drafting these patches; both
fixes were verified on real MSM8960 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).

---
Changes in v3:
- Patch 1: unchanged.
- Patch 2:
  - Drop writing orig_vctl back to SPM_REG_VCTL on timeout (which could
    command an uninitialized reset value during probe or leave an
    unpolled PMIC transition in flight while re-enabling AVS). Instead,
    restore only SPM_REG_PMIC_DATA_0/1 (always initialized by probe) and
    sync drv->volt_sel from the actual STS1 VLVL field when valid,
    rolling back to previous only when the IPI did not run or STS1 has
    no valid selector.
- Link to v2: https://patch.msgid.link/20261227-lumia-07-qcom-spm-fixes-v2-0-777c60a4705f@gmail.com

Changes in v2:
- Patch 1: unchanged.
- Patch 2:
  - Address timeout register/state handling in smp_set_vdd_v1_1().
  - Handle -ENXIO from spm_set_voltage() in spm_register_regulator()
    when the target CPU is offline (e.g. maxcpus=1), keeping init_sel
    cached without failing probe or breaking cpuidle registration.
- Link to v1: https://patch.msgid.link/20261227-lumia-07-qcom-spm-fixes-v1-0-1c5895d62f9c@gmail.com

---
Bin Kong (2):
      soc: qcom: spm: Remove bogus DIV_ROUND_UP() with zero uV_step
      soc: qcom: spm: Mask STS1 VLVL and propagate v1.1 voltage errors

 drivers/soc/qcom/spm.c | 60 +++++++++++++++++++++++++++++++++++++++-----------
 1 file changed, 47 insertions(+), 13 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-07-qcom-spm-fixes-342360c72e42

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

