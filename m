From: Sirius Crimson <crimson1984@foxmail.com>
Subject: [PATCH 0/3] scsi: ufs: serialize MCQ recovery and propagate
 scaling errors
Date: Wed, 30 Dec 2026 20:36:36 +0800
Message-Id: <20261230-ufs-mcq-qcom-fixes-v1-0-dd133bd72a8e@foxmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANT6NGsC/x3LQQ5AMBBA0as0szaJllCuIhbUYBZFOyEScXeN5
 cvPf0AoMgm06oFIFwvvW4LOFLh12BZCnpLB5KbSpsjxnAW9Cxjc7nHmmwTN5Eqtx8bWtYU0HpH
 +kL6uf98PT6+wSWQAAAA=
X-Change-ID: 20261230-ufs-mcq-qcom-fixes-2dc411b98778
To: Alim Akhtar <alim.akhtar@samsung.com>, 
 Bart Van Assche <bvanassche@acm.org>, Bean Huo <beanhuo@micron.com>, 
 Stanley Jhu <stanleyjhu@google.com>, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, Sirius Crimson <crimson1984@foxmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798634198; l=1857;
 i=crimson1984@foxmail.com; s=20261230; h=from:subject:message-id;
 bh=TMiBs+af0buCuS1bHdwOPC4Fu6NYwmvjEkvzbrnWuAU=;
 b=5oAH1IRDXq1ckyeWtesn8e9TAfZI6uXhSWwkvDOHrxHkIB5qCWzowZfNm7EvL7fIe4/wK8nRL
 LisWE5D0FvyBqI5kWoTWEZuSR1lQK89MDwAmbvsLX7Syx7SK2kOizKk
X-Developer-Key: i=crimson1984@foxmail.com; a=ed25519;
 pk=Vh5nVWrfRy/LcI5rN1cHSVP6EOgYk0snlrCyp5JKRIo=
X-Endpoint-Received: by B4 Relay for crimson1984@foxmail.com/20261230 with auth_id=2052
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This three-patch series addresses MCQ abort/completion races and
ignored error paths encountered during UFS 4.0 (SM8650) validation on
the Xiaomi MIX Flip:

1. scsi: ufs: core: serialize MCQ abort and completion handling
   Tracks per-command MCQ ownership with lrbp->mcq_pending under
   irq-safe hwq->sq_lock/cq_lock, keeps the early
   UFSHCD_QUIRK_MCQ_BROKEN_RTC guard in ufshcd_mcq_sqe_search(), and
   propagates LU-reset clear failures.
2. scsi: ufs: propagate HCE, ICE, and Hibern8 enable errors
   Propagates HCE notify, ufs_qcom_ice_enable(), and Hibern8 check
   errors across ufshcd and ufs-qcom.
3. scsi: ufs: propagate OPP and clock scaling errors
   Propagates OPP lookup, freq_to_gear_speed(), rate-change,
   POST_CHANGE, and Hibern8 exit errors, forcing error recovery when
   scaling or POST_CHANGE leaves an active link inconsistent.

Each patch builds cleanly on its own with W=1 KCFLAGS=-Werror.

Codex was used to assist with drafting and formatting this series; all
changes were reviewed and verified by the author.

Signed-off-by: Sirius Crimson <crimson1984@foxmail.com>
---
Sirius Crimson (3):
      scsi: ufs: core: serialize MCQ abort and completion handling
      scsi: ufs: propagate HCE, ICE, and Hibern8 enable errors
      scsi: ufs: propagate OPP and clock scaling errors

 drivers/ufs/core/ufs-mcq.c     |  79 ++++++++++++++------------
 drivers/ufs/core/ufshcd-priv.h |   5 +-
 drivers/ufs/core/ufshcd.c      | 125 ++++++++++++++++++++++++++---------------
 drivers/ufs/host/ufs-qcom.c    |  52 ++++++++++-------
 include/ufs/ufshcd.h           |   4 +-
 5 files changed, 159 insertions(+), 106 deletions(-)
---
base-commit: aa4c3f7f1c683cbe2da332774e439376d651faa0
change-id: 20261230-ufs-mcq-qcom-fixes-2dc411b98778

Best regards,
-- 
Sirius Crimson <crimson1984@foxmail.com>

