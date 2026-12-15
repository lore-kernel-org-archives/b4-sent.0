From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH v3 0/2] mmc: sdhci-msm: Disable clocks when runtime resume
 fails
Date: Tue, 15 Dec 2026 11:10:28 +0000
Message-Id: <20261215-sdhci-msm-v3-0-f29a635ae302@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACQgIWsC/yXM3wpAMBSA8VfRubayYeJV5MK2g6P8aQcpeXfD5
 a++vgsYPSFDFV3g8SCmZQ5I4wjs0M49CnLBoBKlpZK5YDdYEhNPInOdLkuZt4U2EPrVY0fn96q
 b37ybEe32DuC+HwjZKiZtAAAA
X-Change-ID: 20261215-sdhci-msm-4df69915a76b
To: ulfh@kernel.org, adrian.hunter@intel.com, 
 konrad.dybcio@oss.qualcomm.com
Cc: linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-mmc@vger.kernel.org, andersson@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797333029; l=1487;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=kXPqJ4jzCzMzTqBDC6Yp+1ukE3icZls9/Ks7e/li5B0=;
 b=asEEKSOB+csTnzazoOBRZzzO0MXnXcwXWhHJZUjOKb3otz8/0H4LPEVTE/5N6cjDsukQNBY0H
 DmZU3DRJFsmDw70u/sYnPxKmvY6JKsbPxjrEcBvwU1rGjUJPB+8TF2F
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 2 fixes two error paths in sdhci_msm_runtime_resume() that leave
the clocks enabled. Patch 1 is new and moves sdhci_msm_runtime_suspend()
away from dev_pm_opp_set_rate(dev, 0), so that both functions drop the
performance vote in the same way.

The series is based on mmc/next. Patch 2 needs commit 01f5ac9f01b3
("mmc: sdhci-msm: Resume runtime PM before accessing registers on
remove"), which is also marked for stable. It does not need patch 1.

Compile tested on arm64 (W=1). I don't have the hardware.

Changes in v3:
- Add patch 1 (Ulf, Konrad).
- Patch 2: handle a failed resume in sdhci_msm_remove(), where the
  clocks would otherwise be off while the registers are accessed, and
  would be disabled twice. The change in sdhci_msm_runtime_resume() is
  the same as in v2. Adrian, I kept your Acked-by, but the part in
  remove() is new.
- Rebase on mmc/next.
- Link to v2: https://lore.kernel.org/all/20261127163447.238-1-shyckless@gmail.com/

Changes in v2:
- Disable the clocks before dropping the performance vote, and drop it
  with dev_pm_opp_set_opp(dev, NULL) (Konrad).
- Link to v1: https://lore.kernel.org/r/20261124-sdhci-msm-v1-1-75c70ed6569f@gmail.com

---
Suyuan Wang (2):
      mmc: sdhci-msm: Disable clocks before dropping the performance vote
      mmc: sdhci-msm: Disable clocks when runtime resume fails

 drivers/mmc/host/sdhci-msm.c | 31 ++++++++++++++++++++++++-------
 1 file changed, 24 insertions(+), 7 deletions(-)

