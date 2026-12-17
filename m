From: Qianyou Wu <qianywu@gmail.com>
To: Even Xu <even.xu@intel.com>, Xinpeng Sun <xinpeng.sun@intel.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH RESEND] HID: intel-thc-hid: Fix runtime PM usage count
 underflow
Date: Thu, 17 Dec 2026 15:45:00 +0800
Message-Id: <20261217-hid-intel-thc-pm-resend-1-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493510; l=3077;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=oqdFtNGFk8DYsS/NAcwtglpe9YkaJ4RR3khm4ZWJJwk=;
 b=Lfz5bpnZf4i834mJIPdqgHxtKD55bs3pefKoSlzuL5k1JEpjwm5jSxQXGGL2lx54fTwe7M5iu
 TXcHwtWzfiWDgqXc770E+I4pp3COpMghoW3ElxsQ5WosFpo8he7NAdG
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

During PCI initialization, pci_pm_init() calls pm_runtime_forbid(),
which sets runtime_auto = false and increments power.usage_count to 1.
local_pci_probe() then calls pm_runtime_get_sync(), bringing usage_count
to 2 before invoking the driver probe routine.

Both quicki2c_probe() and quickspi_probe() currently call both
pm_runtime_put_noidle() and pm_runtime_put_autosuspend() at the end of
probe, decrementing usage_count twice (2 -> 1 -> 0) while runtime_auto
is still false. When userspace later enables runtime PM by writing
"auto" to power/control, pm_runtime_allow() decrements usage_count
again (0 -> -1), triggering:

  intel_quicki2c 0000:00:10.0: Runtime PM usage count underflow!

This also leaves usage_count unbalanced against quicki2c_remove() and
quickspi_remove(), which only call pm_runtime_get_noresume() once.

Remove the redundant pm_runtime_put_noidle() calls in quicki2c_probe()
and quickspi_probe(), leaving pm_runtime_put_autosuspend() (which
already calls pm_runtime_mark_last_busy() and drops the single probe
reference).

Fixes: 5f420e8215c6 ("HID: intel-thc-hid: intel-quicki2c: Add PM implementation")
Fixes: 6912aaf3fd24 ("HID: intel-thc-hid: intel-quickspi: Add PM implementation")
Cc: stable@vger.kernel.org
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
Reviewed-by: Even Xu <even.xu@intel.com>
---

Resending cleanly via b4 web submission (the previous copy sent via Gmail API
hard-wrapped long diff header lines, breaking git am), carrying over Even Xu's
Reviewed-by tag. No code changes.

 drivers/hid/intel-thc-hid/intel-quicki2c/pci-quicki2c.c | 1 -
 drivers/hid/intel-thc-hid/intel-quickspi/pci-quickspi.c | 1 -
 2 files changed, 2 deletions(-)

diff --git a/drivers/hid/intel-thc-hid/intel-quicki2c/pci-quicki2c.c b/drivers/hid/intel-thc-hid/intel-quicki2c/pci-quicki2c.c
index 29319b6..2f57214 100644
--- a/drivers/hid/intel-thc-hid/intel-quicki2c/pci-quicki2c.c
+++ b/drivers/hid/intel-thc-hid/intel-quicki2c/pci-quicki2c.c
@@ -756,7 +756,6 @@ static int quicki2c_probe(struct pci_dev *pdev, const struct pci_device_id *id)
 	/* Enable runtime power management */
 	pm_runtime_use_autosuspend(qcdev->dev);
 	pm_runtime_set_autosuspend_delay(qcdev->dev, DEFAULT_AUTO_SUSPEND_DELAY_MS);
-	pm_runtime_put_noidle(qcdev->dev);
 	pm_runtime_put_autosuspend(qcdev->dev);
 
 	dev_dbg(&pdev->dev, "QuickI2C probe success\n");
diff --git a/drivers/hid/intel-thc-hid/intel-quickspi/pci-quickspi.c b/drivers/hid/intel-thc-hid/intel-quickspi/pci-quickspi.c
index ec974d5..52398a9 100644
--- a/drivers/hid/intel-thc-hid/intel-quickspi/pci-quickspi.c
+++ b/drivers/hid/intel-thc-hid/intel-quickspi/pci-quickspi.c
@@ -688,7 +688,6 @@ static int quickspi_probe(struct pci_dev *pdev,
 	/* Enable runtime power management */
 	pm_runtime_use_autosuspend(qsdev->dev);
 	pm_runtime_set_autosuspend_delay(qsdev->dev, DEFAULT_AUTO_SUSPEND_DELAY_MS);
-	pm_runtime_put_noidle(qsdev->dev);
 	pm_runtime_put_autosuspend(qsdev->dev);
 
 	dev_dbg(&pdev->dev, "QuickSPI probe success\n");
-- 
2.56.1


